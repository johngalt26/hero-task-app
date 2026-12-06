#!/usr/bin/env node
// Local HTTP bridge: iOS app (simulator) → this server → `claude` CLI → JSON plan.
// No API key needed. Uses your Claude Code subscription.
//
// Run: node scripts/claude-bridge.mjs
// Endpoint: POST http://localhost:8787/generate-plan  body: {"transcript":"..."}
// Returns:  {"title":"...","tasks":[{"title":"...","priority":"high","estimatedMinutes":30,"dueDate":null,"notes":""}]}

import http from 'node:http';
import { spawn } from 'node:child_process';

const PORT = 8787;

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
    const child = spawn('claude', ['-p', prompt], {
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

server.listen(PORT, '127.0.0.1', () => {
  console.log(`🎙️  Claude bridge running at http://localhost:${PORT}`);
  console.log(`   POST /generate-plan  body: {"transcript":"..."}`);
  console.log(`   GET  /health`);
  console.log(`   Ctrl+C to stop.`);
});
