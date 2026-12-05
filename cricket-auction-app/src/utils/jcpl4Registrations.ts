import bundled from '../data/jcpl4Registrations.json';
import type { GradeBasePrices, Player, PlayerGrade, Team } from '../types/auction';
import { normalizeGrade } from './gradeUtils';
import type { ParsedPlayerRow } from './excelParser';
import { calculateRecommendedGrade, isDisplayablePhotoUrl, pickPhotoFromRow } from './excelParser';
import { enrichRowsWithJcplStats } from './jcplStats';

export interface Jcpl4Registration {
  name: string;
  category: string;
  skill: string;
  tower: string;
  flat: string;
  contact: string;
  achievements: string;
  photo: string;
  cricheroesUrl: string;
  sponsorInterest: string;
  timestamp: string;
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
  jcplSeasons?: string[];
}

function mapCategory(category: string): { gender: string; age: number; ageCategory: string } {
  const text = category.toLowerCase();
  if (text.includes('girl')) return { gender: 'Female', age: 12, ageCategory: '15 and Below' };
  if (text.includes('boy')) return { gender: 'Male', age: 13, ageCategory: '15 and Below' };
  if (text.includes('women')) return { gender: 'Female', age: 22, ageCategory: 'Above 15' };
  return { gender: 'Male', age: 28, ageCategory: 'Above 15' };
}

export function isMensRegistrationCategory(category: string): boolean {
  const text = String(category || '').toLowerCase();
  if (text.includes('women') || text.includes('girl') || text.includes('boy')) return false;
  return text.includes('men');
}

export function isMensRegistrationRow(row: Pick<ParsedPlayerRow, 'registrationCategory' | 'gender' | 'ageCategory' | 'age'> & { notes?: string }): boolean {
  if (isMensRegistrationCategory(row.registrationCategory || '')) return true;
  if (isMensRegistrationCategory(row.notes || '')) return true;
  const gender = row.gender || 'Male';
  const ageCategory = row.ageCategory || (row.age <= 15 ? '15 and Below' : 'Above 15');
  return gender === 'Male' && ageCategory === 'Above 15' && !/\b(women|girl|boys?)\b/i.test(`${row.registrationCategory || ''} ${row.notes || ''}`);
}

function mapRole(skill: string): ParsedPlayerRow['role'] {
  const text = skill.toLowerCase();
  if (text.includes('keep') || text.includes('wk')) return 'Wicketkeeper';
  if (text.includes('bowl')) return 'Bowler';
  return 'Batsman';
}

function extractUrl(text: string): string {
  const match = String(text || '').match(/https?:\/\/[^\s"'<>]+/i);
  return match ? match[0].replace(/[.,);]+$/, '') : '';
}

export function isJcpl4RegistrationSheet(rows: Record<string, unknown>[]): boolean {
  if (!rows.length) return false;
  const keys = Object.keys(rows[0]).join(' ').toLowerCase();
  return keys.includes('primary cricket skill') && keys.includes('tower') && keys.includes('category');
}

function findKey(row: Record<string, unknown>, test: (key: string) => boolean): unknown {
  const key = Object.keys(row).find((k) => test(k.toLowerCase()));
  return key ? row[key] : '';
}

export function parseJcpl4RegistrationRows(
  rawRows: Record<string, unknown>[],
  prices: GradeBasePrices,
): ParsedPlayerRow[] {
  const latestByKey = new Map<string, Record<string, unknown>>();
  for (const row of rawRows) {
    const name = String(findKey(row, (k) => k === 'name') || '').trim();
    if (!name) continue;
    const tower = String(findKey(row, (k) => k === 'tower') || '').trim();
    const flat = String(findKey(row, (k) => k.includes('flat')) || '').trim();
    latestByKey.set(`${name.toLowerCase()}|${tower}|${flat}`, row);
  }

  const rows: ParsedPlayerRow[] = [...latestByKey.values()].map((row, index) => {
    const name = String(findKey(row, (k) => k === 'name') || '').trim();
    const category = String(findKey(row, (k) => k === 'category') || '');
    const skill = String(findKey(row, (k) => k.includes('primary') && k.includes('skill')) || '');
    const tower = String(findKey(row, (k) => k === 'tower') || '').trim();
    const flat = String(findKey(row, (k) => k.includes('flat')) || '').trim();
    const achievements = String(findKey(row, (k) => k.includes('achievement') || k.includes('crickhero')) || '').trim();
    const photoRaw = pickPhotoFromRow(row);
    const sponsor = String(findKey(row, (k) => k.includes('sponsor')) || '').trim();
    const { gender, age, ageCategory } = mapCategory(category);
    const role = mapRole(skill);
    const cricheroesUrl = extractUrl(achievements);
    const photo = isDisplayablePhotoUrl(photoRaw) ? photoRaw : undefined;
    const isSponsored = !!sponsor && !/^(no|none|false)$/i.test(sponsor) && !sponsor.toLowerCase().includes('maybe');
    const notes = [
      category,
      tower || flat ? `Flat ${tower}${flat}` : '',
      achievements,
    ].filter(Boolean).join(' · ');

    return {
      name,
      age,
      ageCategory,
      gender,
      experience: 1,
      role,
      battingStyle: 'Right-hand bat',
      bowlingStyle: role === 'Bowler' ? 'Right-arm medium' : 'None',
      grade: 'C',
      gradeReason: 'JCPL 4 registration',
      basePrice: prices.gradeC || 1000,
      description: achievements,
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
      previousPerformance: achievements,
      notes,
      registrationCategory: category,
      isSponsored,
      sponsorTag: isSponsored ? sponsor : undefined,
      photo,
      cricheroesProfileUrl: cricheroesUrl || undefined,
      errors: [],
      warnings: [],
      rawIndex: index,
    };
  });

  return enrichRowsWithJcplStats(rows, prices).rows;
}

function registrationKey(name: string, place = ''): string {
  return `${String(name || '').toLowerCase().trim()}|${String(place || '').toLowerCase().replace(/\s+/g, '')}`;
}

function gradeBasePrice(grade: PlayerGrade, prices: GradeBasePrices): number {
  if (grade === 'A+') return prices.gradeAPlus || 7000;
  if (grade === 'A') return prices.gradeA || 5000;
  if (grade === 'B') return prices.gradeB || 3000;
  return prices.gradeC || 1000;
}

function applyBundledCareerStats(
  rows: ParsedPlayerRow[],
  records: Jcpl4Registration[],
  prices: GradeBasePrices,
): ParsedPlayerRow[] {
  const byKey = new Map<string, Jcpl4Registration>();
  const byName = new Map<string, Jcpl4Registration>();
  for (const record of records) {
    byKey.set(registrationKey(record.name, `${record.tower || ''}${record.flat || ''}`), record);
    byName.set(String(record.name || '').toLowerCase().trim(), record);
  }
  return rows.map((row) => {
    const flatNote = String(row.notes || '').match(/flat\s+([a-z0-9 ]+)/i)?.[1] || '';
    const record =
      byKey.get(registrationKey(row.name, flatNote)) ||
      byName.get(String(row.name || '').toLowerCase().trim());
    const matches = Number(record?.matches || 0);
    const runs = Number(record?.runs || 0);
    const wickets = Number(record?.wickets || 0);
    if (!record || matches + runs + wickets <= 0) return row;
    const next: ParsedPlayerRow = {
      ...row,
      matches,
      runs,
      wickets,
      average: Number(record.average || 0),
      strikeRate: Number(record.strikeRate || 0),
      highestScore: Number(String(record.highestScore ?? '').replace(/[^0-9.]/g, '')) || 0,
      fifties: Number(record.fifties || 0),
      hundreds: Number(record.hundreds || 0),
      bowlingAverage: Number(record.bowlingAverage || 0),
      economyRate: Number(record.economyRate || 0),
      bestBowling: String(record.bestBowling || row.bestBowling || ''),
      catches: Number(record.catches || 0),
      stumpings: Number(record.stumpings || 0),
      jcplPlayerId: record.playerId || row.jcplPlayerId,
      jcplSeasons: record.jcplSeasons || row.jcplSeasons,
      cricheroesProfileUrl:
        row.cricheroesProfileUrl ||
        record.cricheroesUrl ||
        (record.playerId
          ? `https://cricheroes.com/player-profile/${record.playerId}/player/stats`
          : undefined),
    };
    const rec = calculateRecommendedGrade(next, next.role, next.isCaptain, next.isViceCaptain);
    return {
      ...next,
      grade: rec.grade,
      gradeReason: rec.reason,
      basePrice: gradeBasePrice(rec.grade, prices),
    };
  });
}

export function loadBundledJcpl4Registrations(prices: GradeBasePrices): ParsedPlayerRow[] {
  const records = (bundled as { players: Jcpl4Registration[] }).players || [];
  const asRows = records.map((player) => ({
    Name: player.name,
    Category: player.category,
    'Primary Cricket Skill': player.skill,
    Tower: player.tower,
    'Flat Number': player.flat,
    'JCPL/Cricket Achievements': player.achievements,
    "Player's latest photo": player.photo,
    'Interested in Sponsorship': player.sponsorInterest,
    Timestamp: player.timestamp,
  }));
  return applyBundledCareerStats(parseJcpl4RegistrationRows(asRows, prices), records, prices);
}

export function parsedRowToPlayer(row: ParsedPlayerRow, index: number, idPrefix = 'jcpl4'): Player {
  return {
    id: `${idPrefix}-${index}`,
    name: row.name,
    age: row.age,
    ageCategory: row.ageCategory || (row.age <= 15 ? '15 and Below' : 'Above 15'),
    gender: row.gender || 'Male',
    category: row.registrationCategory || row.notes?.split(' · ')[0] || undefined,
    experience: row.experience,
    role: row.role,
    battingStyle: row.battingStyle,
    bowlingStyle: row.bowlingStyle,
    grade: row.grade,
    basePrice: 1000,
    description: row.description || row.previousPerformance || row.notes,
    status: 'upcoming',
    auctionOrder: row.auctionOrder !== undefined ? row.auctionOrder : index + 1,
    isCaptain: row.isCaptain,
    isViceCaptain: Boolean(row.isViceCaptain && row.grade === 'A'),
    sponsorTag: row.sponsorTag,
    isSponsored: row.isSponsored || !!(row.sponsorTag && row.sponsorTag.trim()),
    photo: row.photo,
    previousPerformance: row.previousPerformance || row.description,
    notes: row.notes || row.description,
    cricheroesProfileUrl: row.cricheroesProfileUrl,
    jcplPlayerId: row.jcplPlayerId,
    jcplSeasons: row.jcplSeasons,
    stats: {
      matches: row.matches,
      runs: row.runs,
      average: row.average,
      strikeRate: row.strikeRate,
      highestScore: row.highestScore,
      fifties: row.fifties,
      hundreds: row.hundreds,
      wickets: row.wickets,
      bowlingAverage: row.bowlingAverage,
      economyRate: row.economyRate,
      bestBowling: row.bestBowling,
      catches: row.catches,
      stumpings: row.stumpings,
    },
  };
}

export function isMensAuctionPlayer(player: Pick<Player, 'category' | 'gender' | 'ageCategory' | 'age' | 'notes'>): boolean {
  return isMensRegistrationRow({
    registrationCategory: player.category,
    gender: player.gender,
    ageCategory: player.ageCategory,
    age: player.age,
    notes: player.notes,
  });
}

export function isDemoPlayer(player: Pick<Player, 'id' | 'name' | 'previousPerformance'>): boolean {
  if (/^ply-\d+$/.test(player.id)) return true;
  const name = String(player.name || '').toLowerCase().replace(/[^a-z0-9 ]+/g, ' ').replace(/\s+/g, ' ').trim();
  if (name === 'ishant qureshi') return true;
  return String(player.previousPerformance || '').includes('2025 zonal tournament');
}

export function shouldReplaceWithMensRoster(players: Player[]): boolean {
  if (!players.length) return true;
  if (players.some(isDemoPlayer)) return true;
  const hasLiveJcplLot = players.some((p) =>
    !isDemoPlayer(p) && (p.status === 'sold' || p.status === 'in_auction'),
  );
  if (hasLiveJcplLot) return false;
  if (players.some((p) => !isMensAuctionPlayer(p))) return true;
  return false;
}

export const OFFICIAL_JCPL4_REPORT_PLAYERS: { name: string; grade: PlayerGrade }[] = [
  // GRADE A+ – 12 PLAYERS
  { name: 'Akshay', grade: 'A+' },
  { name: 'Amit Gupta', grade: 'A+' },
  { name: 'Amol Pawar', grade: 'A+' },
  { name: 'Avinash Gupta', grade: 'A+' },
  { name: 'Chetan Sharma', grade: 'A+' },
  { name: 'Dhruv Jhalani', grade: 'A+' },
  { name: 'Gaurav Kad', grade: 'A+' },
  { name: 'Gurmeet Singh Kalsi', grade: 'A+' },
  { name: 'Paras Bheda', grade: 'A+' },
  { name: 'Prasad Wagh', grade: 'A+' },
  { name: 'Rehet Kalsi', grade: 'A+' },
  { name: 'Tanmay Shahane', grade: 'A+' },

  // GRADE A – 34 PLAYERS
  { name: 'Aayush Asawa', grade: 'A' },
  { name: 'Abhishek Mathur', grade: 'A' },
  { name: 'Aditya Joshi', grade: 'A' },
  { name: 'Ajit Bhalwankar', grade: 'A' },
  { name: 'Anthony Michael', grade: 'A' },
  { name: 'Anu Poduval', grade: 'A' },
  { name: 'Ashish Singh', grade: 'A' },
  { name: 'Bhushan Patkar', grade: 'A' },
  { name: 'Dipal Panchal', grade: 'A' },
  { name: 'Divit Khanna', grade: 'A' },
  { name: 'Gajanan Jadhao', grade: 'A' },
  { name: 'Ganesh Raghuram', grade: 'A' },
  { name: 'Hrishikesh Baradkar', grade: 'A' },
  { name: 'Ketan Parikh', grade: 'A' },
  { name: 'Kiran Jagtap', grade: 'A' },
  { name: 'Mahesh A Kulkarni', grade: 'A' },
  { name: 'Mandar Dehadrai', grade: 'A' },
  { name: 'Neeraj Varma', grade: 'A' },
  { name: 'Nikhil Owalekar', grade: 'A' },
  { name: 'Pankaj', grade: 'A' },
  { name: 'Prithviraj MohitePatil', grade: 'A' },
  { name: 'Rahul Agrawal', grade: 'A' },
  { name: 'Rajeev Chempath', grade: 'A' },
  { name: 'Sachin Chavan', grade: 'A' },
  { name: 'Sachin Jain', grade: 'A' },
  { name: 'Saket Newaskar', grade: 'A' },
  { name: 'SULTAAN', grade: 'A' },
  { name: 'Sunny Jaisinghani', grade: 'A' },
  { name: 'Suraj Desai', grade: 'A' },
  { name: 'Swapnil Pusalkar', grade: 'A' },
  { name: 'Ved Prakash Nirbhya', grade: 'A' },
  { name: 'Vedant Rathi', grade: 'A' },
  { name: 'Vicky Sharma', grade: 'A' },
  { name: 'Vivek Vichare', grade: 'A' },

  // GRADE B – 34 PLAYERS
  { name: 'AKSHAY KUMAR SHARMA', grade: 'B' },
  { name: 'Akshay Wardhane', grade: 'B' },
  { name: 'Amul Shah', grade: 'B' },
  { name: 'Ankit Goyal', grade: 'B' },
  { name: 'Anshuman', grade: 'B' },
  { name: 'Ashish Ahuja', grade: 'B' },
  { name: 'Ashish Jain', grade: 'B' },
  { name: 'Ayush Jain', grade: 'B' },
  { name: 'Dinesh Mandava', grade: 'B' },
  { name: 'Harpreet Singh', grade: 'B' },
  { name: 'Kabir Vaidya', grade: 'B' },
  { name: 'Kunal Kukreja', grade: 'B' },
  { name: 'Lakshya Jhalani', grade: 'B' },
  { name: 'Mukund Dongre', grade: 'B' },
  { name: 'Naveen Goyal', grade: 'B' },
  { name: 'Nishant Patil', grade: 'B' },
  { name: 'Nitin Verma', grade: 'B' },
  { name: 'Pravin Muley', grade: 'B' },
  { name: 'Pushkar Ballal', grade: 'B' },
  { name: 'Rahull Raj Singh', grade: 'B' },
  { name: 'Rajat Dua', grade: 'B' },
  { name: 'Ridhaan Vijay', grade: 'B' },
  { name: 'Robin Vijay', grade: 'B' },
  { name: 'Rohit Barve', grade: 'B' },
  { name: 'Rohit Yadav', grade: 'B' },
  { name: 'Sachin Rajgire', grade: 'B' },
  { name: 'Sagar Patole', grade: 'B' },
  { name: 'Sanil Nadkarni', grade: 'B' },
  { name: 'Siddharth Pednekar', grade: 'B' },
  { name: 'Siddhesh Deshmukh', grade: 'B' },
  { name: 'Sourabh Gupta', grade: 'B' },
  { name: 'Varun Kulkarni', grade: 'B' },
  { name: 'Vikas Goyal', grade: 'B' },
  { name: 'Vikas Jadhav', grade: 'B' },

  // GRADE C – 25 PLAYERS
  { name: 'Ankur Priyadarshan', grade: 'C' },
  { name: 'Anshul Goel', grade: 'C' },
  { name: 'Arpit Purohit', grade: 'C' },
  { name: 'Ashish Das', grade: 'C' },
  { name: 'Bhavya Agrawal', grade: 'C' },
  { name: 'Chandraprakash (CP) Jain', grade: 'C' },
  { name: 'Dev', grade: 'C' },
  { name: 'Gourav Singhal', grade: 'C' },
  { name: 'Harish Rane', grade: 'C' },
  { name: 'Harshal Patolia', grade: 'C' },
  { name: 'Kalpesh Potghante', grade: 'C' },
  { name: 'Manish Singh', grade: 'C' },
  { name: 'Manojkumar Gunjal', grade: 'C' },
  { name: 'Mayur Zope', grade: 'C' },
  { name: 'Rahul Khanna', grade: 'C' },
  { name: 'Ravindra Waghmare', grade: 'C' },
  { name: 'Sandeep Kad', grade: 'C' },
  { name: 'Sharan Wadhwa', grade: 'C' },
  { name: 'Shreeyansh Nalbilwar', grade: 'C' },
  { name: 'Shubham V Pawar', grade: 'C' },
  { name: 'Shyamsunder Mandava', grade: 'C' },
  { name: 'SUJAL NARAYAN MUDLIAR', grade: 'C' },
  { name: 'Ujjwal Bhattacharyya', grade: 'C' },
  { name: 'Vikas Gaikwad', grade: 'C' },
  { name: 'Vivek Pawar', grade: 'C' },
];

export const OFFICIAL_JCPL4_REPORT_MAP = new Map<string, PlayerGrade>(
  OFFICIAL_JCPL4_REPORT_PLAYERS.map((p) => [playerNameKey(p.name), p.grade])
);

export function getOfficialJcpl4Grade(name: string): PlayerGrade | undefined {
  return OFFICIAL_JCPL4_REPORT_MAP.get(playerNameKey(name));
}

export type RegistrationAuctionCategory = 'mens' | 'womens' | 'kids' | 'all';

export function isRegistrationForAuction(
  row: Pick<ParsedPlayerRow, 'registrationCategory' | 'gender' | 'ageCategory' | 'age' | 'notes'>,
  category: RegistrationAuctionCategory,
): boolean {
  if (category === 'all') return true;
  const text = `${row.registrationCategory || ''} ${row.notes || ''}`.toLowerCase();
  if (category === 'mens') return isMensRegistrationRow(row);
  if (category === 'womens') return text.includes('women');
  return text.includes('boy') || text.includes('girl');
}

/** Players who belong in this auction. The boys auction does not include girls. */
export function playerBelongsToAuctionCategory(
  player: { registrationCategory?: string; notes?: string; gender?: string; category?: string },
  category: 'MEN' | 'WOMEN' | 'KIDS',
): boolean {
  const text = `${player.registrationCategory || ''} ${player.notes || ''} ${player.gender || ''} ${player.category || ''}`.toLowerCase();
  const isGirl = /\bgirls?\b/.test(text);
  const isBoy = /\bboys?\b/.test(text);
  const isWoman = /\bwomen\b/.test(text) || (/\bfemale\b/.test(text) && !isGirl);
  const isMan = /\bmen\b/.test(text) || (/\bmale\b/.test(text) && !/\bfemale\b/.test(text));
  if (category === 'WOMEN') return isWoman;
  if (category === 'KIDS') return isBoy;
  return isMan && !isWoman && !isBoy && !isGirl;
}

export function bundledJcpl4AsPlayers(
  prices: GradeBasePrices,
  category: RegistrationAuctionCategory = 'mens',
): Player[] {
  const loadedRows = loadBundledJcpl4Registrations(prices)
    .filter((row) => isRegistrationForAuction(row, category));

  return loadedRows.map((row, index) => {
    const officialGrade = category === 'mens' ? getOfficialJcpl4Grade(row.name) : undefined;
    return parsedRowToPlayer({
      ...row,
      grade: officialGrade || row.grade,
      basePrice: 1000,
    }, index);
  });
}

/** Use the latest registration list. Keep sold players already in a live auction. */
export function syncPlayersWithRegistration(
  players: Player[],
  prices: GradeBasePrices,
  category: RegistrationAuctionCategory = 'mens',
  teams: Team[] = [],
): Player[] {
  const fresh = bundledJcpl4AsPlayers(prices, category);
  if (!fresh.length) return players;
  const freshNames = new Set(fresh.map((player) => playerNameKey(player.name)));
  const squadIds = new Set(teams.flatMap((team) => team.squad || []));
  const hasAllotment = teams.some((team) =>
    (team.squad || []).length > 0 ||
    Boolean(team.captain && !/tba/i.test(team.captain)) ||
    Boolean(team.viceCaptain && !/tba/i.test(team.viceCaptain)),
  );
  const hasLiveLot = players.some((player) =>
    player.status === 'sold' ||
    player.status === 'in_auction' ||
    player.isCaptain ||
    player.isViceCaptain ||
    squadIds.has(player.id),
  );
  if (!hasLiveLot && !hasAllotment) return fresh;
  const kept = players.filter((player) =>
    freshNames.has(playerNameKey(player.name)) ||
    player.status === 'sold' ||
    player.status === 'in_auction' ||
    player.isCaptain ||
    player.isViceCaptain ||
    squadIds.has(player.id),
  );
  return mergeBundledCareerStats(kept, prices, category);
}

/** Sale prices that were stored on the old women's player records before the roster was replaced. */
const RECOVERED_WOMENS_SOLD_PRICES: Record<string, number> = {
  'khushboo behede': 5000,
  'khushboo': 5000,
  'akshita': 11000,
  'pallavi vichare': 20000,
  'priya narayanan': 20000,
  'pradnya mahesh kulkarni': 12500,
};

function recoverSoldPrice(player: Player) {
  if (player.soldPrice != null && player.soldPrice > 0) return;
  const price = RECOVERED_WOMENS_SOLD_PRICES[playerNameKey(player.name)];
  if (price != null) player.soldPrice = price;
}

export function alignPursesFromPlayers(
  teams: Team[],
  players: Player[],
  transactions: Array<{ undone?: boolean; teamId: string; soldPrice?: number | null }> = [],
): Team[] {
  return teams.map((team) => {
    const squadIds = new Set(team.squad || []);
    const spentFromPlayers = players.reduce((sum, player) => {
      const onTeam = player.teamId === team.id || squadIds.has(player.id);
      if (!onTeam || player.status === 'upcoming' || player.status === 'unsold') return sum;
      return sum + (Number(player.soldPrice) || 0);
    }, 0);
    const txSpent = transactions
      .filter((tx) => !tx.undone && tx.teamId === team.id)
      .reduce((sum, tx) => sum + (Number(tx.soldPrice) || 0), 0);
    const spent = Math.max(spentFromPlayers, txSpent, team.totalSpent || 0);
    const start = team.startingBudget || 0;
    if (!start) return { ...team, totalSpent: spent };
    return {
      ...team,
      totalSpent: spent,
      remainingBudget: Math.max(0, start - spent),
    };
  });
}

function findAllottedPlayer(players: Player[], label: string): Player | undefined {
  const key = playerNameKey(label);
  if (!key) return undefined;
  const exact = players.filter((player) => playerNameKey(player.name) === key);
  if (exact.length === 1) return exact[0];
  const first = key.split(' ')[0];
  if (!first || first.length < 3) return undefined;
  const byFirst = players.filter((player) => {
    const nameKey = playerNameKey(player.name);
    return nameKey === first || nameKey.startsWith(`${first} `);
  });
  return byFirst.length === 1 ? byFirst[0] : undefined;
}

function blankAllottedPlayer(id: string, name: string, teamId: string, role: 'captain' | 'vice', gender: string): Player {
  return {
    id,
    name,
    age: 24,
    ageCategory: 'Above 15',
    gender,
    experience: 0,
    role: 'Batsman',
    battingStyle: 'Right-hand bat',
    bowlingStyle: 'Right-arm medium',
    grade: 'B',
    basePrice: 1000,
    status: 'sold',
    teamId,
    isCaptain: role === 'captain',
    isViceCaptain: role === 'vice',
    captainOfTeamId: role === 'captain' ? teamId : undefined,
    viceCaptainOfTeamId: role === 'vice' ? teamId : undefined,
    isPreAssignedCaptain: role === 'captain',
    isPreAssignedViceCaptain: role === 'vice',
    isSponsored: false,
    auctionOrder: 0,
    stats: {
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
  };
}

/**
 * Team squads can still name captains after the player list was replaced.
 * Point those squads at the current players so the spectator view can show them.
 */
export function reattachAllottedSquads(
  teams: Team[],
  players: Player[],
  category: RegistrationAuctionCategory = 'mens',
): { teams: Team[]; players: Player[] } {
  const nextPlayers = players.map((player) => ({ ...player }));
  const byId = new Map(nextPlayers.map((player) => [player.id, player]));
  const gender = category === 'womens' ? 'Female' : 'Male';

  const mark = (player: Player, teamId: string, role: 'captain' | 'vice' | 'squad') => {
    player.teamId = teamId;
    if (player.status !== 'in_auction') player.status = 'sold';
    recoverSoldPrice(player);
    if (role === 'captain') {
      player.isCaptain = true;
      player.captainOfTeamId = teamId;
      player.isPreAssignedCaptain = true;
    } else if (role === 'vice') {
      player.isViceCaptain = true;
      player.viceCaptainOfTeamId = teamId;
      player.isPreAssignedViceCaptain = true;
    }
  };

  const nextTeams = teams.map((team) => {
    const squad = [...(team.squad || [])];
    const squadResolves = squad.length > 0 && squad.every((id) => byId.has(id));
    if (squadResolves) {
      for (const id of squad) {
        const player = byId.get(id);
        if (!player) continue;
        const role = team.captain && playerNameKey(player.name) === playerNameKey(team.captain)
          ? 'captain'
          : team.viceCaptain && playerNameKey(player.name) === playerNameKey(team.viceCaptain)
            ? 'vice'
            : 'squad';
        mark(player, team.id, role);
      }
      return team;
    }

    const assignments: Array<{ id?: string; name: string; role: 'captain' | 'vice' }> = [];
    if (team.captain && !/tba/i.test(team.captain)) {
      assignments.push({ id: squad[0], name: team.captain, role: 'captain' });
    }
    if (team.viceCaptain && !/tba/i.test(team.viceCaptain)) {
      assignments.push({ id: squad[1], name: team.viceCaptain, role: 'vice' });
    }
    if (!assignments.length) return team;

    const resolvedIds: string[] = [];
    let captainPlayer: Player | undefined;
    let vicePlayer: Player | undefined;
    for (const assignment of assignments) {
      let player = assignment.id ? byId.get(assignment.id) : undefined;
      if (!player) player = findAllottedPlayer(nextPlayers, assignment.name);
      if (!player) {
        const id = assignment.id && !byId.has(assignment.id)
          ? assignment.id
          : `allotted-${team.id}-${assignment.role}`;
        player = blankAllottedPlayer(id, assignment.name, team.id, assignment.role, gender);
        nextPlayers.push(player);
        byId.set(player.id, player);
      }
      mark(player, team.id, assignment.role);
      if (assignment.role === 'captain') captainPlayer = player;
      else vicePlayer = player;
      if (!resolvedIds.includes(player.id)) resolvedIds.push(player.id);
    }
    for (const id of squad) {
      const player = byId.get(id);
      if (!player || resolvedIds.includes(player.id)) continue;
      mark(player, team.id, 'squad');
      resolvedIds.push(player.id);
    }
    return {
      ...team,
      captain: captainPlayer?.name || team.captain,
      captainPlayerId: captainPlayer?.id || team.captainPlayerId,
      viceCaptain: vicePlayer?.name || team.viceCaptain,
      viceCaptainPlayerId: vicePlayer?.id || team.viceCaptainPlayerId,
      squad: resolvedIds,
    };
  });

  return { teams: nextTeams, players: nextPlayers };
}

function playerNameKey(name: string): string {
  const key = String(name || '')
    .toLowerCase()
    .replace(/\((c|wk|vc)\)/g, ' ')
    .replace(/[^a-z0-9 ]+/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
  // The registration sheet spells her surname incorrectly as Byatti.
  if (key === 'yoshita' || key === 'yoshita byatti') return 'yoshita bhatti';
  return key;
}

function careerStatTotal(player: Pick<Player, 'stats'>): number {
  const stats = player.stats;
  if (!stats) return 0;
  return Number(stats.matches || 0) + Number(stats.runs || 0) + Number(stats.wickets || 0);
}

/** Recalculate A+/A/B/C from current JCPL stats only if player has no grade or forced. Captains stay A+. */
export function regradeAuctionPlayers(players: Player[], prices: GradeBasePrices, force: boolean = false): Player[] {
  return players.map((player) => {
    // Standardize all players' base price to 1,000 points
    const standardBasePrice = 1000;
    const officialGrade = getOfficialJcpl4Grade(player.name);
    // If not forced and player already has an assigned grade, preserve their grade!
    if (!force && player.grade) {
      return {
        ...player,
        grade: normalizeGrade(player.grade),
        basePrice: standardBasePrice,
      };
    }
    const rec = calculateRecommendedGrade(
      player.stats,
      player.role,
      player.isCaptain || player.isPreAssignedCaptain,
      player.isViceCaptain,
    );
    return {
      ...player,
      grade: officialGrade || rec.grade,
      basePrice: standardBasePrice,
    };
  });
}

/** Keep live auction status, but refresh JCPL Season 1–3 numbers from the bundled stats file. */
export function mergeBundledCareerStats(
  players: Player[],
  prices: GradeBasePrices,
  category: RegistrationAuctionCategory = 'mens',
): Player[] {
  const freshPlayers = bundledJcpl4AsPlayers(prices, category);
  if (!freshPlayers.length) return players;
  const freshByName = new Map(
    freshPlayers.map((player) => [playerNameKey(player.name), player]),
  );
  const seen = new Set<string>();
  const merged: Player[] = [];

  for (const player of players) {
    const key = playerNameKey(player.name);
    if (seen.has(key)) continue;
    const fresh = freshByName.get(key);
    seen.add(key);
    if (!fresh) {
      merged.push(player);
      continue;
    }
    const nextPhoto = isDisplayablePhotoUrl(player.photo)
      ? player.photo
      : isDisplayablePhotoUrl(fresh.photo)
        ? fresh.photo
        : undefined;
    const hasPlayerStats = careerStatTotal(player) > 0;
    const hasFreshStats = careerStatTotal(fresh) > 0;
    merged.push({
      ...player,
      name: fresh.name,
      photo: nextPhoto,
      role: player.role || fresh.role,
      category: player.category || fresh.category,
      notes: player.notes || fresh.notes,
      stats: hasPlayerStats ? player.stats : (hasFreshStats ? fresh.stats : player.stats),
      jcplPlayerId: player.jcplPlayerId || fresh.jcplPlayerId,
      cricheroesProfileUrl: player.cricheroesProfileUrl || fresh.cricheroesProfileUrl,
      jcplSeasons: player.jcplSeasons?.length ? player.jcplSeasons : fresh.jcplSeasons,
    });
  }

  const maxOrder = merged.reduce((max, player) => Math.max(max, player.auctionOrder || player.lotNumber || 0), 0);
  let extra = 0;
  for (const fresh of freshPlayers) {
    const key = playerNameKey(fresh.name);
    if (seen.has(key)) continue;
    extra += 1;
    merged.push({
      ...fresh,
      auctionOrder: maxOrder + extra,
      lotNumber: maxOrder + extra,
    });
  }
  return merged;
}
