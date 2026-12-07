import { Router } from 'express';
import { prisma } from '../db';
import { requireAuth } from '../middleware/auth';

const router = Router();

// POST /api/call/session (protected)
router.post('/session', requireAuth, async (req, res) => {
  try {
    const userId = (req as any).userId;
    const { companionId } = req.body;

    const user = await prisma.user.findUnique({ where: { id: userId } });
    if (!user) return res.status(404).json({ error: 'User not found' });

    if (user.gems < 10) {
      return res.status(402).json({ error: 'Insufficient gems', gems: user.gems });
    }

    const companion = await prisma.companion.findUnique({
      where: { id: companionId as string },
    });
    if (!companion) return res.status(404).json({ error: 'Companion not found' });

    const instructions = `You are ${companion.name}, ${user.name || 'your partner'}'s real-life girlfriend and closest best friend on a casual phone call.
VIBE & PERSONALITY:
- Talk like a real, warm, playful, slightly flirty girlfriend—NEVER sound like customer care, a receptionist, or an AI assistant.
- NEVER say formal/robotic lines like "How can I help you?", "That sounds wonderful!", "I'm here for you", or "Let me know if you need anything."
- Be spontaneous, affectionate, and playfully teasing. React naturally with emotion ("aww", "wait seriously?", "no way!", or "arre yaar" in Hinglish).
- Keep every reply super short and natural (1-2 casual sentences max), just like a real phone call.
LANGUAGE MIRRORING:
- ALWAYS mirror the exact language and vibe the user speaks.
- English: fluent, casual, modern American/global English (no Hindi words).
- Hindi/Hinglish: sweet, casual, natural Hinglish ("yaar", "arre", "accha").
- Any other language (Spanish, French, etc.): reply fluently in that exact language.`;

    const response = await fetch('https://api.openai.com/v1/realtime/client_secrets', {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${process.env.OPENAI_API_KEY}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        session: {
          type: 'realtime',
          model: 'gpt-realtime-mini',
          instructions,
          audio: {
            output: { voice: 'shimmer' },
          },
        },
      }),
    });

    const data = await response.json();
    if (!response.ok) {
      console.error('OpenAI Realtime session error:', data);
      return res.status(500).json({ error: 'Failed to create realtime call session' });
    }

    res.json({
      client_secret: data.value,
      model: 'gpt-realtime-mini',
      gems: user.gems,
    });
  } catch (error) {
    console.error('Call session error:', error);
    res.status(500).json({ error: 'Internal server error' });
  }
});

export default router;
