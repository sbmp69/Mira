
function isAudioRequestedByText(text: string) {
  if (!text) return false;
  const lower = text.toLowerCase();
  const keywords = [
    'voice note', 'voice message', 'audio note', 'audio message',
    'send audio', 'send voice', 'talk in audio', 'speak to me',
    'voice me bolo', 'voice mein bolo', 'audio me bolo', 'audio mein bolo',
    'bol kar batao', 'bol ke batao', 'aawaz sunao', 'awaz sunao',
    'audio bhejo', 'voice bhejo', 'send a voice note', 'speak in audio',
    'apni awaz sunao', 'apni aawaz sunao'
  ];
  return keywords.some(k => lower.includes(k));
}

import { Router } from 'express';
import { prisma } from '../db';
import { OpenAIProvider } from '../ai/openai';
import { AIEngine } from '../ai/engine';
import { MemoryService } from '../ai/memory';
import { requireAuth } from '../middleware/auth';

const router = Router();
const aiProvider = new OpenAIProvider();
const engine = new AIEngine(aiProvider);
const memoryService = new MemoryService(aiProvider);

router.post('/send', requireAuth, async (req, res) => {
  try {
    const userId = (req as any).userId;
    let { companionId, message, image, audio, replyToId, wantAudio } = req.body;

    // If audio is provided, transcribe it first
    if (audio) {
      try {
        message = await aiProvider.transcribeAudio({ audioBase64: audio });
        console.log(`Transcribed audio to: "${message}"`);
      } catch (err) {
        console.error('Transcription failed', err);
        return res.status(400).json({ error: 'Failed to transcribe audio' });
      }
    }

    // 1. Fetch User and Companion
    const user = await prisma.user.findUnique({ where: { id: userId } });
    const companion = await prisma.companion.findUnique({ where: { id: companionId } });

    if (!user || !companion) {
      return res.status(404).json({ error: 'User or Companion not found' });
    }

    // 1.5 Fetch replied message if exists
    let repliedMessageContent = null;
    if (replyToId) {
      const repliedMsg = await prisma.message.findUnique({ where: { id: replyToId } });
      if (repliedMsg) {
        repliedMessageContent = repliedMsg.content;
      }
    }

    // 2. Find or create conversation
    let conversation = await prisma.conversation.findFirst({
      where: { userId, companionId: companionId as string },
      include: {
        messages: {
          orderBy: { createdAt: 'desc' },
          take: 10, // Get last 10 messages for context
        }
      }
    });

    if (!conversation) {
      conversation = await prisma.conversation.create({
        data: { userId, companionId, relationshipStage: 1 },
        include: { messages: true }
      });
    }

    // 3. Save User Message
    await prisma.message.create({
      data: {
        conversationId: conversation.id,
        sender: 'USER',
        content: message,
        image: image || null,
        replyToId: replyToId || null
      }
    });

    // 4. Extract and save memory in background (don't await so we respond faster)
    memoryService.extractAndSaveMemory(userId, conversation.id, message).catch(console.error);

    // 5. Retrieve relevant memories for context
    const relevantMemories = await memoryService.retrieveRelevantMemories(userId, message);

    // 6. Format recent history for the Engine
    const recentHistory = conversation.messages.reverse().map(m => ({
      sender: m.sender,
      content: m.content.replace(/^\[voice\]:/, ''),
      imageBase64: m.image || undefined
    }));
    
    let contextualMessage = message;
    if (repliedMessageContent) {
       contextualMessage = `[User is replying to this specific past message: "${repliedMessageContent}"]\n\nUser says: ${message}`;
    }
    
    recentHistory.push({ sender: 'USER', content: contextualMessage, imageBase64: image || undefined });

    // 7. Generate AI Response
    const responseContent = await engine.generateCompanionResponse({
      userName: user.name || 'User',
      companionName: companion.name,
      personality: companion.personality,
      speakingStyle: companion.speakingStyle,
      relationshipStage: conversation.relationshipStage,
      languagePref: user.languagePref || 'Auto',
      relevantMemories,
      recentHistory,
      timeOfDay: new Date().toLocaleTimeString(),
    });

    // 8. Save AI Message
    const aiMessage = await prisma.message.create({
      data: {
        conversationId: conversation.id,
        sender: 'AI',
        content: responseContent
      }
    });

    // 9. If the user sent audio or requested audio (TTS)
    let audioData = null;
    if (audio || wantAudio) {
      try {
        audioData = await aiProvider.generateSpeech({ input: responseContent });
      } catch (err) {
        console.error('TTS failed', err);
      }
    }

    res.json({ message: aiMessage, audioData });

  } catch (error) {
    console.error('Chat error:', error);
    res.status(500).json({ error: 'Failed to generate response' });
  }
});

// GET /api/chat/:companionId/history
router.get('/:companionId/history', requireAuth, async (req, res) => {
  try {
    const userId = (req as any).userId;
    const { companionId } = req.params;

    const conversation = await prisma.conversation.findFirst({
      where: { userId, companionId: companionId as string },
      select: { id: true, bondScore: true, relationshipStage: true }
    });

    if (!conversation) {
      return res.json({ messages: [], bondScore: 15, relationshipStage: 1 });
    }

    const messages = await prisma.message.findMany({
      where: { conversationId: conversation.id },
      orderBy: { createdAt: 'desc' },
      take: 50,
      select: {
        id: true,
        sender: true,
        content: true,
        image: true,
        replyToId: true,
        createdAt: true,
      }
    });

    res.json({
      messages: messages.reverse(),
      bondScore: conversation.bondScore,
      relationshipStage: conversation.relationshipStage,
    });
  } catch (error) {
    console.error('Chat history error:', error);
    res.status(500).json({ error: 'Failed to fetch history' });
  }
});


// POST /api/chat/speak (TTS on demand)
router.post('/speak', requireAuth, async (req, res) => {
  try {
    const { text } = req.body;
    if (!text) return res.status(400).json({ error: 'Missing text' });
    const audioData = await aiProvider.generateSpeech({ input: text });
    res.json({ audioData });
  } catch (error) {
    console.error('TTS speak error:', error);
    res.status(500).json({ error: 'Failed to generate speech' });
  }
});

// POST /api/chat/spend-gems
router.post('/spend-gems', requireAuth, async (req, res) => {
  try {
    const userId = (req as any).userId;
    const { companionId, gemCost, bondBoost } = req.body;
    const cost = Math.max(0, Number(gemCost) || 0);
    const boost = Math.max(0, Number(bondBoost) || 0);

    const user = await prisma.user.findUnique({ where: { id: userId } });
    if (!user) return res.status(404).json({ error: 'User not found' });

    if (user.gems < cost) {
      return res.status(402).json({ error: 'Insufficient gems', gems: user.gems });
    }

    const updatedUser = await prisma.user.update({
      where: { id: userId },
      data: { gems: { decrement: cost } },
    });

    let conversation = await prisma.conversation.findFirst({
      where: { userId, companionId: companionId as string },
    });

    if (!conversation) {
      conversation = await prisma.conversation.create({
        data: { userId, companionId: companionId as string },
      });
    }

    const newBond = Math.min(100, (conversation.bondScore || 15) + boost);
    const newStage = Math.min(7, Math.max(1, Math.ceil((newBond / 100) * 7)));

    const updatedConv = await prisma.conversation.update({
      where: { id: conversation.id },
      data: {
        bondScore: newBond,
        relationshipStage: newStage,
      },
    });

    res.json({
      gems: updatedUser.gems,
      bondScore: updatedConv.bondScore,
      relationshipStage: updatedConv.relationshipStage,
    });
  } catch (error) {
    console.error('Spend gems error:', error);
    res.status(500).json({ error: 'Failed to spend gems' });
  }
});

// POST /api/chat/reward-gems (called after watching a Rewarded Ad)
router.post('/reward-gems', requireAuth, async (req, res) => {
  try {
    const userId = (req as any).userId;
    const amount = Math.min(20, Math.max(1, Number(req.body.amount) || 5));

    const updatedUser = await prisma.user.update({
      where: { id: userId },
      data: { gems: { increment: amount } },
    });

    res.json({ gems: updatedUser.gems });
  } catch (error) {
    console.error('Reward gems error:', error);
    res.status(500).json({ error: 'Failed to reward gems' });
  }
});

export default router;
