/**
 * Pushes cricket-auction-app/.auction-cache/auction-server-state.json
 * to Firestore auctionLive/current so production viewers see team names / C+VC.
 *
 * Usage: node tool/push_auction_state_to_firestore.js
 */
const fs = require('fs');
const path = require('path');
const admin = require(path.join(__dirname, '..', 'functions', 'node_modules', 'firebase-admin'));

const statePath = path.join(
  __dirname,
  '..',
  'cricket-auction-app',
  '.auction-cache',
  'auction-server-state.json',
);

async function main() {
  const state = JSON.parse(fs.readFileSync(statePath, 'utf8'));
  if (!admin.apps.length) {
    admin.initializeApp({ projectId: 'predictor-jcpl' });
  }
  const db = admin.firestore();
  await db.collection('auctionLive').doc('current').set({
    json: JSON.stringify(state),
    updatedAt: Date.now(),
    playerCount: state.players?.length || 0,
    teamCount: state.teams?.length || 0,
    source: 'push_auction_state_to_firestore.js',
  });
  console.log(
    `Pushed auctionLive/current: ${state.teams?.length || 0} teams, ${state.players?.length || 0} players`,
  );
  console.log(
    'Sample:',
    (state.teams || [])
      .slice(0, 3)
      .map((t) => `${t.name} C=${t.captain} VC=${t.viceCaptain}`)
      .join(' | '),
  );
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
