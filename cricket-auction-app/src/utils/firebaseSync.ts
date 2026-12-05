import { initializeApp, getApps } from 'firebase/app';
import { getAuth } from 'firebase/auth';
import {
  doc,
  getDoc,
  getFirestore,
  onSnapshot,
  setDoc,
  type Firestore,
} from 'firebase/firestore';
import type { AppStoredState } from './storage';
import type { AuctionCategory, Player, SaveLogEntry } from '../types/auction';
import { loadPlayerOverrides, loadSaveLogs } from './storage';
import { careerToAuctionStats, findJcplPlayer, getJcplIndex } from './jcplStats';
import bundledJcpl4 from '../data/jcpl4Registrations.json';

const firebaseConfig = {
  apiKey: 'AIzaSyBdAGuFc3XcuBaJAu5YuI51B1q3q_cR4R4',
  authDomain: 'predictor-jcpl.firebaseapp.com',
  projectId: 'predictor-jcpl',
  storageBucket: 'predictor-jcpl.firebasestorage.app',
  messagingSenderId: '318152754285',
  appId: '1:318152754285:web:c2cecf045210c3c8422b64',
};

const STATE_COLLECTION = 'auctionLive';

function stateDocId(category: AuctionCategory = 'MEN') {
  if (category === 'WOMEN') return 'womens';
  if (category === 'KIDS') return 'kids';
  return 'mens';
}
const STATS_DOC = ['playerStats', 'catalog'] as const;
const SCOREBOARD_DOC = ['config', 'liveScoreboard'] as const;

let db: Firestore | null = null;
let authReady: Promise<void> | null = null;

function initFirebase() {
  if (typeof window === 'undefined') return;
  if (db) return;
  const app = getApps()[0] ?? initializeApp(firebaseConfig);
  db = getFirestore(app);
  const auth = getAuth(app);
  // Wait for the Google session already stored by the JCPL app. Do not sign in
  // anonymously: that would replace the admin user, and Firestore only accepts
  // auction writes from an allowlisted admin. Reads stay public.
  authReady = auth.authStateReady();
}

function parseAuctionState(raw: unknown): AppStoredState | null {
  if (typeof raw !== 'string') return null;
  try {
    const parsed = JSON.parse(raw) as AppStoredState;
    if (parsed?.teams && parsed?.players) return parsed;
  } catch {}
  return null;
}

const DEFAULT_MENS_CVC_SHA256 = '4e16764361f0f3a5b6d9908c640fce1bb6ed4fc0112961afadecdb669e06fcb7'; // JCPL-MENS

async function sha256Hex(text: string): Promise<string> {
  if (typeof window === 'undefined' || !window.crypto?.subtle) return '';
  const data = new TextEncoder().encode(text);
  const hashBuffer = await window.crypto.subtle.digest('SHA-256', data);
  return Array.from(new Uint8Array(hashBuffer))
    .map(b => b.toString(16).padStart(2, '0'))
    .join('');
}

export async function verifyMensCvcPasswordInFirestore(password: string): Promise<boolean> {
  const trimmed = String(password || '').trim();
  if (!trimmed) return false;
  const candidateHash = await sha256Hex(trimmed);
  if (!candidateHash) return trimmed === 'JCPL-MENS';
  try {
    initFirebase();
    if (db) {
      await authReady;
      const snap = await getDoc(doc(db, STATE_COLLECTION, 'mensCvcAuth'));
      const storedHash = snap.exists() ? String(snap.data()?.sha256 || '') : '';
      if (storedHash) {
        return candidateHash === storedHash;
      }
    }
  } catch {}
  return candidateHash === DEFAULT_MENS_CVC_SHA256;
}

export async function updateMensCvcPasswordInFirestore(newPassword: string): Promise<boolean> {
  const trimmed = String(newPassword || '').trim();
  if (!trimmed || trimmed.length < 4) return false;
  try {
    initFirebase();
    if (!db) return false;
    await authReady;
    const sha256 = await sha256Hex(trimmed);
    if (!sha256) return false;
    await setDoc(doc(db, STATE_COLLECTION, 'mensCvcAuth'), {
      sha256,
      updatedAt: Date.now(),
    });
    return true;
  } catch (err) {
    console.warn('Failed to update Men\'s C/VC password in Firestore:', err);
    return false;
  }
}

export type AuctionCloudRecord = {
  state: AppStoredState | null;
  playerOverrides: Record<string, Partial<Player>>;
  saveLogs: SaveLogEntry[];
};

function emptyCloud(): AuctionCloudRecord {
  return { state: null, playerOverrides: {}, saveLogs: [] };
}

function readOverrides(raw: unknown): Record<string, Partial<Player>> {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return {};
  return raw as Record<string, Partial<Player>>;
}

function readLogs(raw: unknown): SaveLogEntry[] {
  if (!Array.isArray(raw)) return [];
  return raw.filter((entry) => entry && typeof entry === 'object' && typeof entry.id === 'string') as SaveLogEntry[];
}

function compactLogs(logs: SaveLogEntry[]): SaveLogEntry[] {
  return logs.slice(0, 100).map((entry) => {
    const { metadata: _metadata, ...rest } = entry;
    return rest;
  });
}

function cloudFromData(data: Record<string, unknown> | undefined): AuctionCloudRecord {
  if (!data) return emptyCloud();
  return {
    state: parseAuctionState(data.json),
    playerOverrides: readOverrides(data.playerOverrides),
    saveLogs: readLogs(data.saveLogs),
  };
}

export async function loadAuctionCloud(
  category: AuctionCategory = 'MEN',
): Promise<AuctionCloudRecord> {
  try {
    initFirebase();
    if (!db) return emptyCloud();
    await authReady;
    const snap = await getDoc(doc(db, STATE_COLLECTION, stateDocId(category)));
    const cloud = cloudFromData(snap.data() as Record<string, unknown> | undefined);
    if (cloud.state || category !== 'MEN') return cloud;
    const legacy = await getDoc(doc(db, STATE_COLLECTION, 'current'));
    return cloudFromData(legacy.data() as Record<string, unknown> | undefined);
  } catch {
    return emptyCloud();
  }
}

export async function loadAuctionStateFromFirestore(
  category: AuctionCategory = 'MEN',
): Promise<AppStoredState | null> {
  const cloud = await loadAuctionCloud(category);
  return cloud.state;
}

export async function pushAuctionStateToFirestore(
  state: AppStoredState,
  category: AuctionCategory = 'MEN',
) {
  try {
    initFirebase();
    if (!db) return;
    await authReady;
    const payload = {
      json: JSON.stringify(state),
      updatedAt: Date.now(),
      playerCount: state.players?.length || 0,
      teamCount: state.teams?.length || 0,
      category,
      playerOverrides: loadPlayerOverrides(category),
      saveLogs: compactLogs(loadSaveLogs(category)),
    };
    await setDoc(doc(db, STATE_COLLECTION, stateDocId(category)), payload);
    if (category === 'MEN') {
      await setDoc(doc(db, STATE_COLLECTION, 'current'), payload);
    }
  } catch (err) {
    console.warn('Firestore state sync failed (falling back to local/server cache):', err);
  }
}

export function subscribeAuctionStateFromFirestore(
  onState: (state: AppStoredState) => void,
  category: AuctionCategory = 'MEN',
): () => void {
  try {
    initFirebase();
    if (!db) return () => {};
    return onSnapshot(doc(db, STATE_COLLECTION, stateDocId(category)), (snap: any) => {
      const parsed = parseAuctionState(snap.data()?.json);
      if (parsed) onState(parsed);
    });
  } catch {
    return () => {};
  }
}

function excelRosterPlayers() {
  const rows = ((bundledJcpl4 as { players?: Array<{
    name?: string;
    skill?: string;
    cricheroesUrl?: string;
    category?: string;
    playerId?: number | null;
    matches?: number;
    runs?: number;
    wickets?: number;
    average?: number | null;
    strikeRate?: number | null;
    highestScore?: string | number;
    fifties?: number;
    hundreds?: number;
    bowlingAverage?: number | null;
    economyRate?: number | null;
    bestBowling?: string;
    catches?: number;
    stumpings?: number;
  }> }).players || [])
    .filter((row) => {
      const category = String(row.category || '').toLowerCase();
      return category.includes('men') && !category.includes('women') && !category.includes('boy') && !category.includes('girl');
    });
  return rows.map((row, index) => {
    const name = String(row.name || '').trim();
    const hit = findJcplPlayer(name, row.cricheroesUrl);
    const bundledHasStats = Number(row.matches || 0) + Number(row.runs || 0) + Number(row.wickets || 0) > 0;
    return {
      id: `jcpl4-${index}`,
      name,
      jcplPlayerId: row.playerId || hit?.playerId || null,
      jcplSeasons: hit?.seasons.map((s) => `${s.seasonLabel} ${s.category}`) || ['JCPL 4'],
      stats: bundledHasStats ? {
        matches: Number(row.matches || 0),
        runs: Number(row.runs || 0),
        average: Number(row.average || 0),
        strikeRate: Number(row.strikeRate || 0),
        highestScore: Number(String(row.highestScore ?? '').replace(/[^0-9.]/g, '')) || 0,
        fifties: Number(row.fifties || 0),
        hundreds: Number(row.hundreds || 0),
        wickets: Number(row.wickets || 0),
        bowlingAverage: Number(row.bowlingAverage || 0),
        economyRate: Number(row.economyRate || 0),
        bestBowling: String(row.bestBowling || ''),
        catches: Number(row.catches || 0),
        stumpings: Number(row.stumpings || 0),
      } : hit ? careerToAuctionStats(hit) : {
        matches: 0,
        runs: 0,
        average: 0,
        strikeRate: 0,
        highestScore: 0,
        fifties: 0,
        hundreds: 0,
        wickets: 0,
        bowlingAverage: 0,
        economyRate: 0,
        bestBowling: '',
        catches: 0,
        stumpings: 0,
      },
      teamId: null,
      grade: 'C',
      role: row.skill || '',
      soldPrice: null,
      status: 'upcoming',
    };
  });
}

export async function pushPlayerStatsCatalogToFirestore(players: Player[] = []) {
  try {
    initFirebase();
    if (!db) return;
    await authReady;
    const auctionPlayers = players.length
      ? players.map((p) => ({
        id: p.id,
        name: p.name,
        jcplPlayerId: p.jcplPlayerId || null,
        jcplSeasons: p.jcplSeasons || [],
        stats: p.stats,
        teamId: p.teamId || null,
        grade: p.grade,
        role: p.role,
        soldPrice: p.soldPrice || null,
        status: p.status,
      }))
      : excelRosterPlayers();
    await setDoc(doc(db, STATS_DOC[0], STATS_DOC[1]), {
      jcpl: getJcplIndex(),
      auctionPlayers,
      updatedAt: Date.now(),
    });
  } catch {}
}

export async function pushLiveScoreboardConfig(config: Record<string, unknown>) {
  try {
    initFirebase();
    if (!db) return;
    await authReady;
    await setDoc(doc(db, SCOREBOARD_DOC[0], SCOREBOARD_DOC[1]), {
      ...config,
      updatedAt: Date.now(),
    });
  } catch {}
}
