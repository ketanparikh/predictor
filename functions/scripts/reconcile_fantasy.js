/**
 * Recalculate Fantasy scores for every completed live scorecard.
 *
 * Usage:
 *   cd functions
 *   npm run reconcile:fantasy
 *
 * Requires Google Application Default Credentials for the predictor-jcpl project.
 */
const admin = require('firebase-admin');

async function main() {
  if (!admin.apps.length) {
    admin.initializeApp();
  }
  const { reconcileAllCompletedFantasy } = require('../lib/fantasy_reconcile');
  const count = await reconcileAllCompletedFantasy();
  console.log(`Reconciled ${count} fantasy teams from completed matches.`);
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
