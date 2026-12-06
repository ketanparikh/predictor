import { defineConfig, type Plugin, type ViteDevServer } from 'vite'
import react from '@vitejs/plugin-react'
import tailwindcss from '@tailwindcss/vite'


import fs from 'fs';
import os from 'os';
import path from 'path';
import crypto from 'crypto';

function getActiveTunnelUrl(): string {
  try {
    const cacheFile = path.resolve(__dirname, '.auction-cache', 'tunnel-url.txt');
    if (fs.existsSync(cacheFile)) {
      const saved = fs.readFileSync(cacheFile, 'utf8').trim();
      if (saved && saved.startsWith('http')) return saved;
    }
  } catch {}
  try {
    const userProfile = process.env.USERPROFILE || 'C:\\Users\\rehet';
    const logDir = path.resolve(userProfile, '.gemini/antigravity/brain');
    if (fs.existsSync(logDir)) {
      const convs = fs.readdirSync(logDir);
      convs.sort((a: string, b: string) => {
        try {
          return fs.statSync(path.join(logDir, b)).mtimeMs - fs.statSync(path.join(logDir, a)).mtimeMs;
        } catch { return 0; }
      });
      for (const conv of convs) {
        const tasksPath = path.join(logDir, conv, '.system_generated', 'tasks');
        if (fs.existsSync(tasksPath)) {
          const files = fs.readdirSync(tasksPath).filter((f: string) => f.endsWith('.log'));
          files.sort((a: string, b: string) => {
            const statA = fs.statSync(path.join(tasksPath, a));
            const statB = fs.statSync(path.join(tasksPath, b));
            return statB.mtimeMs - statA.mtimeMs;
          });
          for (const f of files) {
            const content = fs.readFileSync(path.join(tasksPath, f), 'utf8');
            const match = content.match(/https:\/\/[a-z0-9-]+\.trycloudflare\.com/);
            if (match) {
              return match[0];
            }
          }
        }
      }
    }
  } catch {}
  return 'https://health-massive-mechanism-speed.trycloudflare.com';
}


function getLocalNetworkIp(): string {
  try {
    const ifaces = os.networkInterfaces();
    for (const name of Object.keys(ifaces)) {
      for (const iface of ifaces[name] || []) {
        if (iface.family === 'IPv4' && !iface.internal) {
          return iface.address;
        }
      }
    }
  } catch {}
  return '10.24.68.105';
}

type CategoryKey = 'MEN' | 'WOMEN' | 'KIDS';

interface CategoryStore {
  stateFilePath: string;
  overridesFilePath: string;
  saveLogsFilePath: string;
  state: any;
  overrides: Record<string, any>;
  saveLogs: any[];
  sseClients: Set<any>;
  spectatorSseClients: Set<any>;
  cvcSseClients: Set<any>;
}

function sanitizeStateForSpectator(state: any, category: CategoryKey = 'MEN') {
  if (!state || typeof state !== 'object') return null;
  const teamsRaw = Array.isArray(state.teams) ? state.teams : [];
  const sortedByRemaining = [...teamsRaw].sort((a: any, b: any) => {
    const diff = (Number(b.remainingBudget) || 0) - (Number(a.remainingBudget) || 0);
    return diff !== 0 ? diff : String(a.name || '').localeCompare(String(b.name || ''));
  });
  const rankById = new Map<string, number>();
  sortedByRemaining.forEach((t: any, idx: number) => rankById.set(t.id, idx + 1));
  // Men's public feed hides points. Women's and boys feeds show remaining purse.
  const keepPurse = category !== 'MEN';

  return {
    ...state,
    currentBid: keepPurse ? state.currentBid : 0,
    bidHistory: keepPurse ? state.bidHistory : [],
    transactions: keepPurse ? state.transactions : [],
    teams: teamsRaw.map((t: any) => ({
      ...t,
      ...(keepPurse
        ? {}
        : {
            startingBudget: 0,
            totalSpent: 0,
            remainingBudget: 0,
          }),
      purseRank: rankById.get(t.id) ?? 999,
    })),
    players: (Array.isArray(state.players) ? state.players : []).map((p: any) => ({
      ...p,
      ...(keepPurse
        ? {}
        : {
            basePrice: 0,
            soldPrice: null,
            grade: 'None',
          }),
    })),
  };
}

function getCategoryFromUrl(rawUrl?: string): CategoryKey {
  try {
    if (!rawUrl) return 'MEN';
    const queryIdx = rawUrl.indexOf('?');
    if (queryIdx === -1) return 'MEN';
    const params = new URLSearchParams(rawUrl.slice(queryIdx + 1));
    const cat = String(params.get('category') || '').toUpperCase();
    if (cat === 'WOMEN' || cat === 'KIDS') return cat;
  } catch {}
  return 'MEN';
}

function computeCategorySummary(store: CategoryStore, category: CategoryKey) {
  const players = Array.isArray(store.state?.players) ? store.state.players : [];
  const teams = Array.isArray(store.state?.teams) ? store.state.teams : [];
  const transactions = Array.isArray(store.state?.transactions) ? store.state.transactions : [];
  const currentPlayerId = store.state?.currentPlayerId || null;

  const playersCount = players.length;
  const teamsCount = teams.length || (category === 'MEN' ? 12 : category === 'WOMEN' ? 5 : 4);
  const soldCount = players.filter((p: any) => p.status === 'sold').length;
  const upcomingCount = players.filter((p: any) => p.status === 'upcoming').length;

  let status: 'Not Started' | 'Live' | 'Completed' = 'Not Started';
  if (currentPlayerId || transactions.length > 0 || soldCount > 0) {
    if (playersCount > 0 && upcomingCount === 0 && !currentPlayerId) {
      status = 'Completed';
    } else {
      status = 'Live';
    }
  }

  return { playersCount, teamsCount, soldCount, status };
}

function auctionSyncPlugin(): Plugin {
  const cacheDir = path.resolve(__dirname, '.auction-cache');
  const legacyFilePath = path.resolve(__dirname, '.auction-server-state.json');

  if (!fs.existsSync(cacheDir)) {
    try {
      fs.mkdirSync(cacheDir, { recursive: true });
    } catch {}
  }

  const initStore = (cat: CategoryKey): CategoryStore => {
    const suffix = cat === 'MEN' ? '' : `-${cat.toLowerCase()}`;
    const stateFilePath = path.join(cacheDir, `auction-server-state${suffix}.json`);
    const overridesFilePath = path.join(cacheDir, `player-overrides${suffix}.json`);
    const saveLogsFilePath = path.join(cacheDir, `save-logs${suffix}.json`);

    let state: any = null;
    let overrides: Record<string, any> = {};
    let saveLogs: any[] = [];

    try {
      if (fs.existsSync(stateFilePath)) {
        state = JSON.parse(fs.readFileSync(stateFilePath, 'utf8'));
      } else if (cat === 'MEN' && fs.existsSync(legacyFilePath)) {
        state = JSON.parse(fs.readFileSync(legacyFilePath, 'utf8'));
        try {
          fs.writeFileSync(stateFilePath, JSON.stringify(state), 'utf8');
          fs.unlinkSync(legacyFilePath);
        } catch {}
      }
    } catch {}

    try {
      if (fs.existsSync(overridesFilePath)) {
        overrides = JSON.parse(fs.readFileSync(overridesFilePath, 'utf8')) || {};
      }
    } catch {}

    try {
      if (fs.existsSync(saveLogsFilePath)) {
        saveLogs = JSON.parse(fs.readFileSync(saveLogsFilePath, 'utf8')) || [];
      }
    } catch {}

    return {
      stateFilePath,
      overridesFilePath,
      saveLogsFilePath,
      state,
      overrides,
      saveLogs,
      sseClients: new Set<any>(),
      spectatorSseClients: new Set<any>(),
      cvcSseClients: new Set<any>(),
    };
  };

  const stores: Record<CategoryKey, CategoryStore> = {
    MEN: initStore('MEN'),
    WOMEN: initStore('WOMEN'),
    KIDS: initStore('KIDS'),
  };

  // ================= ADMIN SESSION AUTHENTICATION (LOCALHOST ONLY) =================
  const activeAdminSessions = new Map<string, { expiresAt: number }>();
  const ADMIN_SESSION_TTL_MS = 12 * 60 * 60 * 1000; // 12 hours

  const isLoopbackAdminRequest = (req: any): boolean => {
    if (req.headers?.['x-forwarded-for'] || req.headers?.['cf-connecting-ip']) return false;
    const addr = String(req.socket?.remoteAddress || '');
    return addr === '127.0.0.1' || addr === '::1' || addr === '::ffff:127.0.0.1';
  };

  const extractAdminToken = (req: any): string => {
    const xAdmin = String(req.headers?.['x-admin-token'] || '').trim();
    if (xAdmin) return xAdmin;
    const authHeader = String(req.headers?.authorization || '');
    if (authHeader.startsWith('Bearer ')) {
      return authHeader.slice(7).trim();
    }
    try {
      const rawUrl = req.url || '';
      const qIdx = rawUrl.indexOf('?');
      if (qIdx !== -1) {
        const params = new URLSearchParams(rawUrl.slice(qIdx + 1));
        return String(params.get('adminToken') || '').trim();
      }
    } catch {}
    return '';
  };

  const isValidAdminSession = (req: any): boolean => {
    const token = extractAdminToken(req);
    if (!token) return false;
    const session = activeAdminSessions.get(token);
    if (!session) return false;
    if (Date.now() > session.expiresAt) {
      activeAdminSessions.delete(token);
      return false;
    }
    return true;
  };

  const requireAdmin = (req: any, res: any): boolean => {
    if (isValidAdminSession(req)) return true;
    res.statusCode = 401;
    res.setHeader('Content-Type', 'application/json');
    res.end(JSON.stringify({ error: 'Unauthorized: Valid Administrator session required.' }));
    return false;
  };

  const broadcastStoreUpdate = (category: CategoryKey, store: CategoryStore) => {
    if (!store.state) return;
    const fullMsg = `data: ${JSON.stringify(store.state)}\n\n`;
    for (const client of store.sseClients) {
      try { client.write(fullMsg); } catch { store.sseClients.delete(client); }
    }
    for (const client of store.cvcSseClients) {
      try { client.write(fullMsg); } catch { store.cvcSseClients.delete(client); }
    }
    if (category === 'MEN') {
      for (const client of mensCvcSseClients) {
        try { client.write(fullMsg); } catch { mensCvcSseClients.delete(client); }
      }
    }
    const specPayload = sanitizeStateForSpectator(store.state, category);
    if (specPayload) {
      const specMsg = `data: ${JSON.stringify(specPayload)}\n\n`;
      for (const client of store.spectatorSseClients) {
        try { client.write(specMsg); } catch { store.spectatorSseClients.delete(client); }
      }
    }
  };

  // ================= MEN'S C/VC SERVER-SIDE AUTHENTICATION =================
  const authFilePath = path.join(cacheDir, 'mens-cvc-auth.json');
  const activeCvcSessions = new Map<string, { expiresAt: number }>();
  const mensCvcSseClients = new Set<any>();
  const CVC_SESSION_TTL_MS = 4 * 60 * 60 * 1000; // 4 hours

  const readAuthRecord = (): { salt: string; hash: string } | null => {
    try {
      if (fs.existsSync(authFilePath)) {
        const data = JSON.parse(fs.readFileSync(authFilePath, 'utf8'));
        if (data?.salt && data?.hash) return { salt: data.salt, hash: data.hash };
      }
    } catch {}
    return null;
  };

  const verifyMensCvcPassword = (candidate: string): boolean => {
    const rec = readAuthRecord();
    if (!rec || !candidate) return false;
    try {
      const derived = crypto.scryptSync(candidate, rec.salt, 64);
      const expected = Buffer.from(rec.hash, 'hex');
      if (derived.length !== expected.length) return false;
      return crypto.timingSafeEqual(derived, expected);
    } catch {
      return false;
    }
  };

  const updateMensCvcPassword = (newPassword: string): boolean => {
    try {
      const salt = crypto.randomBytes(16).toString('hex');
      const hash = crypto.scryptSync(newPassword, salt, 64).toString('hex');
      fs.writeFileSync(
        authFilePath,
        JSON.stringify({ algorithm: 'scrypt', salt, hash, updatedAt: new Date().toISOString() }, null, 2),
        'utf8'
      );
      // Invalidate all existing sessions on password change
      activeCvcSessions.clear();
      return true;
    } catch {
      return false;
    }
  };

  const extractCvcToken = (req: any): string => {
    const authHeader = String(req.headers?.['authorization'] || '');
    if (authHeader.toLowerCase().startsWith('bearer ')) {
      return authHeader.slice(7).trim();
    }
    const xToken = String(req.headers?.['x-cvc-token'] || '').trim();
    if (xToken) return xToken;
    try {
      const rawUrl = req.url || '';
      const qIdx = rawUrl.indexOf('?');
      if (qIdx !== -1) {
        const params = new URLSearchParams(rawUrl.slice(qIdx + 1));
        return String(params.get('token') || '').trim();
      }
    } catch {}
    return '';
  };

  const isValidCvcSession = (token: string): boolean => {
    if (!token) return false;
    const session = activeCvcSessions.get(token);
    if (!session) return false;
    if (Date.now() > session.expiresAt) {
      activeCvcSessions.delete(token);
      return false;
    }
    return true;
  };

  return {
    name: 'auction-network-sync-plugin',
    configureServer(server: ViteDevServer) {
      // Periodic heartbeat every 15s to keep Cloudflare tunnel streams alive
      setInterval(() => {
        for (const cat of ['MEN', 'WOMEN', 'KIDS'] as CategoryKey[]) {
          for (const clientSet of [stores[cat].sseClients, stores[cat].spectatorSseClients, stores[cat].cvcSseClients]) {
            for (const client of clientSet) {
              try {
                client.write(': ping\n\n');
              } catch {
                clientSet.delete(client);
              }
            }
          }
        }
      }, 15000);

      server.middlewares.use((req, res, next) => {
        const rawUrl = req.url ? req.url.split('?')[0] : '';
        const url = rawUrl.replace(/^\/auction/, '') || '/';
        const category = getCategoryFromUrl(req.url);
        const store = stores[category];

        // CORS Headers for Wi-Fi devices & remote spectators
        res.setHeader('Access-Control-Allow-Origin', '*');
        res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
        res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization, X-CVC-Token, X-Admin-Token');

        if (req.method === 'OPTIONS') {
          res.statusCode = 204;
          res.end();
          return;
        }

        // 0-admin. Localhost-only Admin Session Bootstrap
        if (url === '/api/admin-auth/session' && req.method === 'GET') {
          if (!isLoopbackAdminRequest(req)) {
            res.statusCode = 403;
            res.setHeader('Content-Type', 'application/json');
            res.end(JSON.stringify({ success: false, error: 'Forbidden: Admin session can only be initialized from the host machine.' }));
            return;
          }
          const token = crypto.randomBytes(32).toString('hex');
          const expiresAt = Date.now() + ADMIN_SESSION_TTL_MS;
          activeAdminSessions.set(token, { expiresAt });
          res.setHeader('Content-Type', 'application/json');
          res.end(JSON.stringify({ success: true, token, expiresAt }));
          return;
        }

        // 0a. Men's C/VC Authentication Endpoints
        if (url === '/api/cvc-auth/login' && req.method === 'POST') {
          let body = '';
          req.on('data', chunk => { body += chunk; });
          req.on('end', () => {
            try {
              const { password } = JSON.parse(body || '{}');
              if (verifyMensCvcPassword(String(password || ''))) {
                const token = crypto.randomBytes(32).toString('hex');
                const expiresAt = Date.now() + CVC_SESSION_TTL_MS;
                activeCvcSessions.set(token, { expiresAt });
                res.setHeader('Content-Type', 'application/json');
                res.end(JSON.stringify({ success: true, token, expiresAt }));
              } else {
                res.statusCode = 401;
                res.setHeader('Content-Type', 'application/json');
                res.end(JSON.stringify({ success: false, error: 'Incorrect password. Access to Men\'s C/VC Window denied.' }));
              }
            } catch {
              res.statusCode = 400;
              res.setHeader('Content-Type', 'application/json');
              res.end(JSON.stringify({ success: false, error: 'Invalid request' }));
            }
          });
          return;
        }

        if (url === '/api/cvc-auth/status' && req.method === 'GET') {
          const token = extractCvcToken(req);
          res.setHeader('Content-Type', 'application/json');
          if (isValidCvcSession(token)) {
            const sess = activeCvcSessions.get(token)!;
            res.end(JSON.stringify({ authenticated: true, expiresAt: sess.expiresAt }));
          } else {
            res.statusCode = 401;
            res.end(JSON.stringify({ authenticated: false }));
          }
          return;
        }

        if (url === '/api/cvc-auth/logout' && req.method === 'POST') {
          const token = extractCvcToken(req);
          if (token) activeCvcSessions.delete(token);
          res.setHeader('Content-Type', 'application/json');
          res.end(JSON.stringify({ success: true }));
          return;
        }

        if (url === '/api/cvc-auth/change-password' && req.method === 'POST') {
          let body = '';
          req.on('data', chunk => { body += chunk; });
          req.on('end', () => {
            try {
              const { currentPassword, newPassword } = JSON.parse(body || '{}');
              if (!verifyMensCvcPassword(String(currentPassword || ''))) {
                res.statusCode = 401;
                res.setHeader('Content-Type', 'application/json');
                res.end(JSON.stringify({ success: false, error: 'Current password is incorrect.' }));
                return;
              }
              const trimmed = String(newPassword || '').trim();
              if (trimmed.length < 4) {
                res.statusCode = 400;
                res.setHeader('Content-Type', 'application/json');
                res.end(JSON.stringify({ success: false, error: 'New password must be at least 4 characters.' }));
                return;
              }
              const ok = updateMensCvcPassword(trimmed);
              res.setHeader('Content-Type', 'application/json');
              res.end(JSON.stringify({ success: ok }));
            } catch {
              res.statusCode = 400;
              res.setHeader('Content-Type', 'application/json');
              res.end(JSON.stringify({ success: false, error: 'Invalid request' }));
            }
          });
          return;
        }

        // Protected Men's C/VC State Endpoint (requires valid server session token)
        if (url === '/api/cvc-state' && req.method === 'GET') {
          if (category === 'MEN') {
            const token = extractCvcToken(req);
            if (!isValidCvcSession(token)) {
              res.statusCode = 401;
              res.setHeader('Content-Type', 'application/json');
              res.end(JSON.stringify({ error: 'Unauthorized: Valid Men\'s C/VC authentication required.' }));
              return;
            }
          }
          res.setHeader('Content-Type', 'application/json');
          res.end(JSON.stringify(store.state || null));
          return;
        }

        // Protected Men's C/VC SSE Stream
        if (url === '/api/cvc-stream') {
          if (category === 'MEN') {
            const token = extractCvcToken(req);
            if (!isValidCvcSession(token)) {
              res.statusCode = 401;
              res.setHeader('Content-Type', 'application/json');
              res.end(JSON.stringify({ error: 'Unauthorized' }));
              return;
            }
          }
          res.writeHead(200, {
            'Content-Type': 'text/event-stream',
            'Cache-Control': 'no-cache, no-transform',
            'Connection': 'keep-alive',
            'X-Accel-Buffering': 'no',
          });
          if (category === 'MEN') {
            mensCvcSseClients.add(res);
          } else {
            store.cvcSseClients.add(res);
          }
          if (store.state) {
            res.write(`data: ${JSON.stringify(store.state)}\n\n`);
          } else {
            res.write(': connected\n\n');
          }
          req.on('close', () => {
            mensCvcSseClients.delete(res);
            store.cvcSseClients.delete(res);
          });
          return;
        }

        // 0. GET active Cloudflare tunnel URL & Local Network IP
        if ((url === '/api/tunnel-url' || url === '/auction/api/tunnel-url') && req.method === 'GET') {
          res.setHeader('Content-Type', 'application/json');
          const tunnelUrl = getActiveTunnelUrl();
          const localIp = getLocalNetworkIp();
          res.end(JSON.stringify({ success: true, tunnelUrl, localIp, port: 5173 }));
          return;
        }

        // 0b. GET summary for all 3 categories (for Auction Selection Screen)
        if (url === '/api/categories-summary' && req.method === 'GET') {
          res.setHeader('Content-Type', 'application/json');
          res.end(
            JSON.stringify({
              MEN: computeCategorySummary(stores.MEN, 'MEN'),
              WOMEN: computeCategorySummary(stores.WOMEN, 'WOMEN'),
              KIDS: computeCategorySummary(stores.KIDS, 'KIDS'),
            })
          );
          return;
        }

        // 1a. Public Sanitized Spectator SSE Stream (Zero financial points or grades exposed)
        if (url === '/api/spectator-stream') {
          res.writeHead(200, {
            'Content-Type': 'text/event-stream',
            'Cache-Control': 'no-cache, no-transform',
            'Connection': 'keep-alive',
            'X-Accel-Buffering': 'no',
          });
          store.spectatorSseClients.add(res);
          const specPayload = sanitizeStateForSpectator(store.state, category);
          if (specPayload) {
            res.write(`data: ${JSON.stringify(specPayload)}\n\n`);
          } else {
            res.write(': connected\n\n');
          }
          req.on('close', () => {
            store.spectatorSseClients.delete(res);
          });
          return;
        }

        // 1b. Public Sanitized Spectator State (Zero financial points or grades exposed)
        if (url === '/api/spectator-state' && req.method === 'GET') {
          res.setHeader('Content-Type', 'application/json');
          res.end(JSON.stringify(sanitizeStateForSpectator(store.state, category)));
          return;
        }

        // 1. SSE Real-Time Stream Endpoint for Admin & Projector (Requires Admin Session)
        if (url === '/api/auction-stream') {
          if (!requireAdmin(req, res)) return;
          res.writeHead(200, {
            'Content-Type': 'text/event-stream',
            'Cache-Control': 'no-cache, no-transform',
            'Connection': 'keep-alive',
            'X-Accel-Buffering': 'no',
          });

          store.sseClients.add(res);

          if (store.state) {
            res.write(`data: ${JSON.stringify(store.state)}\n\n`);
          } else {
            res.write(': connected\n\n');
          }

          req.on('close', () => {
            store.sseClients.delete(res);
          });
          return;
        }

        // 2. GET current state (Requires Admin Session)
        if (url === '/api/auction-state' && req.method === 'GET') {
          if (!requireAdmin(req, res)) return;
          res.setHeader('Content-Type', 'application/json');
          res.end(JSON.stringify(store.state || null));
          return;
        }

        // 3. POST state (admin pushes latest state)
        if (url === '/api/auction-state' && req.method === 'POST') {
          if (!requireAdmin(req, res)) return;
          let body = '';
          req.on('data', chunk => {
            body += chunk;
          });
          req.on('end', () => {
            try {
              if (body) {
                store.state = JSON.parse(body);
                try {
                  fs.writeFileSync(store.stateFilePath, body, 'utf8');
                } catch {}

                broadcastStoreUpdate(category, store);
              }
              res.setHeader('Content-Type', 'application/json');
              res.end(JSON.stringify({ success: true }));
            } catch (err) {
              res.statusCode = 400;
              res.end(JSON.stringify({ error: 'Invalid JSON payload' }));
            }
          });
          return;
        }

        // 3a. GET player overrides (Requires Admin Session)
        if (url === '/api/player-overrides' && req.method === 'GET') {
          if (!requireAdmin(req, res)) return;
          res.setHeader('Content-Type', 'application/json');
          res.end(JSON.stringify(store.overrides || {}));
          return;
        }

        // 3b. POST player overrides (Requires Admin Session)
        if (url === '/api/player-overrides' && req.method === 'POST') {
          if (!requireAdmin(req, res)) return;
          let body = '';
          req.on('data', chunk => { body += chunk; });
          req.on('end', () => {
            try {
              const incoming = JSON.parse(body || '{}');
              store.overrides = { ...store.overrides, ...incoming };
              try {
                fs.writeFileSync(store.overridesFilePath, JSON.stringify(store.overrides, null, 2), 'utf8');
              } catch {}

              if (store.state && Array.isArray(store.state.players)) {
                const nameMap = new Map();
                Object.values(store.overrides).forEach((patch: any) => {
                  if (patch && patch.name) {
                    const k = String(patch.name).toLowerCase().replace(/[^a-z0-9]/g, '');
                    nameMap.set(k, patch);
                  }
                });

                store.state.players = store.state.players.map((p: any) => {
                  const nameKey = String(p.name || '').toLowerCase().replace(/[^a-z0-9]/g, '');
                  const ovr = store.overrides[p.id] || nameMap.get(nameKey);
                  return ovr ? { ...p, ...ovr } : p;
                });
                try {
                  fs.writeFileSync(store.stateFilePath, JSON.stringify(store.state), 'utf8');
                } catch {}

                broadcastStoreUpdate(category, store);
              }

              res.setHeader('Content-Type', 'application/json');
              res.end(JSON.stringify({ success: true, overrides: store.overrides }));
            } catch (err) {
              res.statusCode = 400;
              res.end(JSON.stringify({ error: 'Invalid JSON payload' }));
            }
          });
          return;
        }

        // 3c. GET save logs (Requires Admin Session)
        if (url === '/api/save-logs' && req.method === 'GET') {
          if (!requireAdmin(req, res)) return;
          res.setHeader('Content-Type', 'application/json');
          res.end(JSON.stringify(store.saveLogs || []));
          return;
        }

        if ((url === '/api/save-logs-reset' || url === '/auction/api/save-logs-reset') && req.method === 'POST') {
          if (!requireAdmin(req, res)) return;
          let body = '';
          req.on('data', chunk => { body += chunk; });
          req.on('end', () => {
            try {
              const payload = JSON.parse(body || '{}');
              store.saveLogs = Array.isArray(payload.logs) ? payload.logs : [];
              try {
                fs.writeFileSync(store.saveLogsFilePath, JSON.stringify(store.saveLogs, null, 2), 'utf8');
              } catch {}
              res.setHeader('Content-Type', 'application/json');
              res.end(JSON.stringify({ success: true, count: store.saveLogs.length }));
            } catch (err) {
              res.statusCode = 400;
              res.end(JSON.stringify({ error: 'Invalid JSON payload' }));
            }
          });
          return;
        }

        // 3d. POST save logs (record an administrative edit or action permanently)
        if (url === '/api/save-logs' && req.method === 'POST') {
          if (!requireAdmin(req, res)) return;
          let body = '';
          req.on('data', chunk => { body += chunk; });
          req.on('end', () => {
            try {
              const newEntry = JSON.parse(body || '{}');
              if (newEntry && newEntry.id) {
                store.saveLogs = [newEntry, ...store.saveLogs.filter((l: any) => l.id !== newEntry.id)].slice(0, 500);
                try {
                  fs.writeFileSync(store.saveLogsFilePath, JSON.stringify(store.saveLogs, null, 2), 'utf8');
                } catch {}
              }
              res.setHeader('Content-Type', 'application/json');
              res.end(JSON.stringify({ success: true }));
            } catch (err) {
              res.statusCode = 400;
              res.end(JSON.stringify({ error: 'Invalid JSON payload' }));
            }
          });
          return;
        }

        // 3e. POST /api/auction-restart (Atomic restart preserving captains, vice-captains & player edits)
        if ((url === '/api/auction-restart' || url === '/auction/api/auction-restart') && req.method === 'POST') {
          if (!requireAdmin(req, res)) return;
          let body = '';
          req.on('data', chunk => { body += chunk; });
          req.on('end', () => {
            try {
              const meta = JSON.parse(body || '{}');
              if (store.state) {
                let reversedCount = 0;
                let returnedCount = 0;

                if (Array.isArray(meta.teams) && Array.isArray(meta.players)) {
                  store.state.teams = meta.teams;
                  store.state.players = meta.players;
                  store.state.transactions = [];
                } else {
                  const isLeadershipInServer = (player: any) => {
                    return (store.state.teams || []).some((t: any) => {
                      if (t.captainPlayerId === player.id || t.viceCaptainPlayerId === player.id) return true;
                      if (player.captainOfTeamId === t.id || player.viceCaptainOfTeamId === t.id) return true;
                      if ((player.isCaptain || player.isPreAssignedCaptain) && (player.teamId === t.id || (t.squad && t.squad.includes(player.id)))) return true;
                      if ((player.isViceCaptain || player.isPreAssignedViceCaptain) && (player.teamId === t.id || (t.squad && t.squad.includes(player.id)))) return true;
                      if (t.captain && player.name && player.name.trim().toLowerCase() === t.captain.trim().toLowerCase()) return true;
                      if (t.viceCaptain && player.name && player.name.trim().toLowerCase() === t.viceCaptain.trim().toLowerCase()) return true;
                      return false;
                    });
                  };

                  if (Array.isArray(store.state.players)) {
                    store.state.players = store.state.players.map((p: any) => {
                      if (isLeadershipInServer(p)) {
                        return {
                          ...p,
                          status: 'sold',
                          soldPrice: p.soldPrice !== null && p.soldPrice !== undefined ? p.soldPrice : 0,
                        };
                      }
                      if (p.status === 'sold' || p.status === 'unsold' || p.teamId) {
                        returnedCount++;
                      }
                      return {
                        ...p,
                        status: 'upcoming',
                        basePrice: 1000,
                        soldPrice: null,
                        teamId: null,
                        soldToTeamId: undefined,
                      };
                    });
                  }

                  if (Array.isArray(store.state.transactions)) {
                    reversedCount = store.state.transactions.length;
                    store.state.transactions = [];
                  }

                  const startBudget = store.state.rules?.startingBudget || 100000;
                  const playerMap = new Map((store.state.players || []).map((p: any) => [p.id, p]));
                  if (Array.isArray(store.state.teams)) {
                    store.state.teams = store.state.teams.map((t: any) => {
                      const capPlayer: any = t.captainPlayerId ? playerMap.get(t.captainPlayerId) : (store.state.players || []).find((p: any) => t.captain && p.name && p.name.trim().toLowerCase() === t.captain.trim().toLowerCase());
                      const vcPlayer: any = t.viceCaptainPlayerId ? playerMap.get(t.viceCaptainPlayerId) : (store.state.players || []).find((p: any) => t.viceCaptain && p.name && p.name.trim().toLowerCase() === t.viceCaptain.trim().toLowerCase());

                      const preservedSquad: string[] = [];
                      if (capPlayer && !preservedSquad.includes(capPlayer.id)) preservedSquad.push(capPlayer.id);
                      if (vcPlayer && !preservedSquad.includes(vcPlayer.id)) preservedSquad.push(vcPlayer.id);

                      const capCost = Number(capPlayer?.soldPrice || 0);
                      const vcCost = Number(vcPlayer?.soldPrice || 0);
                      const leadershipCost = capCost + vcCost;

                      return {
                        ...t,
                        captain: capPlayer ? capPlayer.name : t.captain,
                        captainPlayerId: capPlayer ? capPlayer.id : t.captainPlayerId,
                        viceCaptain: vcPlayer ? vcPlayer.name : t.viceCaptain,
                        viceCaptainPlayerId: vcPlayer ? vcPlayer.id : t.viceCaptainPlayerId,
                        startingBudget: startBudget,
                        totalSpent: leadershipCost,
                        remainingBudget: Math.max(0, startBudget - leadershipCost),
                        squad: preservedSquad,
                      };
                    });
                  }
                }

                store.state.currentPlayerId = null;
                store.state.currentBid = 0;
                store.state.currentBidderId = null;
                store.state.bidHistory = [];

                try {
                  fs.writeFileSync(store.stateFilePath, JSON.stringify(store.state), 'utf8');
                } catch {}

                const logEntry = {
                  id: `restart-${Date.now()}`,
                  timestamp: new Date().toISOString(),
                  type: 'restart',
                  status: 'success',
                  description: `Auction restarted: ${reversedCount} auction transactions reversed, ${returnedCount} players returned to pool. Captain & Vice-Captain allotments preserved.`,
                  action: 'Auction Restarted',
                  modifiedBy: meta.modifiedBy || 'Administrator',
                  date: new Date().toLocaleDateString('en-IN', { day: 'numeric', month: 'long', year: 'numeric' }),
                  time: new Date().toLocaleTimeString('en-IN', { hour: '2-digit', minute: '2-digit', second: '2-digit' }),
                  metadata: {
                    reversedCount,
                    returnedCount,
                    captainVcPreserved: true,
                    clearedDatabase: Boolean(meta.clearLogs),
                  },
                };
                store.saveLogs = meta.clearLogs ? [logEntry] : [logEntry, ...store.saveLogs].slice(0, 500);
                try {
                  fs.writeFileSync(store.saveLogsFilePath, JSON.stringify(store.saveLogs, null, 2), 'utf8');
                } catch {}

                broadcastStoreUpdate(category, store);

                res.setHeader('Content-Type', 'application/json');
                res.end(JSON.stringify({ success: true, reversedCount, returnedCount, state: store.state, log: logEntry }));
                return;
              }

              res.setHeader('Content-Type', 'application/json');
              res.end(JSON.stringify({ success: true }));
            } catch (err) {
              res.statusCode = 400;
              res.end(JSON.stringify({ error: 'Failed to restart auction' }));
            }
          });
          return;
        }

        // 3f. POST /api/auction-clear-history (Clear transaction & bid records without touching player ownership)
        if (url === '/api/auction-clear-history' && req.method === 'POST') {
          if (!requireAdmin(req, res)) return;
          let body = '';
          req.on('data', chunk => { body += chunk; });
          req.on('end', () => {
            try {
              const meta = JSON.parse(body || '{}');
              let deletedCount = 0;
              if (store.state) {
                if (Array.isArray(store.state.transactions)) {
                  deletedCount = store.state.transactions.length;
                  store.state.transactions = [];
                }
                store.state.bidHistory = [];

                try {
                  fs.writeFileSync(store.stateFilePath, JSON.stringify(store.state), 'utf8');
                } catch {}

                const logEntry = {
                  id: `clear-history-${Date.now()}`,
                  timestamp: new Date().toISOString(),
                  type: 'clear_history',
                  status: 'success',
                  description: `Auction history cleared: ${deletedCount} transaction records deleted. Player ownership & team configurations preserved.`,
                  action: 'Auction History Cleared',
                  modifiedBy: meta.modifiedBy || 'Administrator',
                  date: new Date().toLocaleDateString('en-IN', { day: 'numeric', month: 'long', year: 'numeric' }),
                  time: new Date().toLocaleTimeString('en-IN', { hour: '2-digit', minute: '2-digit', second: '2-digit' }),
                  metadata: {
                    deletedCount,
                    playerOwnershipPreserved: true,
                  },
                };
                store.saveLogs = [logEntry, ...store.saveLogs].slice(0, 500);
                try {
                  fs.writeFileSync(store.saveLogsFilePath, JSON.stringify(store.saveLogs, null, 2), 'utf8');
                } catch {}

                broadcastStoreUpdate(category, store);

                res.setHeader('Content-Type', 'application/json');
                res.end(JSON.stringify({ success: true, deletedCount, log: logEntry }));
                return;
              }

              res.setHeader('Content-Type', 'application/json');
              res.end(JSON.stringify({ success: true, deletedCount: 0 }));
            } catch (err) {
              res.statusCode = 400;
              res.end(JSON.stringify({ error: 'Failed to clear auction history' }));
            }
          });
          return;
        }

        // 4. POST /api/fetch-cricheroes (Server Proxy for CricHeroes & chshare.link)
        if (url === '/api/fetch-cricheroes' && req.method === 'POST') {
          let body = '';
          req.on('data', chunk => {
            body += chunk;
          });
          req.on('end', async () => {
            try {
              const { urlOrId } = JSON.parse(body || '{}');
              if (!urlOrId || typeof urlOrId !== 'string') {
                res.statusCode = 400;
                res.setHeader('Content-Type', 'application/json');
                res.end(JSON.stringify({ success: false, error: 'Please provide a valid CricHeroes profile link, chshare.link, or player ID' }));
                return;
              }

              let input = urlOrId.trim();

              // Extract first URL if input is wrapped in WhatsApp or share text
              const extractedUrlMatch = input.match(/https?:\/\/[^\s"'<>]+/i);
              if (extractedUrlMatch) {
                input = extractedUrlMatch[0];
              }

              let resolvedPlayerId: string | null = null;
              let targetUrl = input;

              // Handle chshare.link official mobile app share shortlinks (e.g. https://chshare.link/player/oSHh0e)
              if (input.includes('chshare.link')) {
                try {
                  const chShareRes = await fetch(input, {
                    headers: {
                      'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
                      'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
                    },
                    redirect: 'follow',
                  });

                  if (chShareRes.ok) {
                    const chShareHtml = await chShareRes.text();

                    // 1. Try Next.js __NEXT_DATA__ payload
                    const nextDataMatch = chShareHtml.match(/<script id="__NEXT_DATA__"[^>]*>([\s\S]*?)<\/script>/);
                    if (nextDataMatch) {
                      try {
                        const parsedNext = JSON.parse(nextDataMatch[1]);
                        const destUrl = parsedNext?.props?.pageProps?.link_data?.url;
                        const matchId = destUrl?.match(/player-profile\/(\d+)/i);
                        if (matchId) {
                          resolvedPlayerId = matchId[1];
                        }
                      } catch {}
                    }

                    // 2. Direct regex in HTML if __NEXT_DATA__ parsing was insufficient
                    if (!resolvedPlayerId) {
                      const idInHtml = chShareHtml.match(/player-profile\/(\d+)/i) || chShareHtml.match(/"url":\s*"(?:https?:\\\/\\\/[^"]*cricheroes\.com\\\/player-profile\\\/(\d+))/i);
                      if (idInHtml) {
                        resolvedPlayerId = idInHtml[1];
                      }
                    }

                    // 3. Check if redirect changed final URL
                    if (!resolvedPlayerId && chShareRes.url && chShareRes.url.includes('player-profile')) {
                      const finalUrlId = chShareRes.url.match(/player-profile\/(\d+)/i);
                      if (finalUrlId) {
                        resolvedPlayerId = finalUrlId[1];
                      }
                    }
                  }
                } catch (chErr) {
                  console.warn('Error resolving chshare.link:', chErr);
                }
              }

              // Handle direct cricheroes player-profile link or raw numeric ID
              if (!resolvedPlayerId) {
                const idMatch = input.match(/(?:player-profile|cricketer)\/(\d+)/i) || input.match(/^(\d+)$/);
                if (idMatch) {
                  resolvedPlayerId = idMatch[1];
                }
              }

              // Construct the destination URL with the full RSC matches payload
              if (resolvedPlayerId) {
                targetUrl = `https://cricheroes.com/player-profile/${resolvedPlayerId}/player/matches`;
              } else if (!targetUrl.startsWith('http')) {
                targetUrl = `https://cricheroes.com/player-profile/${targetUrl}/player/matches`;
              }

              const response = await fetch(targetUrl, {
                headers: {
                  'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
                  'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
                },
                redirect: 'follow',
              });

              if (!response.ok) {
                res.statusCode = response.status;
                res.setHeader('Content-Type', 'application/json');
                res.end(JSON.stringify({ success: false, error: `CricHeroes responded with status ${response.status}. Please check the profile URL or ID.` }));
                return;
              }

              const html = await response.text();
              res.setHeader('Content-Type', 'application/json');
              res.end(JSON.stringify({ success: true, html, finalUrl: response.url, playerId: resolvedPlayerId }));
            } catch (err: any) {
              res.statusCode = 500;
              res.setHeader('Content-Type', 'application/json');
              res.end(JSON.stringify({ success: false, error: err?.message || 'Failed to communicate with CricHeroes' }));
            }
          });
          return;
        }

        next();
      });
    },
  };
}

// https://vite.dev/config/
export default defineConfig({
  base: '/auction/',
  build: {
    outDir: '../web/auction',
    emptyOutDir: true,
  },
  plugins: [react(), tailwindcss(), auctionSyncPlugin()],
  server: {
    host: true,
    port: 5173,
    allowedHosts: true,
    watch: {
      ignored: [
        '**/.auction-cache/**',
        '**/.auction-server-state*.json',
        '**/*.exe',
        '**/*.log',
      ],
    },
  },
})


