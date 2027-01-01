"use strict";
var __createBinding = (this && this.__createBinding) || (Object.create ? (function(o, m, k, k2) {
    if (k2 === undefined) k2 = k;
    var desc = Object.getOwnPropertyDescriptor(m, k);
    if (!desc || ("get" in desc ? !m.__esModule : desc.writable || desc.configurable)) {
      desc = { enumerable: true, get: function() { return m[k]; } };
    }
    Object.defineProperty(o, k2, desc);
}) : (function(o, m, k, k2) {
    if (k2 === undefined) k2 = k;
    o[k2] = m[k];
}));
var __setModuleDefault = (this && this.__setModuleDefault) || (Object.create ? (function(o, v) {
    Object.defineProperty(o, "default", { enumerable: true, value: v });
}) : function(o, v) {
    o["default"] = v;
});
var __importStar = (this && this.__importStar) || (function () {
    var ownKeys = function(o) {
        ownKeys = Object.getOwnPropertyNames || function (o) {
            var ar = [];
            for (var k in o) if (Object.prototype.hasOwnProperty.call(o, k)) ar[ar.length] = k;
            return ar;
        };
        return ownKeys(o);
    };
    return function (mod) {
        if (mod && mod.__esModule) return mod;
        var result = {};
        if (mod != null) for (var k = ownKeys(mod), i = 0; i < k.length; i++) if (k[i] !== "default") __createBinding(result, mod, k[i]);
        __setModuleDefault(result, mod);
        return result;
    };
})();
Object.defineProperty(exports, "__esModule", { value: true });
exports.reconcileFantasyMatch = reconcileFantasyMatch;
exports.reconcileFantasyForLiveScore = reconcileFantasyForLiveScore;
exports.reconcileAllCompletedFantasy = reconcileAllCompletedFantasy;
const admin = __importStar(require("firebase-admin"));
const fantasy_scoring_1 = require("./fantasy_scoring");
const db = () => admin.firestore();
function teamKey(name) {
    return name.toLowerCase().replace(/[^a-z0-9]/g, '');
}
function sameTeam(a, b) {
    const left = teamKey(a);
    const right = teamKey(b);
    if (!left || !right)
        return false;
    if (left === right)
        return true;
    if (left.includes(right) || right.includes(left)) {
        return left.length >= 5 && right.length >= 5;
    }
    return false;
}
function matchHasTeams(team1, team2, a, b) {
    return (sameTeam(team1, a) && sameTeam(team2, b)) ||
        (sameTeam(team1, b) && sameTeam(team2, a));
}
function parseIsoDate(raw) {
    const value = raw.trim();
    if (!value)
        return '';
    const iso = /^(\d{4}-\d{2}-\d{2})/.exec(value);
    if (iso)
        return iso[1];
    const parsed = Date.parse(value);
    if (!Number.isNaN(parsed) && /[A-Za-z]{3}/.test(value) && /\d{4}/.test(value)) {
        return new Date(parsed).toISOString().slice(0, 10);
    }
    return '';
}
function sameFantasySlot(data, score) {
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
    if (fantasyDate && scoreDate)
        return true;
    if (!fantasyDate || !scoreDate) {
        return !fantasyTime || !scoreTime || fantasyTime === scoreTime || fantasyTime.includes('-') || scoreTime.includes('-');
    }
    return true;
}
async function fantasyMatchIdsForScore(liveMatchId, score) {
    const ids = new Set();
    const direct = await db().collection('fantasy').doc(liveMatchId).get();
    if (direct.exists)
        ids.add(liveMatchId);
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
            if (sameFantasySlot(data, score))
                ids.add(doc.id);
        }
    }
    const entriesSnap = await db().collectionGroup('entries').get();
    for (const doc of entriesSnap.docs) {
        const matchRef = doc.ref.parent.parent;
        if (!matchRef || matchRef.parent.id !== 'fantasy')
            continue;
        if (matchRef.id === liveMatchId)
            ids.add(matchRef.id);
    }
    return [...ids];
}
async function reconcileFantasyMatch(matchId, score) {
    const rulesSnap = await db().collection('config').doc('fantasyScoring').get();
    const rules = (0, fantasy_scoring_1.rulesFromMap)(rulesSnap.data());
    const entriesSnap = await db()
        .collection('fantasy')
        .doc(matchId)
        .collection('entries')
        .get();
    const batch = db().batch();
    const matchRef = db().collection('fantasy').doc(matchId);
    batch.set(matchRef, {
        matchId,
        liveMatchId: score.matchId || matchId,
        team1: score.team1 || '',
        team2: score.team2 || '',
        reconciled: true,
        rules,
        reconciledAt: admin.firestore.FieldValue.serverTimestamp(),
    }, { merge: true });
    for (const entryDoc of entriesSnap.docs) {
        const entry = entryDoc.data();
        const result = (0, fantasy_scoring_1.scoreFantasyEntry)(score, entry, rules);
        batch.set(matchRef.collection('scores').doc(entryDoc.id), {
            userId: entryDoc.id,
            userName: entry.userName || 'Player',
            matchId,
            total: result.total,
            byPlayer: result.byPlayer,
            reconciledAt: admin.firestore.FieldValue.serverTimestamp(),
        });
    }
    await batch.commit();
    return entriesSnap.size;
}
async function reconcileFantasyForLiveScore(liveMatchId, score) {
    if (`${score.status || ''}` !== 'completed')
        return 0;
    const matchIds = await fantasyMatchIdsForScore(liveMatchId, score);
    let total = 0;
    for (const matchId of matchIds) {
        total += await reconcileFantasyMatch(matchId, { ...score, matchId: liveMatchId });
    }
    return total;
}
async function reconcileAllCompletedFantasy() {
    const scoresSnap = await db().collection('liveScores').get();
    let total = 0;
    for (const doc of scoresSnap.docs) {
        const score = doc.data();
        if (`${score.status || ''}` !== 'completed')
            continue;
        total += await reconcileFantasyForLiveScore(doc.id, score);
    }
    return total;
}
