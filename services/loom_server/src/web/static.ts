import { readFile, stat } from 'node:fs/promises';
import type { IncomingMessage, ServerResponse } from 'node:http';
import { dirname, extname, resolve, sep } from 'node:path';
import { fileURLToPath } from 'node:url';
import type { LoomNodeConfig } from '../config/config.ts';
import { json } from '../http/http.ts';

const MIME_TYPES: Record<string, string> = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.webmanifest': 'application/manifest+json; charset=utf-8',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.svg': 'image/svg+xml',
  '.webp': 'image/webp',
  '.avif': 'image/avif',
  '.gif': 'image/gif',
  '.ico': 'image/x-icon',
  '.woff2': 'font/woff2',
  '.woff': 'font/woff',
  '.ttf': 'font/ttf',
  '.wasm': 'application/wasm',
  '.txt': 'text/plain; charset=utf-8',
  '.mp4': 'video/mp4',
  '.webm': 'video/webm',
};

const MAX_STATIC_BYTES = 32 * 1024 * 1024;

const WEB_CSP = [
  "default-src 'self'",
  "script-src 'self' 'wasm-unsafe-eval'",
  "style-src 'self' 'unsafe-inline'",
  "img-src 'self' blob: data:",
  "font-src 'self' data:",
  "connect-src 'self'",
  "media-src 'self' blob:",
  "worker-src 'self' blob:",
  "object-src 'none'",
  "base-uri 'self'",
  "frame-ancestors 'none'",
  "form-action 'self'",
].join('; ');

export function defaultWebDistDirectory(): string {
  // src/web/static.ts -> services/loom_server/web/dist in a checkout and
  // /app/web/dist in the container image.
  return resolve(dirname(fileURLToPath(import.meta.url)), '../../web/dist');
}

/**
 * Serves the optional Loom Web SPA from the Node origin under `/web/`.
 * Runtime work is plain static file reads: no extra listener, worker, timer or
 * resident bundle cache is created. HTML is network-only and only Vite's hashed
 * asset directory receives immutable caching.
 */
export async function serveWebClient(
  request: IncomingMessage,
  response: ServerResponse,
  url: URL,
  config: LoomNodeConfig,
): Promise<boolean> {
  const pathname = url.pathname;
  if (pathname !== '/web' && !pathname.startsWith('/web/')) return false;

  if (config.webEnabled !== true) {
    json(response, 404, { error: 'web_client_disabled' });
    return true;
  }
  if (request.method !== 'GET' && request.method !== 'HEAD') {
    response.setHeader('allow', 'GET, HEAD');
    json(response, 405, { error: 'method_not_allowed' });
    return true;
  }
  if (pathname === '/web') {
    response.writeHead(308, { location: '/web/', 'cache-control': 'no-store' });
    response.end();
    return true;
  }

  const root = resolve(config.webDistDir || defaultWebDistDirectory());
  let decoded: string;
  try {
    decoded = decodeURIComponent(pathname.slice('/web'.length));
  } catch {
    json(response, 400, { error: 'invalid_path' });
    return true;
  }
  if (!decoded || decoded.includes('\0') || decoded.includes('\\') || decoded.split('/').includes('..')) {
    json(response, 400, { error: 'invalid_path' });
    return true;
  }

  const isAssetRequest = decoded.startsWith('/assets/');
  let relative = decoded === '/' || decoded === '/index.html' ? 'index.html' : decoded.replace(/^\/+/, '');
  let target = resolve(root, relative);
  if (target !== root && !target.startsWith(root + sep)) {
    json(response, 400, { error: 'invalid_path' });
    return true;
  }

  let info = await safeStat(target);
  if (!info?.isFile()) {
    if (isAssetRequest || extname(relative) !== '') {
      json(response, 404, { error: 'not_found' });
      return true;
    }
    relative = 'index.html';
    target = resolve(root, relative);
    info = await safeStat(target);
    if (!info?.isFile()) {
      json(response, 503, { error: 'web_client_not_built' });
      return true;
    }
  }
  if (info.size > (relative === 'speech/en-fa.tzf.gz' ? 40 * 1024 * 1024 : MAX_STATIC_BYTES)) {
    json(response, 413, { error: 'file_too_large' });
    return true;
  }

  const extension = extname(relative).toLowerCase();
  const contentType = MIME_TYPES[extension] || 'application/octet-stream';
  const acceptEncoding = String(request.headers['accept-encoding'] ?? '');
  let bytes: Buffer | undefined;
  let gzip = false;
  if (/(?:^|,)\s*gzip(?:\s*;|\s*,|$)/i.test(acceptEncoding)) {
    const compressed = await readFile(`${target}.gz`).catch(() => null);
    if (compressed) {
      bytes = compressed;
      gzip = true;
    }
  }
  if (!bytes) bytes = await readFile(target);

  const isHtml = extension === '.html';
  response.setHeader('content-type', contentType);
  response.setHeader('content-length', String(bytes.length));
  response.setHeader('x-content-type-options', 'nosniff');
  response.setHeader('referrer-policy', 'no-referrer');
  response.setHeader('permissions-policy', 'camera=(self), microphone=(self), geolocation=(self)');
  response.setHeader('content-security-policy', decoded === '/sw.js' ? "default-src 'none'; connect-src 'self'; script-src 'self'" : isHtml ? WEB_CSP : "default-src 'none'; frame-ancestors 'none'");
  if (isHtml || decoded === '/sw.js') {
    response.setHeader('cache-control', 'no-store');
  } else if (decoded.startsWith('/assets/')) {
    response.setHeader('cache-control', 'public, max-age=31536000, immutable');
  } else {
    response.setHeader('cache-control', 'public, max-age=3600');
  }
  if (gzip) {
    response.setHeader('content-encoding', 'gzip');
    response.setHeader('vary', 'Accept-Encoding');
  } else {
    response.setHeader('vary', 'Accept-Encoding');
  }
  response.writeHead(200);
  if (request.method === 'HEAD') response.end();
  else response.end(bytes);
  return true;
}

async function safeStat(path: string) {
  return stat(path).catch(() => null);
}
