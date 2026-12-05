import express from "express";
import { createClient } from "@supabase/supabase-js";
import { prisma } from "../db";
import { requireAuth } from "../middleware/auth";

const router = express.Router();

const supabase = createClient(
  process.env.SUPABASE_URL!,
  process.env.SUPABASE_ANON_KEY!
);

// POST /api/auth/register
router.post("/register", async (req, res) => {
  try {
    const { email, password, name } = req.body;
    if (!email || !password || !name) {
      return res.status(400).json({ error: "Missing required fields" });
    }

    const { data, error } = await supabase.auth.signUp({ email, password, options: { data: { name } } });
    if (error) return res.status(400).json({ error: error.message });
    if (!data.user) return res.status(400).json({ error: "Signup failed" });

    // Create user profile in our DB using Supabase Auth UUID
    await prisma.user.upsert({
      where: { id: data.user.id },
      update: {},
      create: { id: data.user.id, email, name },
    });

    res.json({
      token: data.session?.access_token,
      user: { id: data.user.id, email, name }
    });
  } catch (error) {
    console.error("Registration error:", error);
    res.status(500).json({ error: "Internal server error" });
  }
});

// POST /api/auth/login
router.post("/login", async (req, res) => {
  try {
    const { email, password } = req.body;
    if (!email || !password) {
      return res.status(400).json({ error: "Missing email or password" });
    }

    const { data, error } = await supabase.auth.signInWithPassword({ email, password });
    if (error) return res.status(401).json({ error: error.message });
    if (!data.user || !data.session) return res.status(401).json({ error: "Login failed" });

    // Ensure user profile exists in our DB
    await prisma.user.upsert({
      where: { id: data.user.id },
      update: { email: data.user.email },
      create: {
        id: data.user.id,
        email: data.user.email,
        name: data.user.user_metadata?.name || data.user.email?.split("@")[0] || "User",
      }
    });

    const user = await prisma.user.findUnique({ where: { id: data.user.id } });

    res.json({
      token: data.session.access_token,
      user: { id: data.user.id, email: data.user.email, name: user?.name }
    });
  } catch (error) {
    console.error("Login error:", error);
    res.status(500).json({ error: "Internal server error" });
  }
});

// GET /api/auth/profile (protected)
router.get("/profile", requireAuth, async (req, res) => {
  try {
    const userId = (req as any).userId;
    const user = await prisma.user.findUnique({
      where: { id: userId },
      select: {
        id: true,
        email: true,
        name: true,
        country: true,
        languagePref: true,
        gems: true,
        createdAt: true,
      },
    });

    if (!user) {
      return res.status(404).json({ error: "User not found" });
    }

    const interactions = await prisma.message.count({
      where: {
        conversation: {
          userId,
        },
      },
    });

    const memories = await prisma.memory.count({
      where: {
        userId,
      },
    });

    const conv = await prisma.conversation.findFirst({
      where: { userId },
      orderBy: { updatedAt: "desc" },
      select: { id: true, bondScore: true, relationshipStage: true, updatedAt: true },
    });

    let bondScore = conv?.bondScore ?? 15;
    let relationshipStage = conv?.relationshipStage ?? 1;

    // Gentle bond decay if user hasn't interacted/spent in > 24h
    if (conv) {
      const hoursSince = (Date.now() - new Date(conv.updatedAt).getTime()) / (1000 * 60 * 60);
      if (hoursSince >= 24) {
        const decayDays = Math.floor(hoursSince / 24);
        const decayed = Math.max(10, bondScore - decayDays * 3);
        if (decayed !== bondScore) {
          bondScore = decayed;
          relationshipStage = Math.min(7, Math.max(1, Math.ceil((bondScore / 100) * 7)));
          await prisma.conversation.update({
            where: { id: conv.id },
            data: { bondScore, relationshipStage },
          });
        }
      }
    }

    res.json({
      user,
      stats: {
        interactions,
        memories,
        bondScore,
        relationshipStage,
      },
    });
  } catch (error) {
    console.error("Profile fetch error:", error);
    res.status(500).json({ error: "Internal server error" });
  }
});

// POST /api/auth/push-token  (protected)
router.post("/push-token", requireAuth, async (req, res) => {
  try {
    const userId = (req as any).userId;
    const { pushToken } = req.body;
    if (!pushToken) return res.status(400).json({ error: "Missing pushToken" });

    await prisma.user.update({
      where: { id: userId },
      data: { expoPushToken: pushToken }
    });

    res.json({ success: true });
  } catch (error) {
    console.error("Push token error:", error);
    res.status(500).json({ error: "Internal server error" });
  }
});

// DELETE /api/auth/account (protected)
router.delete("/account", requireAuth, async (req, res) => {
  try {
    const userId = (req as any).userId;
    // We only delete from public.User, which cascades to memories, messages, etc.
    // Deleting from auth.users requires the Supabase Service Role key.
    await prisma.user.delete({
      where: { id: userId }
    });
    // Attempt to delete from Supabase Auth if service role is available (optional)
    if (process.env.SUPABASE_SERVICE_ROLE_KEY) {
      const adminClient = createClient(process.env.SUPABASE_URL!, process.env.SUPABASE_SERVICE_ROLE_KEY);
      await adminClient.auth.admin.deleteUser(userId);
    }
    res.json({ success: true });
  } catch (error) {
    console.error("Delete account error:", error);
    res.status(500).json({ error: "Internal server error" });
  }
});

export default router;
