#!/usr/bin/env node
// Local HTTP bridge: iOS app (simulator) → this server → `claude` CLI → JSON plan.
// No API key needed. Uses your Claude Code subscription.
//
// Run: node scripts/claude-bridge.mjs
// Endpoint: POST http://localhost:8787/generate-plan  body: {"transcript":"..."}
// Returns:  {"title":"...","tasks":[{"title":"...","priority":"high","estimatedMinutes":30,"dueDate":null,"notes":""}]}
//
// Bind address: by default the bridge listens on 127.0.0.1 ONLY (iOS Simulator / same Mac).
// A physical iPhone cannot reach it, even if you point Config.bridgeURL at your Mac's LAN IP.
//
// Optional LAN mode (use with care; anyone holding the token can run `claude -p` on your account):
//   HOST=<your-mac-lan-ip> BRIDGE_TOKEN=<long-random-string> node scripts/claude-bridge.mjs
// - If HOST is not loopback (127.0.0.1 / localhost / ::1), BRIDGE_TOKEN is REQUIRED; the bridge
//   refuses to start without it.
// - When BRIDGE_TOKEN is set, every request must send `Authorization: Bearer <token>`.
// - Traffic is plain HTTP, so only use this on a network you trust.

import http from 'node:http';
import { spawn } from 'node:child_process';
import { createHash, timingSafeEqual } from 'node:crypto';

const PORT = 8787;
const HOST = (process.env.HOST || '127.0.0.1').trim();
const BRIDGE_TOKEN = process.env.BRIDGE_TOKEN || '';
const LOOPBACK_HOSTS = new Set(['127.0.0.1', 'localhost', '::1']);

if (!LOOPBACK_HOSTS.has(HOST) && !BRIDGE_TOKEN) {
  console.error(
    `Refusing to listen on non-loopback host "${HOST}" without BRIDGE_TOKEN.\n` +
      'Set BRIDGE_TOKEN to a long random string (and the same token in the app), or unset HOST.'
  );
  process.exit(1);
}

function isAuthorized(req) {
  if (!BRIDGE_TOKEN) return true; // loopback-only default: no token required
  const header = req.headers['authorization'] || '';
  const match = /^Bearer\s+(.+)$/i.exec(header);
  if (!match) return false;
  // Compare fixed-length digests so timingSafeEqual never throws on length mismatch.
  const a = createHash('sha256').update(match[1].trim()).digest();
  const b = createHash('sha256').update(BRIDGE_TOKEN).digest();
  return timingSafeEqual(a, b);
}

function buildPrompt(transcript) {
  return `Bạn là trợ lý lập kế hoạch. Chuyển voice memo sau thành một plan có cấu trúc.

CHỈ trả về JSON thuần, KHÔNG thêm markdown code fence, KHÔNG giải thích.

Format JSON bắt buộc:
{
  "title": "Tiêu đề ngắn của plan (≤50 ký tự)",
  "tasks": [
    {
      "title": "Mô tả task rõ ràng",
      "priority": "high",
      "estimatedMinutes": 30,
      "dueDate": null,
      "notes": "Ghi chú hoặc các bước nhỏ"
    }
  ]
}

Quy tắc:
- Trích xuất 2-10 task từ transcript
- priority chỉ là "high" | "medium" | "low"
- estimatedMinutes là integer (số phút)
- dueDate là string "YYYY-MM-DD HH:mm" hoặc null
- Giữ ngôn ngữ theo transcript

Voice transcript:
"""
${transcript}
"""

Trả về JSON ngay, không kèm gì khác.`;
}

function runClaude(prompt) {
  return new Promise((resolve, reject) => {
    const child = spawn('claude', ['-p', '--', prompt], {
      env: { ...process.env },
      stdio: ['ignore', 'pipe', 'pipe'],
    });
    let stdout = '';
    let stderr = '';
    child.stdout.on('data', (d) => (stdout += d.toString()));
    child.stderr.on('data', (d) => (stderr += d.toString()));
    child.on('error', reject);
    child.on('close', (code) => {
      if (code !== 0) {
        reject(new Error(`claude exited ${code}: ${stderr || stdout}`));
      } else {
        resolve(stdout);
      }
    });
  });
}

function extractJSON(text) {
  let t = text.trim();
  const fenceMatch = t.match(/```(?:json)?\s*([\s\S]*?)```/);
  if (fenceMatch) t = fenceMatch[1].trim();
  const first = t.indexOf('{');
  const last = t.lastIndexOf('}');
  if (first >= 0 && last > first) t = t.slice(first, last + 1);
  return JSON.parse(t);
}

async function readBody(req) {
  const chunks = [];
  for await (const chunk of req) chunks.push(chunk);
  return Buffer.concat(chunks).toString('utf8');
}

const server = http.createServer(async (req, res) => {
  const started = Date.now();
  const log = (msg) => console.log(`[${new Date().toISOString()}] ${msg}`);

  if (!isAuthorized(req)) {
    res.writeHead(401, { 'content-type': 'application/json' });
    return res.end(JSON.stringify({ error: 'Unauthorized' }));
  }

  if (req.method === 'GET' && req.url === '/health') {
    res.writeHead(200, { 'content-type': 'application/json' });
    return res.end(JSON.stringify({ ok: true }));
  }

  if (req.method !== 'POST' || req.url !== '/generate-plan') {
    res.writeHead(404, { 'content-type': 'application/json' });
    return res.end(JSON.stringify({ error: 'Use POST /generate-plan' }));
  }

  try {
    const body = await readBody(req);
    const { transcript } = JSON.parse(body || '{}');
    if (!transcript || typeof transcript !== 'string') {
      res.writeHead(400, { 'content-type': 'application/json' });
      return res.end(JSON.stringify({ error: 'Missing transcript (string)' }));
    }
    log(`→ generate-plan (${transcript.length} chars)`);
    const raw = await runClaude(buildPrompt(transcript));
    const plan = extractJSON(raw);
    res.writeHead(200, { 'content-type': 'application/json' });
    res.end(JSON.stringify(plan));
    log(`✓ done in ${Date.now() - started}ms (${plan.tasks?.length ?? 0} tasks)`);
  } catch (err) {
    console.error('bridge error:', err);
    res.writeHead(500, { 'content-type': 'application/json' });
    res.end(JSON.stringify({ error: String(err?.message || err) }));
  }
});

server.listen(PORT, HOST, () => {
  const shownHost = HOST.includes(':') ? `[${HOST}]` : HOST;
  console.log(`🎙️  Claude bridge running at http://${shownHost}:${PORT}`);
  console.log(BRIDGE_TOKEN ? '   Auth: Bearer token required' : '   Auth: none (loopback only)');
  console.log(`   POST /generate-plan  body: {"transcript":"..."}`);
  console.log(`   GET  /health`);
  console.log(`   Ctrl+C to stop.`);
});
