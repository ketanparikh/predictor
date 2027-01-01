import * as admin from 'firebase-admin';
import { rulesFromMap, scoreFantasyEntry } from './fantasy_scoring';

const db = () => admin.firestore();

function teamKey(name: string): string {
  return name.toLowerCase().replace(/[^a-z0-9]/g, '');
}

function sameTeam(a: string, b: string): boolean {
  const left = teamKey(a);
  const right = teamKey(b);
  if (!left || !right) return false;
  if (left === right) return true;
  if (left.includes(right) || right.includes(left)) {
    return left.length >= 5 && right.length >= 5;
  }
  return false;
}

function matchHasTeams(team1: string, team2: string, a: string, b: string): boolean {
  return (sameTeam(team1, a) && sameTeam(team2, b)) ||
    (sameTeam(team1, b) && sameTeam(team2, a));
}

function parseIsoDate(raw: string): string {
  const value = raw.trim();
  if (!value) return '';
  const iso = /^(\d{4}-\d{2}-\d{2})/.exec(value);
  if (iso) return iso[1];
  const parsed = Date.parse(value);
  if (!Number.isNaN(parsed) && /[A-Za-z]{3}/.test(value) && /\d{4}/.test(value)) {
    return new Date(parsed).toISOString().slice(0, 10);
  }
  return '';
}

function sameFantasySlot(data: Record<string, any>, score: Record<string, any>): boolean {
  const fantasyDate = parseIsoDate(`${data.date || ''}`);
  const scoreDate = parseIsoDate(`${score.matchDate || ''}`) || parseIsoDate(`${score.dayName || ''}`);
  if (fantasyDate && scoreDate && fantasyDate !== scoreDate) {
    return false;
  }
  const fantasyTime = `${data.time || ''}`.toLowerCase().replace(/[–—]/g, '-').replace(/\s+/g, '');
  const scoreTime = `${score.matchTime || ''}`.toLowerCase().replace(/[–—]/g, '-').replace(/\s+/g, '');
  if (fantasyTime && scoreTime && fantasyTime !== scoreTime && !fantasyTime.includes('-') && !scoreTime.includes('-')) {
    return false;
  }
  if (fantasyDate && scoreDate) return true;
  if (!fantasyDate || !scoreDate) {
    return !fantasyTime || !scoreTime || fantasyTime === scoreTime || fantasyTime.includes('-') || scoreTime.includes('-');
  }
  return true;
}

async function fantasyMatchIdsForScore(
  liveMatchId: string,
  score: Record<string, any>,
): Promise<string[]> {
  const ids = new Set<string>();
  const direct = await db().collection('fantasy').doc(liveMatchId).get();
  if (direct.exists) ids.add(liveMatchId);

  const fantasySnap = await db().collection('fantasy').get();
  for (const doc of fantasySnap.docs) {
    const data = doc.data();
    if (data.liveMatchId === liveMatchId) {
      ids.add(doc.id);
      continue;
    }
    const team1 = `${data.team1 || ''}`;
    const team2 = `${data.team2 || ''}`;
    if (team1 && team2 && matchHasTeams(team1, team2, `${score.team1 || ''}`, `${score.team2 || ''}`)) {
      if (sameFantasySlot(data, score)) ids.add(doc.id);
    }
  }

  const entriesSnap = await db().collectionGroup('entries').get();
  for (const doc of entriesSnap.docs) {
    const matchRef = doc.ref.parent.parent;
    if (!matchRef || matchRef.parent.id !== 'fantasy') continue;
    if (matchRef.id === liveMatchId) ids.add(matchRef.id);
  }
  return [...ids];
}

export async function reconcileFantasyMatch(
  matchId: string,
  score: Record<string, any>,
): Promise<number> {
  const rulesSnap = await db().collection('config').doc('fantasyScoring').get();
  const rules = rulesFromMap(rulesSnap.data());
  const entriesSnap = await db()
    .collection('fantasy')
    .doc(matchId)
    .collection('entries')
    .get();

  const batch = db().batch();
  const matchRef = db().collection('fantasy').doc(matchId);
  batch.set(
    matchRef,
    {
      matchId,
      liveMatchId: score.matchId || matchId,
      team1: score.team1 || '',
      team2: score.team2 || '',
      reconciled: true,
      rules,
      reconciledAt: admin.firestore.FieldValue.serverTimestamp(),
    },
    { merge: true },
  );

  for (const entryDoc of entriesSnap.docs) {
    const entry = entryDoc.data();
    const result = scoreFantasyEntry(score, entry, rules);
    batch.set(
      matchRef.collection('scores').doc(entryDoc.id),
      {
        userId: entryDoc.id,
        userName: entry.userName || 'Player',
        matchId,
        total: result.total,
        byPlayer: result.byPlayer,
        reconciledAt: admin.firestore.FieldValue.serverTimestamp(),
      },
    );
  }
  await batch.commit();
  return entriesSnap.size;
}

export async function reconcileFantasyForLiveScore(
  liveMatchId: string,
  score: Record<string, any>,
): Promise<number> {
  if (`${score.status || ''}` !== 'completed') return 0;
  const matchIds = await fantasyMatchIdsForScore(liveMatchId, score);
  let total = 0;
  for (const matchId of matchIds) {
    total += await reconcileFantasyMatch(matchId, { ...score, matchId: liveMatchId });
  }
  return total;
}

export async function reconcileAllCompletedFantasy(): Promise<number> {
  const scoresSnap = await db().collection('liveScores').get();
  let total = 0;
  for (const doc of scoresSnap.docs) {
    const score = doc.data();
    if (`${score.status || ''}` !== 'completed') continue;
    total += await reconcileFantasyForLiveScore(doc.id, score);
  }
  return total;
}
