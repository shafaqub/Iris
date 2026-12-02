
import express from "express";

const router = express.Router();

// Create a temporary Grok Voice client token.
router.post("/session", async (req, res) => {
  try {
    const apiKey = process.env.XAI_API_KEY;

    if (!apiKey) {
      console.error("XAI_API_KEY is missing.");

      return res.status(500).json({
        success: false,
        error: "AI service is not configured.",
      });
    }

    const response = await fetch(
      "https://api.x.ai/v1/realtime/client_secrets",
      {
        method: "POST",
        headers: {
          Authorization: `Bearer ${apiKey}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          expires_after: {
            seconds: 300,
          },
        }),
      }
    );

    const data = await response.json();

    if (!response.ok) {
      console.error("xAI token error:", data);

      return res.status(response.status).json({
        success: false,
        error:
          data.error?.message ||
          "Could not create Grok Voice session.",
      });
    }

    if (!data.value) {
      return res.status(502).json({
        success: false,
        error: "xAI did not return a client token.",
      });
    }

    res.json({
      success: true,
      token: data.value,
      expires_at: data.expires_at,
    });
  } catch (error) {
    console.error("AI session error:", error.message);

    res.status(500).json({
      success: false,
      error: "Failed to connect to Grok.",
    });
  }
});

export default router;
