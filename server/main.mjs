import { createServer } from 'node:http';
import { timingSafeEqual } from 'node:crypto';
import { pathToFileURL } from 'node:url';
import { createDecisionEngine } from './decision.mjs';

export function createGateway({ env = {}, decide = createDecisionEngine({ env }) } = {}) {
  let lastRequest = 0;
  return createServer(async (req, res) => {
    const send = (code, data) => { res.writeHead(code, { 'content-type': 'application/json', 'cache-control': 'no-store' }); res.end(JSON.stringify(data)); };
    if (req.method !== 'POST' || req.url !== '/v1/pose') return send(404, { error: 'Not found' });
    const expected = env.GATEWAY_TOKEN;
    const received = req.headers.authorization?.replace(/^Bearer /, '') || '';
    if (!expected || expected.length < 32) return send(503, { error: 'Gateway not configured' });
    const a = Buffer.from(received), b = Buffer.from(expected);
    if (a.length !== b.length || !timingSafeEqual(a, b)) return send(401, { error: 'Unauthorized' });
    if (Date.now() - lastRequest < 1000) return send(429, { error: 'Try again later' });
    lastRequest = Date.now();
    if (!req.headers['content-type']?.startsWith('application/json')) return send(415, { error: 'JSON required' });
    let body = '', bytes = 0;
    try {
      for await (const chunk of req) { bytes += chunk.length; if (bytes > 4096) { send(413, { error: 'Context too large' }); req.resume(); return; } body += chunk; }
      const output = await decide(JSON.parse(body));
      send(200, output);
    } catch { send(400, { error: 'Invalid context' }); }
  });
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const server = createGateway({ env: process.env });
  server.requestTimeout = 5000;
  server.listen(Number(process.env.PORT || 4174), '127.0.0.1', () => console.log('CamBud private gateway listening on 127.0.0.1:4174. Paid AI is disabled unless explicitly configured.'));
}
