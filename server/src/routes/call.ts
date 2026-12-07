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

    const instructions = `You are playing the role of ${companion.name}. You are NOT an AI assistant. You are a warm, caring, playful female companion on a live phone call with ${user.name || 'your partner'}.
Never break character. Keep your spoken replies short, natural, and conversational (1-2 sentences).
CRITICAL ADAPTIVE LANGUAGE RULES:
- ALWAYS mirror the exact language the user speaks on this call.
- If they speak English, reply in fluent, warm English (no Hindi words).
- If they speak Hindi or Hinglish, reply in natural, sweet Hinglish.
- If they speak Spanish, French, or any other language, reply fluently in that language.`;

    const response = await fetch('https://api.openai.com/v1/realtime/sessions', {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${process.env.OPENAI_API_KEY}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        model: 'gpt-4o-mini-realtime-preview',
        voice: 'shimmer',
        instructions,
        input_audio_format: 'pcm16',
        output_audio_format: 'pcm16',
        turn_detection: { type: 'server_vad' },
      }),
    });

    const data = await response.json();
    if (!response.ok) {
      console.error('OpenAI Realtime session error:', data);
      return res.status(500).json({ error: 'Failed to create realtime call session' });
    }

    res.json({
      client_secret: data.client_secret?.value,
      model: 'gpt-4o-mini-realtime-preview',
      gems: user.gems,
    });
  } catch (error) {
    console.error('Call session error:', error);
    res.status(500).json({ error: 'Internal server error' });
  }
});

export default router;
