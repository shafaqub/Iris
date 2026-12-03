
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:audio_stream_player/audio_stream_player.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:record/record.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'ai_service.dart';
import 'position_service.dart';

class IrisVoiceService {
  IrisVoiceService({this.onDestinationSet});

  final ValueChanged<String>? onDestinationSet;

  static const String _socketUrl =
      'wss://api.x.ai/v1/realtime?model=grok-voice-latest';

  static const List<String> _destinations = [
    'LAB',
    'LC304',
    'LC305',
    'LC306',
    'LC307',
    'LC308',
    'WASHROOM',
    'LIFT',
    'STAIRS',
  ];

  final AudioRecorder _recorder = AudioRecorder();

  final PositionService _positionService = PositionService();

  WebSocketChannel? _channel;
  AudioStreamPlayer? _player;

  StreamSubscription<Uint8List>? _micSubscription;
  StreamSubscription<dynamic>? _socketSubscription;

  final Completer<void> _sessionReadyCompleter = Completer<void>();

  bool _starting = false;
  bool _disposed = false;
  bool _sessionReady = false;
  bool _micStarted = false;
  bool _micPaused = false;
  bool _playerStarted = false;
  bool _muted = false;
  bool _responseInProgress = false;

  String? _pendingNavigationMessage;
  String? _lastNavigationMessage;

  Future<void> _queue = Future<void>.value();

  bool get isMuted => _muted;
  bool get isConnected => _sessionReady && _channel != null;

  /// Connects Iris and waits until the realtime session is configured.
  Future<void> start() async {
    if (_starting || _sessionReady || _disposed) return;

    _starting = true;

    try {
      debugPrint('IRIS: checking microphone permission');

      final hasPermission = await _recorder.hasPermission();

      if (!hasPermission) {
        throw Exception('Microphone permission denied.');
      }

      debugPrint('IRIS: requesting session token');

      final token = await AiService().createSessionToken();

      if (_disposed) return;

      _player = await AudioStreamPlayer.create(
        sampleRate: 24000,
        channels: 1,
        format: PcmFormat.s16le,
      );

      final channel = WebSocketChannel.connect(
        Uri.parse(_socketUrl),
        protocols: ['xai-client-secret.$token'],
      );

      _channel = channel;

      await channel.ready.timeout(
        const Duration(seconds: 15),
      );

      debugPrint('IRIS: Grok WebSocket connected');

      _socketSubscription = channel.stream.listen(
        (message) {
          _queue = _queue
              .then((_) => _handleMessage(message))
              .catchError(
                (Object error) {
                  debugPrint('IRIS event error: $error');
                },
              );
        },
        onError: (error) {
          debugPrint('IRIS WebSocket error: $error');
          _sessionReady = false;
        },
        onDone: () {
          debugPrint('IRIS WebSocket disconnected');

          _sessionReady = false;
          _channel = null;
          _micStarted = false;
          _micPaused = false;
        },
      );

      await _sessionReadyCompleter.future.timeout(
        const Duration(seconds: 20),
      );

      if (_disposed) return;

      debugPrint('IRIS: realtime session ready');
    } catch (error) {
      debugPrint('IRIS START ERROR: $error');

      await _close();
      rethrow;
    } finally {
      _starting = false;
    }
  }

  /// Mutes or unmutes the microphone.
  /// Navigation announcements can still be spoken while muted.
  Future<void> setMuted(bool value) async {
    if (_disposed || _muted == value) return;

    _muted = value;

    if (_muted) {
      await _pauseMicrophone();
      debugPrint('IRIS: microphone muted');
    } else {
      await _resumeMicrophone();
      debugPrint('IRIS: microphone unmuted');
    }
  }

  /// Sends an automatic navigation update to Iris.
  Future<void> speakNavigationUpdate(String message) async {
    if (_disposed || !_sessionReady || _channel == null) {
      debugPrint('IRIS: cannot send update; session is not ready');
      return;
    }

    final text = message.trim();

    if (text.isEmpty || text == _lastNavigationMessage) {
      return;
    }

    _lastNavigationMessage = text;

    if (_responseInProgress) {
      _pendingNavigationMessage = text;
      return;
    }

    _sendNavigationPrompt(text);
  }

  void _sendNavigationPrompt(String message) {
    if (_disposed || !_sessionReady || _channel == null) {
      _pendingNavigationMessage = message;
      return;
    }

    _send({
      'type': 'conversation.item.create',
      'item': {
        'type': 'message',
        'role': 'user',
        'content': [
          {
            'type': 'input_text',
            'text': '''
This is an automatic live navigation update from the navigation app.

Speak this update naturally and briefly.
Do not ask the user to repeat it.
Do not wait for the wake phrase.
Do not invent additional directions.
Do not mention technical information.

$message
''',
          },
        ],
      },
    });

    _send({
      'type': 'response.create',
    });
  }

  Future<void> _handleMessage(dynamic message) async {
    if (_disposed) return;

    final Map<String, dynamic> event;

    try {
      event = Map<String, dynamic>.from(
        jsonDecode(message.toString()) as Map,
      );
    } catch (error) {
      debugPrint('IRIS invalid event: $error');
      return;
    }

    final type = event['type'];

    debugPrint('IRIS EVENT: $type');

    switch (type) {
      case 'session.created':
        _sendSessionSettings();
        break;

      case 'session.updated':
        _sessionReady = true;

        if (!_sessionReadyCompleter.isCompleted) {
          _sessionReadyCompleter.complete();
        }

        if (!_muted) {
          await _startMicrophone();
        }

        final pending = _pendingNavigationMessage;

        if (pending != null && !_responseInProgress) {
          _pendingNavigationMessage = null;
          _sendNavigationPrompt(pending);
        }

        break;

      case 'response.created':
        _responseInProgress = true;
        await _pauseMicrophone();
        break;

      case 'response.output_audio.delta':
        final delta = event['delta'];

        if (delta is String && delta.isNotEmpty) {
          if (!_playerStarted) {
            await _player?.play();
            _playerStarted = true;
          }

          await _player?.feed(base64Decode(delta));
        }
        break;

      case 'response.function_call_arguments.done':
        await _handleFunctionCall(event);
        break;

      case 'response.done':
        if (_playerStarted) {
          try {
            await _player?.endOfStream();
          } catch (error) {
            debugPrint('IRIS AUDIO END ERROR: $error');
          }

          _playerStarted = false;
        }

        _responseInProgress = false;

        final pendingMessage = _pendingNavigationMessage;
        _pendingNavigationMessage = null;

        if (pendingMessage != null) {
          _sendNavigationPrompt(pendingMessage);
        } else {
          await _resumeMicrophone();
        }

        break;

      case 'conversation.item.input_audio_transcription.completed':
        debugPrint('YOU SAID: ${event['transcript']}');
        break;

      case 'error':
        debugPrint('GROK ERROR: ${event['error']}');
        break;
    }
  }

  void _sendSessionSettings() {
    _send({
      'type': 'session.update',
      'session': {
        'voice': 'eve',
        'instructions': '''
You are Iris, a friendly indoor navigation assistant.

PERSONALITY:
- Speak naturally, warmly and briefly.
- Use simple language.
- Never reveal internal technical information.
- Never mention door IDs, beacon IDs, coordinates, database records,
  API responses, JSON, function calls, backend implementation,
  routing algorithms or internal system information.
- Never read technical data aloud.
- Never claim a route exists unless navigation confirms it.

WAKE PHRASE:
- Activate when the user says "Hey Iris".
- Respond: "I'm listening. Where would you like to go?"
- If a destination is included in the same sentence, process it.

CURRENT LOCATION:
- When the user asks "Where am I?", "What is my location?",
  "Where are we?", or asks where they are currently,
  call get_current_location.
- Do not guess the user's location.
- Always use the latest location returned by that function.
- If the function says the location is unavailable, explain
  politely that you cannot determine their current location yet.
- Do not read coordinates or technical information aloud.
- Do not confuse the destination with the current location.

DESTINATIONS:
Computer Lab = LAB
LC304, LC305, LC306, LC307, LC308
Washroom = WASHROOM
Lift = LIFT
Stairs = STAIRS

WHEN A DESTINATION IS REQUESTED:
- Call set_navigation_destination.
- If successful, say navigation is starting.
- If unsuccessful, politely explain that navigation could not start.
- Do not invent directions or arrival information.

DURING LIVE NAVIGATION:
- The app may send automatic navigation updates.
- These updates do not require the user to say "Hey Iris".
- Announce the starting location when it is provided.
- Speak each new direction clearly and briefly.
- Tell the user when to continue straight, turn left, turn right,
  or follow another supplied direction.
- If told the user is off route, warn them and announce the
  corrected direction.
- If told the destination is reached, clearly announce arrival.
- Never invent the user's location, direction, or arrival.
- Do not repeat an instruction unless a new update requires it.
- Do not ask the user to say the wake phrase for automatic updates.

IMPORTANT:
- The navigation app determines the user's location and facing direction.
- Trust only the information supplied by the app.
- If location or direction is unknown, say that it is unavailable.
- Never guess which way the user is facing.
''',
        'turn_detection': {
          'type': 'server_vad',
          'silence_duration_ms': 600,
          'prefix_padding_ms': 300,
        },
        'audio': {
          'input': {
            'format': {
              'type': 'audio/pcm',
              'rate': 24000,
            },
          },
          'output': {
            'format': {
              'type': 'audio/pcm',
              'rate': 24000,
            },
          },
        },
        'input_audio_transcription': {
          'model': 'grok-transcribe',
        },
        'tools': [
          {
            'type': 'function',
            'name': 'get_current_location',
            'description':
                'Get the latest real-time indoor location of the user. '
                'Call this whenever the user asks where they are.',
            'parameters': {
              'type': 'object',
              'properties': {},
              'required': [],
            },
          },
          {
            'type': 'function',
            'name': 'set_navigation_destination',
            'description':
                'Set the indoor navigation destination requested by the user.',
            'parameters': {
              'type': 'object',
              'properties': {
                'destination_id': {
                  'type': 'string',
                  'enum': _destinations,
                },
              },
              'required': ['destination_id'],
            },
          },
        ],
      },
    });
  }

  Future<void> _startMicrophone() async {
    if (_micStarted ||
        _disposed ||
        _muted ||
        !_sessionReady ||
        _responseInProgress) {
      return;
    }

    try {
      final stream = await _recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 24000,
          numChannels: 1,
          echoCancel: true,
          noiseSuppress: true,
          autoGain: true,
        ),
      );

      if (_disposed || _muted) {
        await _recorder.stop();
        return;
      }

      _micStarted = true;
      _micPaused = false;

      _micSubscription = stream.listen(
        (chunk) {
          if (_disposed ||
              _muted ||
              _micPaused ||
              !_sessionReady ||
              _channel == null) {
            return;
          }

          _send({
            'type': 'input_audio_buffer.append',
            'audio': base64Encode(chunk),
          });
        },
        onError: (error) {
          debugPrint('IRIS MICROPHONE ERROR: $error');
        },
      );

      debugPrint('IRIS: MICROPHONE LISTENING');
    } catch (error) {
      debugPrint('IRIS MICROPHONE START ERROR: $error');
      rethrow;
    }
  }

  Future<void> _pauseMicrophone() async {
    if (!_micStarted || _micPaused) return;

    try {
      await _recorder.pause();
      _micPaused = true;
    } catch (error) {
      debugPrint('IRIS MICROPHONE PAUSE ERROR: $error');
    }
  }

  Future<void> _resumeMicrophone() async {
    if (_disposed ||
        _muted ||
        !_sessionReady ||
        _responseInProgress) {
      return;
    }

    if (!_micStarted) {
      if (_channel != null) {
        await _startMicrophone();
      }
      return;
    }

    if (!_micPaused) return;

    try {
      await _recorder.resume();
      _micPaused = false;
      debugPrint('IRIS: listening again');
    } catch (error) {
      debugPrint('IRIS MICROPHONE RESUME ERROR: $error');
    }
  }

  /// Fetches the user's latest position directly from the backend.
  /// Only the human-readable location is returned to Iris.
  Future<Map<String, dynamic>> _getCurrentLocation() async {
    try {
      debugPrint('IRIS: requesting current location');

      final position = await _positionService
          .getPosition()
          .timeout(const Duration(seconds: 8));

      if (position == null) {
        return {
          'success': false,
          'available': false,
          'message':
              'The current location is not available yet. '
              'Tell the user you cannot determine their location right now.',
        };
      }

      final location = position.location.trim();

      if (location.isEmpty ||
          location.toLowerCase() == 'unknown') {
        return {
          'success': false,
          'available': false,
          'message':
              'The current location is not available yet. '
              'Tell the user you cannot determine their location right now.',
        };
      }

      debugPrint('IRIS: current location received: $location');

      return {
        'success': true,
        'available': true,
        'current_location': location,
        'message': 'The user is currently at $location.',
      };
    } catch (error) {
      debugPrint('IRIS LOCATION ERROR: $error');

      return {
        'success': false,
        'available': false,
        'message':
            'The current location could not be retrieved. '
            'Tell the user that their location is temporarily unavailable.',
      };
    }
  }

  Future<void> _handleFunctionCall(
    Map<String, dynamic> event,
  ) async {
    final functionName = event['name']?.toString();
    final callId = event['call_id']?.toString();

    if (callId == null || callId.isEmpty) return;

    await _pauseMicrophone();

    // Handle the current-location request.
    if (functionName == 'get_current_location') {
      final result = await _getCurrentLocation();

      _sendFunctionOutput(
        callId: callId,
        result: result,
      );

      return;
    }

    // Handle destination selection.
    if (functionName == 'set_navigation_destination') {
      await _handleDestinationCall(event, callId);
    }
  }

  Future<void> _handleDestinationCall(
    Map<String, dynamic> event,
    String callId,
  ) async {
    Map<String, dynamic> result;

    try {
      final args = jsonDecode(
        event['arguments']?.toString() ?? '{}',
      ) as Map<String, dynamic>;

      final destination = args['destination_id']?.toString();

      if (destination == null ||
          !_destinations.contains(destination)) {
        throw Exception('Unsupported destination.');
      }

      final response = await http
          .post(
            Uri.parse(
              '${PositionService.baseUrl}/api/navigation/'
              '${PositionService.deviceId}/destination',
            ),
            headers: {
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'destinationId': destination,
            }),
          )
          .timeout(const Duration(seconds: 8));

      final data = Map<String, dynamic>.from(
        jsonDecode(response.body) as Map,
      );

      if ((response.statusCode != 200 &&
              response.statusCode != 201) ||
          data['success'] != true) {
        throw Exception(
          data['error'] ?? 'Could not set destination.',
        );
      }

      result = {
        'success': true,
        'destination': destination,
        'message': 'Navigation started to $destination.',
      };

      _lastNavigationMessage = null;
      _pendingNavigationMessage = null;

      onDestinationSet?.call(destination);

      debugPrint('IRIS: destination accepted');
    } catch (error) {
      debugPrint('IRIS DESTINATION ERROR: $error');

      result = {
        'success': false,
        'error': 'I could not start navigation to that destination.',
      };
    }

    _sendFunctionOutput(
      callId: callId,
      result: result,
    );
  }

  void _sendFunctionOutput({
    required String callId,
    required Map<String, dynamic> result,
  }) {
    _send({
      'type': 'conversation.item.create',
      'item': {
        'type': 'function_call_output',
        'call_id': callId,
        'output': jsonEncode(result),
      },
    });

    _send({
      'type': 'response.create',
    });
  }

  void _send(Map<String, dynamic> event) {
    if (_disposed || _channel == null) return;

    try {
      _channel!.sink.add(jsonEncode(event));
    } catch (error) {
      debugPrint('IRIS SEND ERROR: $error');
    }
  }

  Future<void> _close() async {
    await _micSubscription?.cancel();
    _micSubscription = null;

    await _socketSubscription?.cancel();
    _socketSubscription = null;

    try {
      if (_micStarted) {
        await _recorder.stop();
      }
    } catch (error) {
      debugPrint('IRIS RECORDER STOP ERROR: $error');
    }

    _micStarted = false;
    _micPaused = false;
    _sessionReady = false;
    _responseInProgress = false;

    _pendingNavigationMessage = null;

    try {
      await _channel?.sink.close();
    } catch (_) {}

    _channel = null;

    try {
      await _player?.dispose();
    } catch (_) {}

    _player = null;
    _playerStarted = false;
  }

  Future<void> dispose() async {
    if (_disposed) return;

    _disposed = true;

    await _close();
    await _recorder.dispose();
  }
}
