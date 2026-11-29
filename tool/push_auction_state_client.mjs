import { readFileSync } from 'fs';
import { dirname, join } from 'path';
import { fileURLToPath } from 'url';
import { initializeApp } from '../cricket-auction-app/node_modules/firebase/app/dist/esm/index.js';
import { getAuth, signInAnonymously } from '../cricket-auction-app/node_modules/firebase/auth/dist/esm/index.js';
import { getFirestore, doc, setDoc } from '../cricket-auction-app/node_modules/firebase/firestore/dist/esm/index.js';

const __dirname = dirname(fileURLToPath(import.meta.url));
const state = JSON.parse(
  readFileSync(
    join(__dirname, '..', 'cricket-auction-app', '.auction-cache', 'auction-server-state.json'),
    'utf8',
  ),
);

const firebaseConfig = {
  apiKey: 'AIzaSyBdAGuFc3XcuBaJAu5YuI51B1q3q_cR4R4',
  authDomain: 'predictor-jcpl.firebaseapp.com',
  projectId: 'predictor-jcpl',
  storageBucket: 'predictor-jcpl.firebasestorage.app',
  messagingSenderId: '318152754285',
  appId: '1:318152754285:web:c2cecf045210c3c8422b64',
};

const app = initializeApp(firebaseConfig);
const auth = getAuth(app);
const db = getFirestore(app);

await signInAnonymously(auth);
await setDoc(doc(db, 'auctionLive', 'current'), {
  json: JSON.stringify(state),
  updatedAt: Date.now(),
  playerCount: state.players?.length || 0,
  teamCount: state.teams?.length || 0,
  source: 'push_auction_state_client.mjs',
});

console.log(
  `Pushed auctionLive/current: ${state.teams?.length || 0} teams, ${state.players?.length || 0} players`,
);
console.log(
  'Sample:',
  state.teams
    .slice(0, 3)
    .map((t) => `${t.name} C=${t.captain} VC=${t.viceCaptain}`)
    .join(' | '),
);
process.exit(0);
