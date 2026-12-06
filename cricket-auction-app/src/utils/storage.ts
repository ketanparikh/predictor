import { Team, Player, AuctionTransaction, AuctionRules, TournamentInfo, AuctionOrderingMode, GradeCategoryMaxBid, SaveLogEntry, SaveSnapshot, ActiveAuctionSession, PlayerStatus, AuctionCategory } from '../types/auction';
import { initialTeams, initialAuctionRules, initialTournamentInfo } from '../data/demoData';
import { normalizeGrade, deduplicatePlayers } from './gradeUtils';

const ADMIN_TOKEN_STORAGE_KEY = 'jcpl_admin_session_token';
let inMemoryAdminToken = '';
let pendingAdminSessionPromise: Promise<string> | null = null;

export const getAdminToken = (): string => {
  if (inMemoryAdminToken) return inMemoryAdminToken;
  try {
    if (typeof sessionStorage !== 'undefined') {
      const saved = sessionStorage.getItem(ADMIN_TOKEN_STORAGE_KEY) || '';
      if (saved) {
        inMemoryAdminToken = saved;
        return saved;
      }
    }
  } catch {}
  return '';
};

export const getAdminAuthHeaders = (): Record<string, string> => {
  const token = getAdminToken();
  return token ? { 'X-Admin-Token': token } : {};
};

export const ensureAdminSession = async (): Promise<string> => {
  if (typeof window === 'undefined') return '';
  const hash = window.location.hash.toLowerCase();
  if (hash === '#spectator' || hash === '#captain-view') return '';
  const existing = getAdminToken();
  if (existing) return existing;
  if (pendingAdminSessionPromise) return pendingAdminSessionPromise;

  pendingAdminSessionPromise = (async () => {
    try {
      const res = await fetch('/api/admin-auth/session');
      if (!res.ok) return '';
      const data = await res.json();
      if (data?.success && data?.token) {
        inMemoryAdminToken = String(data.token);
        try {
          sessionStorage.setItem(ADMIN_TOKEN_STORAGE_KEY, inMemoryAdminToken);
        } catch {}
        return inMemoryAdminToken;
      }
    } catch {}
    return '';
  })();

  try {
    return await pendingAdminSessionPromise;
  } finally {
    pendingAdminSessionPromise = null;
  }
};

export const getStorageKeys = (category: AuctionCategory = 'MEN') => {
  const prefix = category === 'MEN' ? 'cricket_auction' : `cricket_auction_${category.toLowerCase()}`;
  return {
    TEAMS: `${prefix}_teams_v3`,
    PLAYERS: `${prefix}_players_v3`,
    TRANSACTIONS: `${prefix}_transactions_v3`,
    RULES: `${prefix}_rules_v3`,
    TOURNAMENT: `${prefix}_tournament_v3`,
    CURRENT_PLAYER_ID: `${prefix}_current_ply_v3`,
    CURRENT_BID: `${prefix}_current_bid_v3`,
    CURRENT_BIDDER_ID: `${prefix}_current_bidder_v3`,
    BID_HISTORY: `${prefix}_bid_history_v3`,
    AUCTION_ORDER_MODE: `${prefix}_order_mode_v3`,
    CUSTOM_ORDER_IDS: `${prefix}_custom_order_ids_v3`,
    SAVE_LOGS: `${prefix}_save_logs_v3`,
    SAVE_SNAPSHOTS: `${prefix}_save_snapshots_v3`,
    PLAYER_OVERRIDES: `${prefix}_player_overrides_v3`,
    ACTIVE_AUCTION_SESSION: `${prefix}_active_session_v3`,
    LAST_SAVED: `${prefix}_last_saved_v3`,
  };
};

const STORAGE_KEYS = getStorageKeys('MEN');

// Legacy keys to clean up automatically
const LEGACY_STORAGE_PREFIXES = [
  'cricket_auction_teams_v1', 'cricket_auction_teams_v2',
  'cricket_auction_players_v1', 'cricket_auction_players_v2',
  'cricket_auction_transactions_v1', 'cricket_auction_transactions_v2',
  'cricket_auction_rules_v1', 'cricket_auction_rules_v2',
  'cricket_auction_tournament_v1', 'cricket_auction_tournament_v2',
  'cricket_auction_current_ply_v1', 'cricket_auction_current_ply_v2',
  'cricket_auction_current_bid_v1', 'cricket_auction_current_bid_v2',
  'cricket_auction_current_bidder_v1', 'cricket_auction_current_bidder_v2',
  'cricket_auction_bid_history_v1', 'cricket_auction_bid_history_v2',
];

export interface AppStoredState {
  teams: Team[];
  players: Player[];
  transactions: AuctionTransaction[];
  rules: AuctionRules;
  tournament: TournamentInfo;
  currentPlayerId: string | null;
  currentBid: number;
  currentBidderId: string | null;
  bidHistory: Array<{ id: string; teamId: string; teamName: string; amount: number; timestamp: string }>;
  auctionOrderMode?: AuctionOrderingMode;
  customAuctionOrderIds?: string[];
  activeAuctionSession?: ActiveAuctionSession | null;
  lastSaved?: string;
}

const TARGET_PURSE = 100000;
const WOMEN_KIDS_TARGET_PURSE = 50000;
const WOMEN_TEAM_COUNT = 5;
const KIDS_TEAM_COUNT = 4;
const TARGET_SQUAD_SIZE = 9;
const WOMEN_KIDS_SQUAD_SIZE = 8;

export function createEmptyCategoryTeams(category: 'WOMEN' | 'KIDS'): Team[] {
  const teamCount = category === 'WOMEN' ? WOMEN_TEAM_COUNT : KIDS_TEAM_COUNT;
  const palette =
    category === 'WOMEN'
      ? [
          { color: '#ec4899', secondary: '#be185d', logo: '⚡' },
          { color: '#a855f7', secondary: '#7e22ce', logo: '🔥' },
          { color: '#f43f5e', secondary: '#be123c', logo: '👑' },
          { color: '#06b6d4', secondary: '#0e7490', logo: '🌟' },
          { color: '#14b8a6', secondary: '#0f766e', logo: '🏆' },
        ]
      : [
          { color: '#0ea5e9', secondary: '#0369a1', logo: '⚡' },
          { color: '#10b981', secondary: '#047857', logo: '🦁' },
          { color: '#f59e0b', secondary: '#b45309', logo: '🚀' },
          { color: '#8b5cf6', secondary: '#6d28d9', logo: '🌟' },
        ];

  return Array.from({ length: teamCount }, (_, idx) => ({
    id: `${category.toLowerCase()}-team-${idx + 1}`,
    name: '',
    shortName: `T${idx + 1}`,
    logo: palette[idx].logo,
    color: palette[idx].color,
    secondaryColor: palette[idx].secondary,
    owner: '',
    captain: '',
    viceCaptain: '',
    startingBudget: WOMEN_KIDS_TARGET_PURSE,
    remainingBudget: WOMEN_KIDS_TARGET_PURSE,
    totalSpent: 0,
    squad: [],
    wishlist: [],
  }));
}

/** Restore safe auction rules: 100000 purse & 9-player squad for Men's; 50000 purse & 8-player squad for Women's & Kids'. */
export function sanitizeAuctionRules(rules?: AuctionRules | null, category: AuctionCategory = 'MEN'): AuctionRules {
  const defaultPurse = category === 'MEN' ? TARGET_PURSE : WOMEN_KIDS_TARGET_PURSE;
  const targetSquadSize = category === 'MEN' ? TARGET_SQUAD_SIZE : WOMEN_KIDS_SQUAD_SIZE;
  const source = rules || { ...initialAuctionRules, startingBudget: defaultPurse };
  let loadedRules: AuctionRules = {
    ...source,
    squadRules: {
      ...(source.squadRules || initialAuctionRules.squadRules),
      maxGradeAPlus: 9,
      maxGradeA: 9,
      maxGradeB: 9,
      maxGradeC: 9,
      maxGradeASpending: 100000,
      maxGradeBSpending: 100000,
    },
    gradeBasePrices: {
      gradeAPlus: 1000,
      gradeA: 1000,
      gradeB: 1000,
      gradeC: 1000,
      ...(source.gradeBasePrices || {}),
    },
  };

  loadedRules = {
    ...loadedRules,
    gradeBasePrices: {
      gradeAPlus: 1000,
      gradeA: 1000,
      gradeB: 1000,
      gradeC: 1000,
    },
  };

  if (category === 'MEN') {
    if (!loadedRules.startingBudget || loadedRules.startingBudget === 50000) {
      loadedRules = {
        ...loadedRules,
        startingBudget: defaultPurse,
      };
    }
  } else {
    if (!rules?.startingBudget || rules.startingBudget === 40000 || rules.startingBudget === 100000) {
      loadedRules = {
        ...loadedRules,
        startingBudget: WOMEN_KIDS_TARGET_PURSE,
      };
    }
  }

  if (loadedRules.squadRules) {
    const squadRules = { ...loadedRules.squadRules };
    if (category === 'MEN') {
      if (!squadRules.maxSquadSize || squadRules.maxSquadSize > targetSquadSize) {
        squadRules.maxSquadSize = targetSquadSize;
      }
      if (!squadRules.minSquadSize || squadRules.minSquadSize > targetSquadSize) {
        squadRules.minSquadSize = targetSquadSize;
      }
    } else {
      if (!squadRules.maxSquadSize || squadRules.maxSquadSize === 9 || squadRules.maxSquadSize > targetSquadSize) {
        squadRules.maxSquadSize = targetSquadSize;
      }
      if (!squadRules.minSquadSize || squadRules.minSquadSize === 9 || squadRules.minSquadSize > targetSquadSize) {
        squadRules.minSquadSize = targetSquadSize;
      }
    }
    if (!squadRules.maxGradeA || squadRules.maxGradeA > 2) {
      squadRules.maxGradeA = 2;
    }
    if (!squadRules.maxGradeB || squadRules.maxGradeB > 3) {
      squadRules.maxGradeB = 3;
    }
    if (!squadRules.maxGradeC || squadRules.maxGradeC > 2) {
      squadRules.maxGradeC = 2;
    }
    if (!squadRules.maxGradeASpending) {
      squadRules.maxGradeASpending = 30000;
    }
    if (!squadRules.maxGradeBSpending) {
      squadRules.maxGradeBSpending = 18000;
    }
    if (!squadRules.maxCaptainViceCaptainSpending) {
      squadRules.maxCaptainViceCaptainSpending = 50000;
    }
    loadedRules = { ...loadedRules, squadRules };
  }

  return loadedRules;
}

export function sanitizeTeamPurses(teams: Team[], purse = TARGET_PURSE, category: AuctionCategory = 'MEN'): Team[] {
  return (teams || []).map((team) => {
    const needsReset = category === 'MEN'
      ? (!team.startingBudget || team.startingBudget === 50000)
      : (!team.startingBudget || team.startingBudget === 40000 || team.startingBudget === 100000);
    if (needsReset) {
      const spent = team.totalSpent || 0;
      return {
        ...team,
        startingBudget: purse,
        remainingBudget: Math.max(0, purse - spent),
      };
    }
    return team;
  });
}

/**
 * Enforces the strict rule that at most ONE player in the entire database can have status 'in_auction'.
 * Any stale or duplicate 'in_auction' flags on other players are immediately sanitized.
 */
export function sanitizeSingleActiveAuctionPlayer(
  players: Player[],
  currentPlayerId: string | null
): { sanitizedPlayers: Player[]; sanitizedCurrentPlayerId: string | null } {
  const activeId = currentPlayerId || null;
  const activePlayer = activeId ? (players || []).find(p => p.id === activeId) : null;

  // Active lot is valid only if player exists and is not already sold/assigned to a team
  const isTargetValid = !!activePlayer && activePlayer.status !== 'sold' && !activePlayer.teamId;
  const resolvedCurrentPlayerId = isTargetValid ? activeId : null;

  let hasAssignedActive = false;
  const sanitizedPlayers = (players || []).map(p => {
    // If this player is the resolved active player
    if (resolvedCurrentPlayerId && p.id === resolvedCurrentPlayerId) {
      hasAssignedActive = true;
      return { ...p, status: 'in_auction' as const };
    }

    // Every other player with 'in_auction' is strictly sanitized to upcoming or sold!
    if (p.status === 'in_auction') {
      return {
        ...p,
        status: (p.teamId ? 'sold' : 'upcoming') as PlayerStatus,
      };
    }

    return p;
  });

  return {
    sanitizedPlayers,
    sanitizedCurrentPlayerId: hasAssignedActive ? resolvedCurrentPlayerId : null,
  };
}

/** Capitalize the first letter of each word. Leaves the rest of the word as written. */
export function capitalizePersonName(value: string | null | undefined): string {
  return String(value ?? '').replace(
    /(^|[^A-Za-z0-9])([a-z])/g,
    (_, separator: string, letter: string) => separator + letter.toUpperCase(),
  );
}

export function sanitizeAuctionState(state: AppStoredState, category: AuctionCategory = 'MEN'): AppStoredState {
  const rules = sanitizeAuctionRules(state.rules, category);
  const hasLeakedMensTeams =
    category !== 'MEN' &&
    Array.isArray(state.teams) &&
    (
      (state.teams.length === 12 && state.teams.some(t => /^team-\d+$/.test(t.id))) ||
      state.teams.some(t => ['Team Amol', 'Team Rehet', 'Team Chetan', 'Team Paras'].includes(t.name))
    );

  const fallbackTeams = category === 'MEN' ? initialTeams : createEmptyCategoryTeams(category);
  let rawTeams = hasLeakedMensTeams
    ? fallbackTeams
    : state.teams?.length
    ? state.teams
    : fallbackTeams;

  if (category === 'WOMEN' && rawTeams.length < WOMEN_TEAM_COUNT && rawTeams[0]?.id === 'women-team-1') {
    const extraTeams = createEmptyCategoryTeams('WOMEN').slice(rawTeams.length);
    rawTeams = [...rawTeams, ...extraTeams];
  }

  const teams = sanitizeTeamPurses(
    rawTeams,
    rules.startingBudget || (category === 'MEN' ? TARGET_PURSE : WOMEN_KIDS_TARGET_PURSE),
    category
  ).map((team) => ({
    ...team,
    name: capitalizePersonName(team.name),
    captain: team.captain ? capitalizePersonName(team.captain) : team.captain,
    viceCaptain: team.viceCaptain ? capitalizePersonName(team.viceCaptain) : team.viceCaptain,
  }));
  const { sanitizedPlayers, sanitizedCurrentPlayerId } = sanitizeSingleActiveAuctionPlayer(
    state.players || [],
    state.currentPlayerId || null
  );
  const tournament = state.tournament
    ? {
        ...state.tournament,
        venue:
          !state.tournament.venue || state.tournament.venue === 'Grand Arena Club & Sports Complex'
            ? 'Jade Club House'
            : state.tournament.venue,
      }
    : state.tournament;
  return {
    ...state,
    tournament,
    rules,
    teams,
    players: sanitizedPlayers.map((player) => ({
      ...player,
      name: capitalizePersonName(player.name),
    })),
    currentPlayerId: sanitizedCurrentPlayerId,
  };
}

export const loadStoredState = (category: AuctionCategory = 'MEN'): AppStoredState => {
  const keys = getStorageKeys(category);
  const defaultTournament: TournamentInfo =
    category === 'MEN'
      ? initialTournamentInfo
      : {
          ...initialTournamentInfo,
          name: category === 'WOMEN' ? "JCPL 4 — Women's Auction" : "JCPL 4 — Kids' Auction",
        };
  try {
    // Purge any outdated legacy v1 and v2 caches
    if (category === 'MEN' && typeof window !== 'undefined' && window.localStorage) {
      LEGACY_STORAGE_PREFIXES.forEach(key => {
        try { localStorage.removeItem(key); } catch {}
      });
    }

    const rawTeams = localStorage.getItem(keys.TEAMS);
    const rawPlayers = localStorage.getItem(keys.PLAYERS);
    const rawTransactions = localStorage.getItem(keys.TRANSACTIONS);
    const rawRules = localStorage.getItem(keys.RULES);
    const rawTournament = localStorage.getItem(keys.TOURNAMENT);
    const rawCurrentPlayerId = localStorage.getItem(keys.CURRENT_PLAYER_ID);
    const rawCurrentBid = localStorage.getItem(keys.CURRENT_BID);
    const rawCurrentBidderId = localStorage.getItem(keys.CURRENT_BIDDER_ID);
    const rawBidHistory = localStorage.getItem(keys.BID_HISTORY);

    let loadedPlayers: Player[] = rawPlayers ? JSON.parse(rawPlayers) : [];
    const defaultPurse = category === 'MEN' ? TARGET_PURSE : WOMEN_KIDS_TARGET_PURSE;
    const parsedRules: AuctionRules = rawRules
      ? JSON.parse(rawRules)
      : { ...initialAuctionRules, startingBudget: defaultPurse };
    const loadedRules = sanitizeAuctionRules(parsedRules, category);
    if (JSON.stringify(parsedRules) !== JSON.stringify(loadedRules)) {
      localStorage.setItem(keys.RULES, JSON.stringify(loadedRules));
    }

    if (!rawPlayers) {
      localStorage.setItem(keys.PLAYERS, JSON.stringify([]));
    }

    // Sanitize any player base prices that were accidentally set to 5100, 3100, 1100
    let didSanitizePrices = false;
    loadedPlayers = loadedPlayers.map(p => {
      if (p.grade === 'A' && p.basePrice === 5100) {
        didSanitizePrices = true;
        return { ...p, basePrice: 5000 };
      }
      if (p.grade === 'B' && p.basePrice === 3100) {
        didSanitizePrices = true;
        return { ...p, basePrice: 3000 };
      }
      if (p.grade === 'C' && p.basePrice === 1100) {
        didSanitizePrices = true;
        return { ...p, basePrice: 1000 };
      }
      return p;
    });

    if (didSanitizePrices) {
      localStorage.setItem(keys.PLAYERS, JSON.stringify(loadedPlayers));
    }

    loadedPlayers = deduplicatePlayers(applyPlayerOverrides(deduplicatePlayers(loadedPlayers), loadPlayerOverrides(category)));

    const parsedTeams: Team[] = rawTeams
      ? JSON.parse(rawTeams)
      : category === 'MEN'
      ? initialTeams
      : createEmptyCategoryTeams(category);
    let loadedTeams = sanitizeTeamPurses(
      parsedTeams,
      loadedRules.startingBudget || (category === 'MEN' ? TARGET_PURSE : WOMEN_KIDS_TARGET_PURSE)
    );
    if (!rawTeams || JSON.stringify(parsedTeams) !== JSON.stringify(loadedTeams)) {
      localStorage.setItem(keys.TEAMS, JSON.stringify(loadedTeams));
    }

    // For Mens tournament only, ensure a minimum of 12 teams
    if (category === 'MEN' && loadedTeams.length < 12) {
      const existingIds = new Set(loadedTeams.map(t => t.id));
      const toAdd = initialTeams.filter(t => !existingIds.has(t.id));
      loadedTeams = [...loadedTeams, ...toAdd];
      while (loadedTeams.length < 12) {
        const idx = loadedTeams.length + 1;
        loadedTeams.push({
          id: `team-${idx}`,
          name: `Franchise Team ${idx}`,
          shortName: `FT${idx}`,
          logo: '🏏',
          color: '#3b82f6',
          secondaryColor: '#1d4ed8',
          owner: 'Franchise Group',
          captain: `Captain ${idx}`,
          startingBudget: loadedRules.startingBudget || 100000,
          remainingBudget: loadedRules.startingBudget || 100000,
          totalSpent: 0,
          squad: [],
          wishlist: [],
        });
      }
      localStorage.setItem(keys.TEAMS, JSON.stringify(loadedTeams));
    }

    const rawOrderMode = localStorage.getItem(keys.AUCTION_ORDER_MODE);
    const rawCustomOrderIds = localStorage.getItem(keys.CUSTOM_ORDER_IDS);
    const rawActiveSession = localStorage.getItem(keys.ACTIVE_AUCTION_SESSION);
    const rawLastSaved = localStorage.getItem(keys.LAST_SAVED);

    const parsedCurrentPlayerId = rawCurrentPlayerId ? JSON.parse(rawCurrentPlayerId) : null;
    const { sanitizedPlayers, sanitizedCurrentPlayerId } = sanitizeSingleActiveAuctionPlayer(
      loadedPlayers,
      parsedCurrentPlayerId
    );

    return {
      teams: loadedTeams,
      players: sanitizedPlayers,
      transactions: rawTransactions ? JSON.parse(rawTransactions) : [],
      rules: loadedRules,
      tournament: rawTournament ? JSON.parse(rawTournament) : defaultTournament,
      currentPlayerId: sanitizedCurrentPlayerId,
      currentBid: rawCurrentBid ? Number(rawCurrentBid) : 0,
      currentBidderId: rawCurrentBidderId ? JSON.parse(rawCurrentBidderId) : null,
      bidHistory: rawBidHistory ? JSON.parse(rawBidHistory) : [],
      auctionOrderMode: (rawOrderMode as AuctionOrderingMode) || 'default',
      customAuctionOrderIds: rawCustomOrderIds ? JSON.parse(rawCustomOrderIds) : undefined,
      activeAuctionSession: rawActiveSession ? JSON.parse(rawActiveSession) : null,
      lastSaved: rawLastSaved || undefined,
    };
  } catch (err) {
    console.error('Error loading stored auction state, resetting:', err);
    return {
      teams: category === 'MEN' ? initialTeams : createEmptyCategoryTeams(category),
      players: [],
      transactions: [],
      rules: { ...initialAuctionRules, startingBudget: category === 'MEN' ? TARGET_PURSE : WOMEN_KIDS_TARGET_PURSE },
      tournament: defaultTournament,
      currentPlayerId: null,
      currentBid: 0,
      currentBidderId: null,
      bidHistory: [],
      auctionOrderMode: 'default',
      lastSaved: new Date().toISOString(),
    };
  }
};

export const isReadOnlyClientWindow = (): boolean => {
  if (typeof window === 'undefined') return false;
  const hash = window.location.hash.toLowerCase();
  const isRemoteTunnel = window.location.hostname.includes('trycloudflare.com');
  if (hash === '#spectator' || hash === '#projector' || hash === '#captain-view') return true;
  if (isRemoteTunnel && hash !== '#admin') return true;
  return false;
};

export const saveStoredState = (state: Partial<AppStoredState>, category: AuctionCategory = 'MEN') => {
  if (isReadOnlyClientWindow()) return;
  const keys = getStorageKeys(category);
  try {
    if (state.teams !== undefined) localStorage.setItem(keys.TEAMS, JSON.stringify(state.teams));
    if (state.players !== undefined || state.currentPlayerId !== undefined) {
      const activeId = state.currentPlayerId !== undefined ? state.currentPlayerId : null;
      const targetPlayers = state.players !== undefined ? state.players : [];
      const { sanitizedPlayers, sanitizedCurrentPlayerId } = sanitizeSingleActiveAuctionPlayer(
        targetPlayers,
        activeId
      );
      localStorage.setItem(keys.PLAYERS, JSON.stringify(sanitizedPlayers));
      localStorage.setItem(keys.CURRENT_PLAYER_ID, JSON.stringify(sanitizedCurrentPlayerId));
    }
    if (state.transactions !== undefined) localStorage.setItem(keys.TRANSACTIONS, JSON.stringify(state.transactions));
    if (state.rules !== undefined) localStorage.setItem(keys.RULES, JSON.stringify(state.rules));
    if (state.tournament !== undefined) localStorage.setItem(keys.TOURNAMENT, JSON.stringify(state.tournament));
    if (state.currentBid !== undefined) localStorage.setItem(keys.CURRENT_BID, String(state.currentBid));
    if (state.currentBidderId !== undefined) localStorage.setItem(keys.CURRENT_BIDDER_ID, JSON.stringify(state.currentBidderId));
    if (state.bidHistory !== undefined) localStorage.setItem(keys.BID_HISTORY, JSON.stringify(state.bidHistory));
    if (state.auctionOrderMode !== undefined) localStorage.setItem(keys.AUCTION_ORDER_MODE, state.auctionOrderMode);
    if (state.customAuctionOrderIds !== undefined) localStorage.setItem(keys.CUSTOM_ORDER_IDS, JSON.stringify(state.customAuctionOrderIds));
    if (state.activeAuctionSession !== undefined) {
      if (state.activeAuctionSession) {
        localStorage.setItem(keys.ACTIVE_AUCTION_SESSION, JSON.stringify(state.activeAuctionSession));
      } else {
        localStorage.removeItem(keys.ACTIVE_AUCTION_SESSION);
      }
    }
    const now = new Date().toISOString();
    localStorage.setItem(keys.LAST_SAVED, now);
  } catch (err) {
    console.error('Error saving auction state to localStorage:', err);
  }
};

// ================= PLAYER OVERRIDES MANAGEMENT (PERMANENT EDITS) =================

export const loadPlayerOverrides = (category: AuctionCategory = 'MEN'): Record<string, Partial<Player>> => {
  const keys = getStorageKeys(category);
  try {
    const raw = localStorage.getItem(keys.PLAYER_OVERRIDES);
    if (raw) return JSON.parse(raw);
  } catch {}
  return {};
};

export const savePlayerOverride = (playerId: string, override: Partial<Player>, category: AuctionCategory = 'MEN'): void => {
  if (isReadOnlyClientWindow()) return;
  const keys = getStorageKeys(category);
  try {
    const current = loadPlayerOverrides(category);
    current[playerId] = { ...(current[playerId] || {}), ...override };
    localStorage.setItem(keys.PLAYER_OVERRIDES, JSON.stringify(current));

    // Also persist to server disk storage in background
    if (typeof fetch !== 'undefined') {
      void ensureAdminSession().then(token => {
        const headers: Record<string, string> = { 'Content-Type': 'application/json' };
        if (token) headers['X-Admin-Token'] = token;
        return fetch(`/api/player-overrides?category=${category}`, {
          method: 'POST',
          headers,
          body: JSON.stringify({ [playerId]: current[playerId] }),
        });
      }).catch(() => {});
    }
  } catch (err) {
    console.error('Failed to save player override:', err);
  }
};

export const replacePlayerOverrides = (overrides: Record<string, Partial<Player>>, category: AuctionCategory = 'MEN'): void => {
  if (isReadOnlyClientWindow()) return;
  const keys = getStorageKeys(category);
  try {
    localStorage.setItem(keys.PLAYER_OVERRIDES, JSON.stringify(overrides || {}));
  } catch (err) {
    console.error('Failed to replace player overrides:', err);
  }
};

export const saveAllPlayerOverrides = (overrides: Record<string, Partial<Player>>, category: AuctionCategory = 'MEN'): void => {
  if (isReadOnlyClientWindow()) return;
  const keys = getStorageKeys(category);
  try {
    const current = loadPlayerOverrides(category);
    const merged = { ...current, ...overrides };
    localStorage.setItem(keys.PLAYER_OVERRIDES, JSON.stringify(merged));

    if (typeof fetch !== 'undefined') {
      void ensureAdminSession().then(token => {
        const headers: Record<string, string> = { 'Content-Type': 'application/json' };
        if (token) headers['X-Admin-Token'] = token;
        return fetch(`/api/player-overrides?category=${category}`, {
          method: 'POST',
          headers,
          body: JSON.stringify(merged),
        });
      }).catch(() => {});
    }
  } catch (err) {
    console.error('Failed to save all player overrides:', err);
  }
};

export const applyPlayerOverrides = (
  players: Player[],
  overrides?: Record<string, Partial<Player>>
): Player[] => {
  const ovr = overrides || loadPlayerOverrides();
  if (!ovr || Object.keys(ovr).length === 0) return players;

  // Build name-based lookup for resilience across ID regenerations or Excel re-imports
  const nameMap = new Map<string, Partial<Player>>();
  Object.values(ovr).forEach(patch => {
    if (patch && patch.name) {
      nameMap.set(patch.name.trim().toLowerCase(), patch);
    }
  });

  return players.map((p) => {
    const patch = ovr[p.id] || (p.name ? nameMap.get(p.name.trim().toLowerCase()) : undefined);
    if (!patch) return { ...p, grade: normalizeGrade(p.grade), basePrice: p.basePrice ?? 1000 };
    return {
      ...p,
      ...patch,
      grade: patch.grade ? normalizeGrade(patch.grade) : normalizeGrade(p.grade),
      basePrice: patch.basePrice ?? p.basePrice ?? 1000,
      stats: patch.stats ? { ...p.stats, ...patch.stats } : p.stats,
    };
  });
};

// ================= SAVE LOGS & SNAPSHOTS MANAGEMENT =================

export const loadSaveLogs = (category: AuctionCategory = 'MEN'): SaveLogEntry[] => {
  const keys = getStorageKeys(category);
  try {
    const raw = localStorage.getItem(keys.SAVE_LOGS);
    if (raw) return JSON.parse(raw);
  } catch {}
  return [];
};

export const replaceSaveLogs = (logs: SaveLogEntry[], category: AuctionCategory = 'MEN'): void => {
  if (isReadOnlyClientWindow()) return;
  const keys = getStorageKeys(category);
  try {
    localStorage.setItem(keys.SAVE_LOGS, JSON.stringify(logs));
    if (typeof fetch !== 'undefined') {
      void ensureAdminSession().then(token => {
        const headers: Record<string, string> = { 'Content-Type': 'application/json' };
        if (token) headers['X-Admin-Token'] = token;
        return fetch(`/api/save-logs-reset?category=${category}`, {
          method: 'POST',
          headers,
          body: JSON.stringify({ logs }),
        });
      }).catch(() => {});
    }
  } catch {}
};

export const appendSaveLog = (entry: SaveLogEntry, category: AuctionCategory = 'MEN'): void => {
  if (isReadOnlyClientWindow()) return;
  const keys = getStorageKeys(category);
  try {
    const logs = loadSaveLogs(category);
    const updated = [entry, ...logs.filter((l) => l.id !== entry.id)].slice(0, 500);
    localStorage.setItem(keys.SAVE_LOGS, JSON.stringify(updated));

    // Also sync to server disk log storage
    if (typeof fetch !== 'undefined') {
      void ensureAdminSession().then(token => {
        const headers: Record<string, string> = { 'Content-Type': 'application/json' };
        if (token) headers['X-Admin-Token'] = token;
        return fetch(`/api/save-logs?category=${category}`, {
          method: 'POST',
          headers,
          body: JSON.stringify(entry),
        });
      }).catch(() => {});
    }
  } catch {}
};

export const loadSaveSnapshots = (category: AuctionCategory = 'MEN'): SaveSnapshot[] => {
  const keys = getStorageKeys(category);
  try {
    const raw = localStorage.getItem(keys.SAVE_SNAPSHOTS);
    if (raw) return JSON.parse(raw);
  } catch {}
  return [];
};

export const createAndStoreSnapshot = (
  description: string,
  state: AppStoredState,
  name?: string,
  category: AuctionCategory = 'MEN'
): SaveSnapshot => {
  const keys = getStorageKeys(category);
  const snapshot: SaveSnapshot = {
    id: `snap-${Date.now()}-${Math.random().toString(36).substring(2, 6)}`,
    timestamp: new Date().toISOString(),
    name: name || `Backup: ${description}`,
    description,
    state: {
      players: state.players,
      teams: state.teams,
      transactions: state.transactions,
      tournament: state.tournament,
      rules: state.rules,
      auctionOrderMode: state.auctionOrderMode,
      customAuctionOrderIds: state.customAuctionOrderIds,
      gradeCategoryMaxBids: state.rules.gradeCategoryMaxBids,
      currentPlayerId: state.currentPlayerId,
      currentBid: state.currentBid,
      currentBidderId: state.currentBidderId,
    },
  };

  try {
    const existing = loadSaveSnapshots(category);
    const updated = [snapshot, ...existing].slice(0, 20);
    localStorage.setItem(keys.SAVE_SNAPSHOTS, JSON.stringify(updated));
  } catch (err) {
    console.error('Failed to store snapshot:', err);
  }

  return snapshot;
};

export const getLastSavedTimestamp = (category: AuctionCategory = 'MEN'): string => {
  const keys = getStorageKeys(category);
  return localStorage.getItem(keys.LAST_SAVED) || new Date().toISOString();
};

export const exportStateAsJSON = (state: AppStoredState): void => {
  const dataStr = 'data:text/json;charset=utf-8,' + encodeURIComponent(JSON.stringify(state, null, 2));
  const downloadAnchor = document.createElement('a');
  downloadAnchor.setAttribute('href', dataStr);
  downloadAnchor.setAttribute('download', `jcpl4_auction_backup_${new Date().toISOString().slice(0, 10)}.json`);
  document.body.appendChild(downloadAnchor);
  downloadAnchor.click();
  downloadAnchor.remove();
};

export const clearAuctionStorage = (category: AuctionCategory = 'MEN'): void => {
  const keys = getStorageKeys(category);
  Object.values(keys).forEach(k => localStorage.removeItem(k));
  if (category === 'MEN') {
    LEGACY_STORAGE_PREFIXES.forEach(k => localStorage.removeItem(k));
  }
};
