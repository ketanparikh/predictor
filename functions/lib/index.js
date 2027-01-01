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
exports.cricheroesProxy = exports.resetJan18Matches = exports.reconcileFantasyMatchScores = exports.reconcileMatchOutcome = void 0;
const firestore_1 = require("firebase-functions/v2/firestore");
const https_1 = require("firebase-functions/v2/https");
const admin = __importStar(require("firebase-admin"));
const fantasy_reconcile_1 = require("./fantasy_reconcile");
const CRICHEROES_API = 'https://api.cricheroes.in/api/v1';
const CRICHEROES_PATH = /^\/(scorecard\/(get-mini-scorecard|v2\/get-scorecard|v2\/get-commentary)|scoreCard\/get-scorecard)\/\d+$|^\/search\/v2\/global-search-all\/4\/[^/]+$|^\/match\/get-matches\/1\/-1\/-1(?:\?pageno=\d+)?$/;
admin.initializeApp();
const db = admin.firestore();
exports.reconcileMatchOutcome = (0, firestore_1.onDocumentWritten)({ document: 'tournaments/{tournamentId}/matches/{matchId}/meta/outcome', region: 'us-central1' }, async (event) => {
    const tournamentId = event.params.tournamentId;
    const matchId = event.params.matchId;
    const afterSnap = event.data?.after;
    const after = afterSnap?.data();
    if (!after) {
        console.log('Outcome deleted; skipping');
        return;
    }
    const correctAnswers = after.correctAnswers || {};
    const points = after.points || {};
    const predictionsRef = db
        .collection('tournaments')
        .doc(tournamentId)
        .collection('matches')
        .doc(matchId)
        .collection('predictions');
    const scoresRef = db
        .collection('tournaments')
        .doc(tournamentId)
        .collection('matches')
        .doc(matchId)
        .collection('scores');
    const leaderboardColl = db.collection('leaderboard');
    const predictionsSnap = await predictionsRef.get();
    console.log(`Reconciling ${predictionsSnap.size} predictions for ${tournamentId}/${matchId}`);
    for (const predDoc of predictionsSnap.docs) {
        const userId = predDoc.id;
        const pred = predDoc.data();
        const answers = pred.answers || {};
        let newMatchScore = 0;
        for (const [qId, correct] of Object.entries(correctAnswers)) {
            const userAnswer = answers[qId];
            if (userAnswer === undefined) {
                continue;
            }
            if (userAnswer === correct) {
                // Correct prediction: +10 points
                newMatchScore += 10;
            }
            else {
                // Incorrect prediction: 0 (no negative scoring on backend)
            }
        }
        const userScoreDocRef = scoresRef.doc(userId);
        const userScoreSnap = await userScoreDocRef.get();
        const prevMatchScore = userScoreSnap.exists
            ? userScoreSnap.data()?.matchScore || 0
            : 0;
        // Write per-match score for auditing
        await userScoreDocRef.set({
            userId,
            matchId,
            tournamentId,
            matchScore: newMatchScore,
            computedAt: admin.firestore.FieldValue.serverTimestamp(),
        }, { merge: true });
        const overallRef = db.collection('predictorScores').doc(userId);
        await db.runTransaction(async (trx) => {
            const snap = await trx.get(overallRef);
            const matches = {
                ...(snap.data()?.matches || {}),
            };
            matches[matchId] = newMatchScore;
            const total = Object.values(matches).reduce((sum, value) => sum + (Number(value) || 0), 0);
            trx.set(overallRef, {
                userId,
                userName: pred.userName || userId,
                score: total,
                matches,
                timestamp: admin.firestore.FieldValue.serverTimestamp(),
            }, { merge: true });
        });
        // Transactionally update tournament leaderboard total
        const leaderboardId = `${tournamentId}_${userId}`;
        const leaderboardRef = leaderboardColl.doc(leaderboardId);
        await db.runTransaction(async (trx) => {
            const snap = await trx.get(leaderboardRef);
            const currTotal = snap.exists ? snap.data()?.score || 0 : 0;
            const nextTotal = currTotal - prevMatchScore + newMatchScore;
            trx.set(leaderboardRef, {
                tournamentId,
                userId,
                userName: pred.userName || userId,
                score: nextTotal,
                timestamp: admin.firestore.FieldValue.serverTimestamp(),
            }, { merge: true });
        });
    }
});
exports.reconcileFantasyMatchScores = (0, firestore_1.onDocumentWritten)({ document: 'liveScores/{matchId}', region: 'us-central1' }, async (event) => {
    const after = event.data?.after?.data();
    if (!after) {
        console.log('Live score deleted; skipping fantasy reconcile');
        return;
    }
    if (after.status !== 'completed')
        return;
    const matchId = event.params.matchId;
    const count = await (0, fantasy_reconcile_1.reconcileFantasyForLiveScore)(matchId, after);
    console.log(`Reconciled ${count} fantasy teams for ${matchId}`);
});
/**
 * JCPL 3 match IDs are retired. This endpoint no longer resets those matches.
 */
exports.resetJan18Matches = (0, https_1.onRequest)({ region: 'us-central1' }, async (_req, res) => {
    res.status(410).json({
        success: false,
        error: 'JCPL 3 match IDs are retired and are not used by this app.',
    });
});
/**
 * Same-origin / Cloud Functions proxy for CricHeroes live scoreboard APIs.
 * CricHeroes returns 403 when the browser Origin is our hosting domain.
 */
exports.cricheroesProxy = (0, https_1.onRequest)({ region: 'us-central1', cors: true, invoker: 'public' }, async (req, res) => {
    if (req.method === 'OPTIONS') {
        res.status(204).send('');
        return;
    }
    if (req.method !== 'GET') {
        res.status(405).json({ status: false, error: 'GET only' });
        return;
    }
    const rawPath = String(req.query.path || '');
    const path = rawPath.startsWith('/') ? rawPath : `/${rawPath}`;
    if (!CRICHEROES_PATH.test(path)) {
        res.status(400).json({ status: false, error: 'Path is not allowed' });
        return;
    }
    try {
        const udid = Array.from({ length: 32 }, () => Math.floor(Math.random() * 16).toString(16)).join('');
        const upstream = await fetch(`${CRICHEROES_API}${path}`, {
            headers: {
                'api-key': 'cr!CkH3r0s',
                udid,
                'device-type': 'Chrome: 126.0.0.0',
                Accept: 'application/json',
                'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36',
            },
        });
        const body = await upstream.text();
        res
            .status(upstream.status)
            .set('Cache-Control', 'no-store')
            .type('application/json')
            .send(body);
    }
    catch (error) {
        console.error('CricHeroes proxy failed', error);
        res.status(502).json({
            status: false,
            error: error?.message || 'Upstream request failed',
        });
    }
});
