import express from 'express';
import cors from 'cors';
import dotenv from 'dotenv';
import chatRouter from './routes/chat';
import companionsRouter from './routes/companions';
import authRouter from './routes/auth';
import cronRouter from './routes/cron';
import callRouter from './routes/call';

dotenv.config();

const app = express();
const PORT = process.env.PORT || 3000;

app.use(cors());
app.use(express.json({ limit: '50mb' }));

app.get('/health', (req, res) => {
  res.json({ status: 'ok', service: 'Mira AI Backend' });
});

app.get('/privacy', (req, res) => {
  res.setHeader('Content-Type', 'text/html; charset=utf-8');
  res.send(`<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Privacy Policy - Mira: AI Girlfriend &amp; Chat</title>
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; max-width: 760px; margin: 40px auto; padding: 0 20px; line-height: 1.6; color: #222; }
    h1, h2 { color: #111; }
    .updated { color: #666; font-size: 0.9rem; }
  </style>
</head>
<body>
  <h1>Privacy Policy for Mira: AI Girlfriend &amp; Chat</h1>
  <p class="updated">Last updated: December 4, 2026</p>

  <p>Welcome to <strong>Mira: AI Girlfriend &amp; Chat</strong> ("Mira", "we", "our", or "us"). Your privacy is important to us. This Privacy Policy explains how we collect, use, and protect your information when you use our mobile application.</p>

  <h2>1. Information We Collect</h2>
  <ul>
    <li><strong>Account Information:</strong> Email address, display name, and authentication identifiers (via Email/Password or Google Sign-In) managed securely through Supabase Auth.</li>
    <li><strong>Conversation Data:</strong> Messages you send to Mira and extracted conversation memories used to personalize your chat experience.</li>
    <li><strong>Device &amp; Notification Preferences:</strong> Local timezone and language preferences used to schedule optional daily check-in notifications on your device.</li>
  </ul>

  <h2>2. How We Use Your Information</h2>
  <ul>
    <li>To authenticate your account and sync your chat history across sessions.</li>
    <li>To generate conversational AI responses using third-party AI providers (OpenAI).</li>
    <li>To remember your preferences and improve personalization.</li>
  </ul>

  <h2>3. Data Storage &amp; Security</h2>
  <p>Your account and conversation data are stored in Supabase PostgreSQL with Row Level Security (RLS) enabled and encrypted in transit via HTTPS. We do not sell your personal data to third parties.</p>

  <h2>4. Account &amp; Data Deletion</h2>
  <p>You can delete your account and all associated conversation history and memories at any time directly inside the app's Profile screen, or by contacting us at <a href="mailto:ajudiameet11@gmail.com">ajudiameet11@gmail.com</a>.</p>

  <h2>5. Children's Privacy</h2>
  <p>Mira is not intended for users under the age of 18. We do not knowingly collect personal information from children.</p>

  <h2>6. Contact Us</h2>
  <p>If you have any questions about this Privacy Policy, please contact us at: <a href="mailto:ajudiameet11@gmail.com">ajudiameet11@gmail.com</a>.</p>
</body>
</html>`);
});

app.use('/api/chat', chatRouter);
app.use('/api/companions', companionsRouter);
app.use('/api/auth', authRouter);
app.use('/api/cron', cronRouter);
app.use('/api/call', callRouter);

if (!process.env.VERCEL) {
  app.listen(PORT as number, '0.0.0.0', () => {
    console.log(`Server is running on port ${PORT}`);
  });
}

export default app;
