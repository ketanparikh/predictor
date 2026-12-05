import React, { useState, useEffect, useMemo } from 'react';
import { useAuction } from '../context/AuctionContext';
import { useTheme } from '../context/ThemeContext';
import { ThemeToggle } from '../components/ThemeToggle';
import { RoleBadge } from '../components/RoleBadge';
import { GradeBadge } from '../components/GradeBadge';
import { PlayerPhoto } from '../components/PlayerPhoto';
import { Player } from '../types/auction';
import { deduplicatePlayers, isGradeMatch, normalizeGrade } from '../utils/gradeUtils';
import {
  Trophy,
  Eye,
  Shield,
  Users,
  Radio,
  Maximize2,
  Minimize2,
  Sparkles,
  Crown,
  Star,
  TrendingUp,
  CheckCircle2,
  Zap,
  Flame,
  Award,
  Wallet,
  Database,
  Search,
  Lock,
} from 'lucide-react';

type CVCViewTab = 'purse_overview' | 'live_bidding' | 'players_sold' | 'purse_rankings' | 'player_database';

export const CaptainViceCaptainView: React.FC<{
  onOpenSpectator?: () => void;
}> = ({ onOpenSpectator }) => {
  const {
    category,
    hasGrades,
    logoutMensCvc,
    tournament,
    currentPlayer,
    currentBid,
    currentBidder,
    teams,
    players,
    transactions,
    bidHistory,
  } = useAuction();
  const { isDark } = useTheme();

  const [activeTab, setActiveTab] = useState<CVCViewTab>(
    currentPlayer ? 'live_bidding' : 'purse_overview'
  );
  const [isFullscreen, setIsFullscreen] = useState(false);
  const [selectedTeamFilter, setSelectedTeamFilter] = useState<string>('all');

  // Player Database (Read-Only) filter & sort state
  const [dbSearchTerm, setDbSearchTerm] = useState('');
  const [dbGradeFilter, setDbGradeFilter] = useState<string>('all');
  const [dbStatusFilter, setDbStatusFilter] = useState<string>('all');
  const [dbSortBy, setDbSortBy] = useState<'name_asc' | 'name_desc' | 'order' | 'grade'>('name_asc');

  const canonicalPlayers = useMemo(() => deduplicatePlayers(players), [players]);

  const gradeSummary = useMemo(() => {
    const counts = { 'A+': 0, A: 0, B: 0, C: 0 };
    canonicalPlayers.forEach(p => {
      const g = normalizeGrade(p.grade);
      if (g in counts) counts[g as keyof typeof counts]++;
    });
    return counts;
  }, [canonicalPlayers]);

  const getPlayerDbStatus = (p: Player): 'in_auction' | 'sold' | 'unsold' | 'available' => {
    if (currentPlayer && currentPlayer.id === p.id) return 'in_auction';
    if (p.status === 'sold' || Boolean(p.teamId)) return 'sold';
    if (p.status === 'unsold') return 'unsold';
    return 'available';
  };

  const filteredDbPlayers = useMemo(() => {
    const query = dbSearchTerm.trim().toLowerCase();
    const gradeOrder: Record<string, number> = { 'A+': 1, A: 2, B: 3, C: 4 };

    return canonicalPlayers
      .filter(p => {
        const matchesName =
          !query ||
          p.name.toLowerCase().includes(query) ||
          p.role.toLowerCase().includes(query);
        const matchesGrade =
          dbGradeFilter === 'all' || isGradeMatch(p.grade, dbGradeFilter);
        const status = getPlayerDbStatus(p);
        const matchesStatus =
          dbStatusFilter === 'all' || status === dbStatusFilter;
        return matchesName && matchesGrade && matchesStatus;
      })
      .sort((a, b) => {
        if (dbSortBy === 'name_asc') return a.name.localeCompare(b.name);
        if (dbSortBy === 'name_desc') return b.name.localeCompare(a.name);
        if (dbSortBy === 'grade') {
          const ga = gradeOrder[normalizeGrade(a.grade)] ?? 99;
          const gb = gradeOrder[normalizeGrade(b.grade)] ?? 99;
          if (ga !== gb) return ga - gb;
          return a.name.localeCompare(b.name);
        }
        return (a.auctionOrder ?? 9999) - (b.auctionOrder ?? 9999);
      });
  }, [canonicalPlayers, dbSearchTerm, dbGradeFilter, dbStatusFilter, dbSortBy, currentPlayer]);

  const soldPlayers = useMemo(
    () => players.filter(p => p.status === 'sold' || Boolean(p.teamId)),
    [players]
  );

  const activeTransactions = useMemo(
    () => transactions.filter(tx => !tx.undone),
    [transactions]
  );

  // Auto-switch to live bidding tab when a new player goes on the block
  useEffect(() => {
    if (currentPlayer) {
      setActiveTab('live_bidding');
    }
  }, [currentPlayer?.id]);

  // Fullscreen handler
  const toggleFullscreen = () => {
    if (!document.fullscreenElement) {
      document.documentElement.requestFullscreen().then(() => setIsFullscreen(true)).catch(() => {});
    } else {
      document.exitFullscreen().then(() => setIsFullscreen(false)).catch(() => {});
    }
  };

  useEffect(() => {
    const handleFsChange = () => {
      setIsFullscreen(Boolean(document.fullscreenElement));
    };
    document.addEventListener('fullscreenchange', handleFsChange);
    return () => document.removeEventListener('fullscreenchange', handleFsChange);
  }, []);

  // Helper to get all players belonging to a team (deduplicated)
  const getTeamPlayers = (teamId: string, squadIds: string[]): Player[] => {
    const seen = new Set<string>();
    return players.filter(p => {
      const belongs =
        squadIds.includes(p.id) ||
        (p.status === 'sold' && p.teamId === teamId);
      if (!belongs || seen.has(p.id)) return false;
      seen.add(p.id);
      return true;
    });
  };

  // Resolve sale type for a sold player from authoritative transactions / leadership flags
  const getSaleTypeLabel = (player: Player): { label: string; badgeClass: string } => {
    if (player.isCaptain || player.isPreAssignedCaptain) {
      return {
        label: 'Captain',
        badgeClass: 'bg-amber-500/20 text-amber-300 border-amber-500/40',
      };
    }
    if (player.isViceCaptain || player.isPreAssignedViceCaptain) {
      return {
        label: 'Vice-Captain',
        badgeClass: 'bg-sky-500/20 text-sky-300 border-sky-500/40',
      };
    }

    const tx = activeTransactions.find(t => t.playerId === player.id);
    if (tx) {
      if (tx.saleType === 'direct_add' || tx.id.startsWith('tx-direct-')) {
        return {
          label: 'Direct Player Add',
          badgeClass: 'bg-purple-500/20 text-purple-300 border-purple-500/40',
        };
      }
      if (tx.saleType === 'direct_sell') {
        return {
          label: 'Direct Sell',
          badgeClass: 'bg-cyan-500/20 text-cyan-300 border-cyan-500/40',
        };
      }
      if (tx.saleType === 'auction' || (tx.bidHistory && tx.bidHistory.length > 0)) {
        return {
          label: 'Normal Auction',
          badgeClass: 'bg-emerald-500/20 text-emerald-300 border-emerald-500/40',
        };
      }
      return {
        label: 'Direct Sell',
        badgeClass: 'bg-cyan-500/20 text-cyan-300 border-cyan-500/40',
      };
    }

    return {
      label: 'Normal Auction',
      badgeClass: 'bg-emerald-500/20 text-emerald-300 border-emerald-500/40',
    };
  };

  // Dynamic Purse Rankings: highest remaining purse to lowest
  const purseRankedTeams = useMemo(() => {
    return [...teams].sort((a, b) => {
      if (b.remainingBudget !== a.remainingBudget) {
        return b.remainingBudget - a.remainingBudget;
      }
      return a.name.localeCompare(b.name);
    });
  }, [teams]);

  const totalSpentAllTeams = useMemo(
    () => teams.reduce((acc, t) => acc + (t.totalSpent || 0), 0),
    [teams]
  );

  const recentSales = useMemo(
    () => [...activeTransactions].slice(0, 10),
    [activeTransactions]
  );

  const tabBtn = (active: boolean) =>
    `px-4 py-2 rounded-xl text-xs font-black transition-all flex items-center gap-2 cursor-pointer whitespace-nowrap ${
      active
        ? isDark
          ? 'bg-gradient-to-r from-amber-500/15 to-yellow-500/10 text-amber-300 border border-amber-500/40 shadow-sm scale-105'
          : 'auction-chrome bg-gradient-to-r from-indigo-600 to-fuchsia-500 text-white shadow-lg shadow-fuchsia-500/30 scale-105'
        : isDark
          ? 'text-slate-400 hover:text-slate-200 hover:bg-slate-900/70'
          : 'text-indigo-600 hover:text-fuchsia-600 hover:bg-violet-50'
    }`;

  return (
    <div className={`min-h-screen flex flex-col font-sans ${isDark ? 'text-slate-100 selection:bg-amber-500/30' : 'text-indigo-950 selection:bg-fuchsia-200 selection:text-indigo-950'}`}>
      {/* Top Live Broadcast Bar */}
      <div className={isDark
        ? 'bg-amber-500 text-slate-950 text-xs font-black px-4 py-1.5 flex items-center justify-between shadow-md overflow-hidden'
        : 'auction-chrome bg-gradient-to-r from-blue-600 via-violet-600 to-pink-500 text-white text-xs font-black px-4 py-1.5 flex items-center justify-between shadow-md overflow-hidden'
      }>
        <div className="flex items-center gap-2 flex-shrink-0">
          <span className={`w-2 h-2 rounded-full animate-ping ${isDark ? 'bg-slate-950' : 'bg-white'}`}></span>
          <span className="tracking-widest uppercase font-mono text-[11px]">CAPTAIN & VICE-CAPTAIN AUCTION VIEW</span>
        </div>

        <div className="truncate mx-4 text-center font-mono text-[11px] hidden sm:block">
          {currentPlayer ? (
            <span>
              🔴 ON THE BLOCK: <span className="underline">{currentPlayer.name}</span> ({hasGrades ? `Grade ${currentPlayer.grade} • ` : ''}{currentPlayer.role}) • HIGH BID: {currentBid.toLocaleString()} pts {currentBidder ? `by ${currentBidder.name}` : ''}
            </span>
          ) : (
            <span>
              STANDBY FOR NEXT LOT • {soldPlayers.length}/{players.length} PLAYERS SOLD • {teams.length} FRANCHISES
            </span>
          )}
        </div>

        <div className="flex items-center gap-1.5 font-mono text-[11px] flex-shrink-0">
          <Flame className={`w-3.5 h-3.5 ${isDark ? 'fill-slate-950' : 'fill-white'}`} />
          <span>READ-ONLY LIVE</span>
        </div>
      </div>

      {/* Main Header */}
      <header className={isDark
        ? 'sticky top-0 z-40 bg-slate-950/90 backdrop-blur-xl border-b border-slate-800 px-4 sm:px-6 py-3 flex items-center justify-between'
        : 'auction-chrome sticky top-0 z-40 bg-gradient-to-r from-blue-600 via-indigo-600 to-fuchsia-600 px-4 sm:px-6 py-3 flex items-center justify-between shadow-lg shadow-fuchsia-500/20'
      }>
        <div className="flex items-center gap-3 min-w-0">
          <div className="w-9 h-9 sm:w-10 sm:h-10 rounded-2xl bg-gradient-to-br from-amber-400 to-yellow-500 flex items-center justify-center text-slate-950 font-black shadow-lg shadow-amber-500/30 flex-shrink-0">
            <Crown className="w-5 h-5" />
          </div>
          <div className="min-w-0">
            <h1 className="font-black text-white text-base sm:text-lg leading-tight truncate tracking-tight">
              {tournament.name} — Captain & Vice-Captain View
            </h1>
            <div className={`text-[11px] font-mono flex items-center gap-2 mt-0.5 ${isDark ? 'text-slate-400' : 'text-indigo-100'}`}>
              <span className="flex items-center gap-1 text-emerald-300 font-bold">
                <span className="w-2 h-2 rounded-full bg-emerald-400 animate-pulse"></span>
                <span>LIVE SYNC</span>
              </span>
              <span>•</span>
              <span className="truncate">{teams.length} Franchises</span>
              <span>•</span>
              <span className="truncate">Full Financial Visibility (Read-Only)</span>
            </div>
          </div>
        </div>

        <div className="flex items-center gap-2 flex-shrink-0">
          <div className="hidden md:flex items-center gap-1.5 px-3 py-1 rounded-full bg-white/15 border border-white/25 text-white font-mono font-bold text-xs shadow-sm">
            <Zap className="w-3 h-3 text-emerald-300" />
            <span>REAL-TIME SYNC</span>
          </div>

          <div className="flex items-center gap-1.5 px-3 py-1 rounded-full bg-amber-500/20 border border-amber-400/40 text-amber-200 font-mono text-xs">
            <Crown className="w-3.5 h-3.5 text-amber-300" />
            <span className="font-bold">C & VC Portal</span>
          </div>

          <ThemeToggle compact />

          {category === 'MEN' && (
            <button
              type="button"
              onClick={() => void logoutMensCvc()}
              title="Lock & Logout from Men's C/VC Window"
              className="px-3 py-1.5 rounded-xl bg-rose-500/20 hover:bg-rose-500/35 border border-rose-400/40 text-rose-200 font-bold text-xs flex items-center gap-1.5 transition-all cursor-pointer shadow"
            >
              <Lock className="w-3.5 h-3.5" />
              <span>Lock / Logout</span>
            </button>
          )}

          <button
            onClick={toggleFullscreen}
            title={isFullscreen ? 'Exit Fullscreen' : 'Enter Fullscreen'}
            className="p-2 rounded-xl bg-white/15 hover:bg-white/25 border border-white/20 text-white transition-all cursor-pointer shadow"
          >
            {isFullscreen ? <Minimize2 className="w-4 h-4" /> : <Maximize2 className="w-4 h-4" />}
          </button>
        </div>
      </header>

      {/* 4 Main Sections Navigation Sub-bar */}
      <div className={`backdrop-blur-md px-4 sm:px-6 py-2.5 flex flex-wrap items-center justify-between gap-3 ${
        isDark ? 'bg-slate-950/80 border-b border-slate-800' : 'bg-white/80 border-b border-violet-200'
      }`}>
        <div className="flex items-center gap-2 flex-wrap">
          <button
            type="button"
            onClick={onOpenSpectator}
            className={tabBtn(false)}
          >
            <Eye className="w-3.5 h-3.5" />
            <span>Spectator</span>
          </button>
          <button
            type="button"
            className={tabBtn(true)}
          >
            <Crown className="w-3.5 h-3.5" />
            <span>Captains</span>
          </button>
          <button
            onClick={() => setActiveTab('purse_overview')}
            className={tabBtn(activeTab === 'purse_overview')}
          >
            <Wallet className="w-3.5 h-3.5" />
            <span>Team Purse Overview</span>
          </button>

          <button
            onClick={() => setActiveTab('live_bidding')}
            className={tabBtn(activeTab === 'live_bidding')}
          >
            <Radio className="w-3.5 h-3.5" />
            <span>Live Bidding Feed</span>
            {currentPlayer && (
              <span className="w-2 h-2 rounded-full bg-rose-500 animate-ping"></span>
            )}
          </button>

          <button
            onClick={() => setActiveTab('players_sold')}
            className={tabBtn(activeTab === 'players_sold')}
          >
            <Users className="w-3.5 h-3.5" />
            <span>Teams & Players Sold ({soldPlayers.length})</span>
          </button>

          <button
            onClick={() => setActiveTab('purse_rankings')}
            className={tabBtn(activeTab === 'purse_rankings')}
          >
            <TrendingUp className="w-3.5 h-3.5" />
            <span>Purse Rankings</span>
          </button>

          <button
            onClick={() => setActiveTab('player_database')}
            className={tabBtn(activeTab === 'player_database')}
          >
            <Database className="w-3.5 h-3.5" />
            <span>Player Database ({canonicalPlayers.length})</span>
          </button>
        </div>

        <div className="hidden lg:flex items-center gap-4 text-xs font-mono text-slate-400">
          <div>
            Pool Sold: <span className="text-amber-400 font-bold">{soldPlayers.length}</span> / {players.length}
          </div>
          <div>•</div>
          <div>
            Total Spent: <span className="text-emerald-400 font-bold">{totalSpentAllTeams.toLocaleString()}</span> pts
          </div>
        </div>
      </div>

      {/* Main Content Area */}
      <main className="flex-1 p-4 sm:p-6 lg:p-8 max-w-7xl w-full mx-auto space-y-6">
        {/* SECTION 1: TEAM PURSE OVERVIEW */}
        {activeTab === 'purse_overview' && (
          <div className="space-y-5">
            <div>
              <h2 className="text-lg font-black text-white flex items-center gap-2">
                <Wallet className="w-5 h-5 text-emerald-400" />
                <span>Team Purse Overview ({teams.length} Franchises)</span>
              </h2>
              <p className="text-xs text-slate-400 mt-0.5">
                Initial purse, total points spent, remaining purse, and players purchased per franchise
              </p>
            </div>

            <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-5">
              {teams.map(team => {
                const squadPlayers = getTeamPlayers(team.id, team.squad);
                const startBudget = team.startingBudget || 100000;
                const spent = team.totalSpent || 0;
                const remaining = team.remainingBudget ?? Math.max(0, startBudget - spent);
                const percentSpent = startBudget > 0 ? Math.min(100, (spent / startBudget) * 100) : 0;

                return (
                  <div
                    key={team.id}
                    style={{ borderTopColor: team.color || '#eab308' }}
                    className="rounded-3xl bg-slate-900/90 border border-slate-800 border-t-4 p-5 flex flex-col justify-between hover:border-slate-700 transition-all shadow-xl space-y-4"
                  >
                    <div className="space-y-4">
                      {/* Header */}
                      <div className="flex items-start justify-between gap-3">
                        <div className="flex items-center gap-3 min-w-0">
                          <span className="text-3xl p-2 rounded-2xl bg-slate-950 border border-slate-800 shadow-inner flex-shrink-0">
                            {team.logo}
                          </span>
                          <div className="min-w-0">
                            <div className="flex items-center gap-1.5 flex-wrap">
                              <h3 className="font-black text-white text-base leading-tight truncate">{team.name}</h3>
                              <span className="text-amber-400 font-mono text-[10px] font-bold px-1.5 py-0.5 rounded bg-amber-500/10 border border-amber-500/20">
                                {team.shortName}
                              </span>
                            </div>
                            <div className="text-xs text-amber-300 font-medium flex items-center gap-1 mt-1">
                              <Crown className="w-3.5 h-3.5 text-amber-400 flex-shrink-0" />
                              <span className="truncate">Captain: {team.captain || 'TBD'}</span>
                            </div>
                          </div>
                        </div>

                        <span className="px-2.5 py-1 rounded-xl bg-slate-950 border border-slate-800 text-xs font-mono font-bold text-slate-300 flex-shrink-0">
                          {squadPlayers.length} Players
                        </span>
                      </div>

                      {/* Financial Breakdown Grid */}
                      <div className="grid grid-cols-3 gap-2 text-center font-mono text-xs">
                        <div className="p-2.5 rounded-xl bg-slate-950 border border-slate-800">
                          <span className="text-[10px] text-slate-500 uppercase block">Initial</span>
                          <span className="font-bold text-slate-200 text-xs mt-0.5 block">
                            {startBudget.toLocaleString()} pts
                          </span>
                        </div>
                        <div className="p-2.5 rounded-xl bg-slate-950 border border-slate-800">
                          <span className="text-[10px] text-slate-500 uppercase block">Spent</span>
                          <span className="font-bold text-amber-400 text-xs mt-0.5 block">
                            {spent.toLocaleString()} pts
                          </span>
                        </div>
                        <div className="p-2.5 rounded-xl bg-slate-950 border border-emerald-500/30">
                          <span className="text-[10px] text-emerald-400/80 uppercase block">Remaining</span>
                          <span className="font-black text-emerald-400 text-xs mt-0.5 block">
                            {remaining.toLocaleString()} pts
                          </span>
                        </div>
                      </div>

                      {/* Purse Progress Bar */}
                      <div className="space-y-1 font-mono text-[10px] text-slate-400">
                        <div className="w-full bg-slate-800 h-2 rounded-full overflow-hidden">
                          <div
                            style={{ width: `${percentSpent}%`, backgroundColor: team.color || '#eab308' }}
                            className="h-full transition-all duration-300"
                          />
                        </div>
                        <div className="flex justify-between">
                          <span>Purse Utilized</span>
                          <span>{Math.round(percentSpent)}%</span>
                        </div>
                      </div>
                    </div>
                  </div>
                );
              })}
            </div>
          </div>
        )}

        {/* SECTION 2: LIVE BIDDING FEED */}
        {activeTab === 'live_bidding' && (
          <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
            {/* Left 7 Columns: Active Player Lot Spotlight */}
            <div className="lg:col-span-7 space-y-5">
              {currentPlayer ? (
                <div className="p-6 sm:p-7 rounded-3xl bg-slate-900 border-2 border-slate-800 shadow-2xl space-y-6 relative overflow-hidden">
                  <div
                    style={{
                      background: 'radial-gradient(circle at top right, rgba(245, 158, 11, 0.16), rgba(79, 70, 229, 0.12) 42%, transparent 70%)',
                    }}
                    className="absolute inset-0 pointer-events-none"
                  />

                  <div className="flex items-center justify-between relative z-10 flex-wrap gap-2">
                    <div className="flex flex-wrap items-center gap-2">
                      <GradeBadge grade={currentPlayer.grade} size="md" />
                      <RoleBadge role={currentPlayer.role} size="md" />
                      {currentPlayer.isCaptain && (
                        <span className="px-2.5 py-0.5 rounded-full bg-amber-500/20 text-amber-300 font-bold text-xs border border-amber-500/40 flex items-center gap-1">
                          👑 Captain
                        </span>
                      )}
                      {currentPlayer.isViceCaptain && (
                        <span className="px-2.5 py-0.5 rounded-full bg-sky-500/20 text-sky-300 font-bold text-xs border border-sky-500/40 flex items-center gap-1">
                          ⭐ Vice-Captain
                        </span>
                      )}
                    </div>

                    <span className="px-2.5 py-1 rounded-full bg-amber-500/20 border border-amber-500/40 font-mono font-black text-amber-400 text-xs tracking-wider animate-pulse">
                      🔴 LIVE LOT #{currentPlayer.auctionOrder || 1}
                    </span>
                  </div>

                  {/* Player Bio Hero */}
                  <div className="flex items-start gap-4 sm:gap-6 relative z-10">
                    <PlayerPhoto
                      src={currentPlayer.photo}
                      name={currentPlayer.name}
                      className="w-24 h-24 sm:w-28 sm:h-28 rounded-3xl bg-slate-800 border-2 border-slate-700 text-3xl sm:text-4xl text-slate-300 shadow-2xl flex-shrink-0"
                    />

                    <div className="min-w-0 flex-1 space-y-1.5">
                      <div className="text-[11px] font-mono font-bold text-amber-400 uppercase tracking-widest">
                        PLAYER CURRENTLY IN AUCTION
                      </div>
                      <h2 className="text-2xl sm:text-4xl font-black text-white tracking-tight leading-tight">
                        {currentPlayer.name}
                      </h2>

                      {(currentPlayer.description || currentPlayer.previousPerformance || currentPlayer.notes) && (
                        <div className="mt-2.5 p-3 rounded-2xl bg-slate-950/80 border border-slate-800 text-xs text-slate-300 italic font-sans leading-relaxed">
                          "{currentPlayer.description || currentPlayer.previousPerformance || currentPlayer.notes}"
                        </div>
                      )}
                    </div>
                  </div>

                  {/* Career Stats Grid */}
                  <div className="grid grid-cols-4 sm:grid-cols-6 gap-2 text-center font-mono bg-slate-950 p-3.5 rounded-2xl border border-slate-800 text-xs relative z-10">
                    <div>
                      <div className="text-[10px] text-slate-500 uppercase">Matches</div>
                      <div className="font-black text-white text-sm mt-0.5">{currentPlayer.stats?.matches ?? 0}</div>
                    </div>
                    <div>
                      <div className="text-[10px] text-slate-500 uppercase">Runs</div>
                      <div className="font-black text-amber-400 text-sm mt-0.5">{currentPlayer.stats?.runs ?? 0}</div>
                    </div>
                    <div>
                      <div className="text-[10px] text-slate-500 uppercase">Avg / SR</div>
                      <div className="font-bold text-slate-300 text-xs mt-0.5">
                        {(currentPlayer.stats?.average ?? 0).toFixed(1)} / {Math.round(currentPlayer.stats?.strikeRate ?? 0)}
                      </div>
                    </div>
                    <div>
                      <div className="text-[10px] text-slate-500 uppercase">High Score</div>
                      <div className="font-black text-amber-300 text-sm mt-0.5">{currentPlayer.stats?.highestScore ?? '-'}</div>
                    </div>
                    <div>
                      <div className="text-[10px] text-slate-500 uppercase">Wickets</div>
                      <div className="font-black text-emerald-400 text-sm mt-0.5">{currentPlayer.stats?.wickets ?? 0}</div>
                    </div>
                    <div>
                      <div className="text-[10px] text-slate-500 uppercase">Economy</div>
                      <div className="font-bold text-emerald-300 text-xs mt-0.5">
                        {(currentPlayer.stats?.economyRate ?? 0) > 0 ? (currentPlayer.stats?.economyRate ?? 0).toFixed(2) : '-'}
                      </div>
                    </div>
                  </div>

                  {/* Base Price Strip */}
                  <div className="p-3.5 rounded-2xl bg-amber-500/10 border border-amber-500/30 flex items-center justify-between font-mono text-xs relative z-10">
                    <span className="text-amber-300 font-bold uppercase tracking-wider">BASE PRICE</span>
                    <span className="text-base font-black text-amber-400">{(currentPlayer.basePrice || 1000).toLocaleString()} pts</span>
                  </div>
                </div>
              ) : (
                <div className="p-10 sm:p-14 rounded-3xl bg-slate-900 border-2 border-slate-800 text-center space-y-4 shadow-2xl">
                  <div className="w-20 h-20 rounded-3xl bg-slate-800/80 mx-auto flex items-center justify-center text-4xl shadow-inner">
                    🏏
                  </div>
                  <div>
                    <h2 className="text-2xl sm:text-3xl font-black text-white">Auction Block Standby</h2>
                    <p className="text-sm text-slate-400 font-mono mt-1 max-w-md mx-auto">
                      Awaiting the auctioneer to place the next player on the live bidding block.
                    </p>
                  </div>

                  {recentSales.length > 0 && (
                    <div className="mt-6 pt-6 border-t border-slate-800 max-w-md mx-auto text-left">
                      <div className="text-[11px] font-mono text-amber-400 font-bold uppercase tracking-wider mb-2 flex items-center gap-1.5">
                        <Sparkles className="w-3.5 h-3.5" />
                        <span>Most Recent Sale</span>
                      </div>
                      <div className="p-4 rounded-2xl bg-slate-950 border border-slate-800 flex items-center justify-between">
                        <div>
                          <div className="font-bold text-white text-base">{recentSales[0].playerName}</div>
                          <div className="text-xs text-emerald-400 font-mono">Sold to {recentSales[0].teamName}</div>
                        </div>
                        <div className="font-mono font-black text-amber-400 text-lg">
                          {recentSales[0].soldPrice.toLocaleString()} pts
                        </div>
                      </div>
                    </div>
                  )}
                </div>
              )}
            </div>

            {/* Right 5 Columns: Live Bidding Board & Chronological Bid History */}
            <div className="lg:col-span-5 space-y-5">
              <div className="p-6 sm:p-7 rounded-3xl bg-slate-900 border-2 border-amber-500/40 shadow-[0_0_40px_rgba(245,158,11,0.18)] text-center space-y-4 relative overflow-hidden">
                <div className="flex items-center justify-between px-3 py-1.5 rounded-xl bg-slate-950 border border-slate-800 text-xs font-mono">
                  <span className="text-slate-400 font-bold">STATUS</span>
                  <div className="flex items-center gap-1.5 text-emerald-400 font-bold">
                    <span className={`w-2 h-2 rounded-full ${currentPlayer ? 'bg-emerald-400 animate-ping' : 'bg-slate-500'}`}></span>
                    <span>{currentPlayer ? 'LIVE BIDDING' : 'STANDBY'}</span>
                  </div>
                </div>

                <div>
                  <div className="text-xs font-mono tracking-widest uppercase text-slate-400 font-bold">
                    CURRENT HIGHEST BID
                  </div>
                  <div className="text-5xl sm:text-6xl font-black font-mono text-amber-400 tracking-tight my-2">
                    {currentBid.toLocaleString()}
                    <span className="text-base font-medium text-slate-400 ml-2">pts</span>
                  </div>
                </div>

                {/* Highest Bidding Franchise */}
                <div className="min-h-[70px] flex items-center justify-center">
                  {currentBidder ? (
                    <div
                      style={{ borderColor: currentBidder.color || '#eab308' }}
                      className="px-5 py-3 rounded-2xl bg-slate-950 border-2 shadow-xl flex items-center gap-3 w-full max-w-sm justify-center"
                    >
                      <span className="text-3xl">{currentBidder.logo}</span>
                      <div className="text-left">
                        <div className="text-[10px] text-amber-400 font-mono font-bold uppercase tracking-wider">
                          HIGHEST BIDDING FRANCHISE
                        </div>
                        <div className="text-base font-black text-white">{currentBidder.name}</div>
                        <div className="text-[10px] text-slate-400 font-mono">
                          Purse if won: {Math.max(0, currentBidder.remainingBudget - currentBid).toLocaleString()} pts
                        </div>
                      </div>
                    </div>
                  ) : (
                    <div className="px-4 py-2.5 rounded-xl bg-slate-950/80 border border-slate-800 text-xs font-mono text-slate-400">
                      {currentPlayer ? `Opening bid at ${(currentPlayer.basePrice || 1000).toLocaleString()} pts` : 'No active bids'}
                    </div>
                  )}
                </div>

                {/* Chronological Bidding History */}
                <div className="pt-3 border-t border-slate-800 text-left">
                  <div className="flex items-center justify-between text-xs font-mono mb-2">
                    <span className="text-slate-400 uppercase font-bold">Bidding History ({bidHistory.length})</span>
                    <span className="text-[10px] text-slate-500">Latest First</span>
                  </div>

                  {bidHistory.length === 0 ? (
                    <div className="p-4 rounded-xl bg-slate-950/50 border border-dashed border-slate-800 text-center text-xs text-slate-500 font-mono">
                      No bids placed in this lot yet.
                    </div>
                  ) : (
                    <div className="space-y-1.5 max-h-56 overflow-y-auto pr-1">
                      {bidHistory.map((bid, idx) => (
                        <div
                          key={bid.id || idx}
                          className={`p-2.5 rounded-xl border flex items-center justify-between text-xs font-mono ${
                            idx === 0
                              ? 'border-amber-500/60 bg-amber-500/15 text-white font-bold shadow-sm'
                              : 'border-slate-800/80 bg-slate-950/60 text-slate-400'
                          }`}
                        >
                          <div className="truncate mr-2 flex items-center gap-2">
                            {idx === 0 && (
                              <span className="px-1.5 py-0.5 rounded bg-amber-500 text-slate-950 text-[9px] font-black uppercase">
                                LATEST
                              </span>
                            )}
                            <span className="font-bold text-white truncate">{bid.teamName}</span>
                            <span className="text-[10px] text-slate-500">
                              {new Date(bid.timestamp).toLocaleTimeString()}
                            </span>
                          </div>
                          <span className="font-black text-amber-400 flex-shrink-0">
                            {bid.amount.toLocaleString()} pts
                          </span>
                        </div>
                      ))}
                    </div>
                  )}
                </div>
              </div>
            </div>
          </div>
        )}

        {/* SECTION 3: TEAMS & PLAYERS SOLD */}
        {activeTab === 'players_sold' && (
          <div className="space-y-5">
            <div>
              <h2 className="text-lg font-black text-white flex items-center gap-2">
                <CheckCircle2 className="w-5 h-5 text-emerald-400" />
                <span>Teams & Players Sold ({soldPlayers.length} Total)</span>
              </h2>
              <p className="text-xs text-slate-400 mt-0.5">
                Complete breakdown of purchased players, grades, sale types, and final prices in points
              </p>
            </div>

            {/* Franchise Filter Pills */}
            <div className="flex flex-wrap items-center gap-2 pb-2 overflow-x-auto no-scrollbar">
              <button
                onClick={() => setSelectedTeamFilter('all')}
                className={`px-3 py-1.5 rounded-xl text-xs font-bold transition-all cursor-pointer ${
                  selectedTeamFilter === 'all'
                    ? 'bg-amber-500 text-slate-950 shadow'
                    : 'bg-slate-900 border border-slate-800 text-slate-300 hover:text-white'
                }`}
              >
                All Franchises ({teams.length})
              </button>
              {teams.map(t => (
                <button
                  key={t.id}
                  onClick={() => setSelectedTeamFilter(t.id)}
                  className={`px-3 py-1.5 rounded-xl text-xs font-bold transition-all flex items-center gap-1.5 cursor-pointer ${
                    selectedTeamFilter === t.id
                      ? 'bg-amber-500 text-slate-950 shadow'
                      : 'bg-slate-900 border border-slate-800 text-slate-300 hover:text-white'
                  }`}
                >
                  <span>{t.logo}</span>
                  <span>{t.shortName}</span>
                </button>
              ))}
            </div>

            {/* Teams & Sold Players Cards */}
            <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
              {teams
                .filter(t => selectedTeamFilter === 'all' || t.id === selectedTeamFilter)
                .map(team => {
                  const squadPlayers = getTeamPlayers(team.id, team.squad);

                  return (
                    <div
                      key={team.id}
                      style={{ borderTopColor: team.color || '#eab308' }}
                      className="rounded-3xl bg-slate-900/90 border border-slate-800 border-t-4 p-5 flex flex-col justify-between shadow-xl space-y-4"
                    >
                      <div className="space-y-3">
                        <div className="flex items-start justify-between gap-3 border-b border-slate-800 pb-3">
                          <div className="flex items-center gap-3 min-w-0">
                            <span className="text-3xl p-2 rounded-2xl bg-slate-950 border border-slate-800 flex-shrink-0">
                              {team.logo}
                            </span>
                            <div className="min-w-0">
                              <div className="flex items-center gap-1.5">
                                <h3 className="font-black text-white text-base truncate">{team.name}</h3>
                                <span className="text-amber-400 font-mono text-[10px] font-bold px-1.5 py-0.5 rounded bg-amber-500/10 border border-amber-500/20">
                                  {team.shortName}
                                </span>
                              </div>
                              <div className="text-xs font-mono text-slate-400 mt-0.5">
                                {squadPlayers.length} Players • Remaining: <strong className="text-emerald-400">{team.remainingBudget.toLocaleString()} pts</strong>
                              </div>
                            </div>
                          </div>

                          <div className="text-right font-mono flex-shrink-0">
                            <div className="text-[10px] text-slate-500 uppercase">Total Spent</div>
                            <div className="text-sm font-black text-amber-400">
                              {(team.totalSpent || 0).toLocaleString()} pts
                            </div>
                          </div>
                        </div>

                        {squadPlayers.length === 0 ? (
                          <div className="text-center py-8 text-xs text-slate-500 font-mono border border-dashed border-slate-800 rounded-xl">
                            No players sold to {team.name} yet.
                          </div>
                        ) : (
                          <div className="space-y-2 max-h-72 overflow-y-auto pr-1">
                            {squadPlayers.map(p => {
                              const saleInfo = getSaleTypeLabel(p);
                              return (
                                <div
                                  key={p.id}
                                  className="p-2.5 rounded-xl bg-slate-950 border border-slate-800 flex items-center justify-between gap-2 text-xs"
                                >
                                  <div className="min-w-0 flex-1 space-y-1">
                                    <div className="flex items-center gap-1.5 flex-wrap">
                                      <span className="font-bold text-white truncate">{p.name}</span>
                                      {p.isCaptain && <Crown className="w-3 h-3 text-amber-400 flex-shrink-0" />}
                                      {p.isViceCaptain && <Star className="w-3 h-3 text-sky-400 flex-shrink-0" />}
                                      <GradeBadge grade={p.grade} size="sm" />
                                    </div>
                                    <div className="flex items-center gap-1.5 flex-wrap text-[10px]">
                                      <span className="text-slate-400 font-mono">{team.shortName}</span>
                                      <span className="text-slate-600">•</span>
                                      <span className={`px-1.5 py-0.5 rounded border font-semibold ${saleInfo.badgeClass}`}>
                                        {saleInfo.label}
                                      </span>
                                    </div>
                                  </div>

                                  <div className="font-mono font-black text-amber-400 text-sm flex-shrink-0">
                                    {(p.soldPrice ?? 0).toLocaleString()} pts
                                  </div>
                                </div>
                              );
                            })}
                          </div>
                        )}
                      </div>
                    </div>
                  );
                })}
            </div>
          </div>
        )}

        {/* SECTION 4: PURSE RANKINGS */}
        {activeTab === 'purse_rankings' && (
          <div className="p-6 sm:p-8 rounded-3xl bg-slate-900 border border-slate-800 shadow-2xl space-y-5">
            <div className="border-b border-slate-800 pb-4 flex flex-col sm:flex-row sm:items-center justify-between gap-2">
              <div>
                <h2 className="text-base sm:text-lg font-black text-white uppercase font-mono tracking-wider flex items-center gap-2">
                  <Award className="w-5 h-5 text-amber-400" />
                  <span>Franchise Purse Rankings ({purseRankedTeams.length} Teams)</span>
                </h2>
                <p className="text-xs text-slate-400 mt-1">
                  Live rankings sorted from highest remaining purse to lowest with points breakdown
                </p>
              </div>
            </div>

            <div className="grid grid-cols-1 md:grid-cols-2 gap-3.5">
              {purseRankedTeams.map((t, index) => {
                const rank = index + 1;
                const squadCount = getTeamPlayers(t.id, t.squad).length;
                const rankBadgeStyle =
                  rank === 1
                    ? 'bg-amber-500/20 text-amber-300 border-amber-400/60 shadow-[0_0_12px_rgba(245,158,11,0.25)]'
                    : rank === 2
                    ? 'bg-slate-300/15 text-slate-200 border-slate-400/50'
                    : rank === 3
                    ? 'bg-orange-500/20 text-orange-300 border-orange-400/50'
                    : 'bg-slate-900 text-slate-400 border-slate-800';

                return (
                  <div
                    key={t.id}
                    style={{ borderLeftColor: t.color || '#eab308' }}
                    className="p-4 rounded-2xl bg-slate-950 border border-slate-800 border-l-4 flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between text-xs hover:border-slate-700 transition-all"
                  >
                    <div className="flex items-start gap-3 min-w-0">
                      <span className={`w-9 h-9 rounded-xl border font-mono font-black text-sm flex items-center justify-center flex-shrink-0 ${rankBadgeStyle}`}>
                        #{rank}
                      </span>
                      <span className="text-2xl sm:text-3xl flex-shrink-0 leading-none">{t.logo}</span>
                      <div className="min-w-0">
                        <div className="flex flex-wrap items-center gap-x-1.5 gap-y-1">
                          <span className="font-black text-white text-sm break-words">{t.name}</span>
                          <span className="text-[10px] font-mono font-bold text-amber-400 px-1.5 py-0.5 rounded bg-amber-500/10 border border-amber-500/20 flex-shrink-0">
                            {t.shortName}
                          </span>
                        </div>
                        <div className="text-[11px] text-slate-400 font-mono mt-0.5 break-words">
                          Squad: <span className="text-white font-semibold">{squadCount} players</span> • Captain: {t.captain || 'TBD'}
                        </div>
                      </div>
                    </div>

                    <div className="text-right font-mono flex-shrink-0">
                      <div className="text-emerald-400 font-black text-base">
                        {t.remainingBudget.toLocaleString()} pts
                      </div>
                      <div className="text-[10px] text-amber-300/90">
                        Spent: {(t.totalSpent || 0).toLocaleString()} pts
                      </div>
                    </div>
                  </div>
                );
              })}
            </div>
          </div>
        )}

        {/* SECTION 5: PLAYER DATABASE (STRICTLY READ-ONLY REFERENCE) */}
        {activeTab === 'player_database' && (
          <div className="space-y-5">
            {/* Header & Grade Count Summary */}
            <div className="flex flex-col lg:flex-row lg:items-center justify-between gap-4">
              <div>
                <div className="flex items-center gap-2.5 flex-wrap">
                  <h2 className="text-lg font-black text-white flex items-center gap-2">
                    <Database className="w-5 h-5 text-amber-400" />
                    <span>Player Database ({canonicalPlayers.length} Players)</span>
                  </h2>
                  <span className="px-2.5 py-0.5 rounded-full bg-slate-800 border border-slate-700 text-slate-300 font-mono text-[11px] font-bold flex items-center gap-1">
                    <Lock className="w-3 h-3 text-amber-400" />
                    <span>Read-Only Reference</span>
                  </span>
                </div>
                <p className="text-xs text-slate-400 mt-1">
                  Complete authoritative player directory synchronized live with the auction database
                </p>
              </div>

              {/* Grade Count Pills (Men's Auction Only) */}
              {hasGrades && (
                <div className="flex flex-wrap items-center gap-2 font-mono text-xs">
                  <span className="px-2.5 py-1 rounded-xl bg-purple-500/15 border border-purple-500/30 text-amber-200 font-bold">
                    A+: {gradeSummary['A+']}
                  </span>
                  <span className="px-2.5 py-1 rounded-xl bg-amber-500/15 border border-amber-500/30 text-amber-300 font-bold">
                    A: {gradeSummary.A}
                  </span>
                  <span className="px-2.5 py-1 rounded-xl bg-sky-500/15 border border-sky-500/30 text-sky-300 font-bold">
                    B: {gradeSummary.B}
                  </span>
                  <span className="px-2.5 py-1 rounded-xl bg-emerald-500/15 border border-emerald-500/30 text-emerald-300 font-bold">
                    C: {gradeSummary.C}
                  </span>
                </div>
              )}
            </div>

            {/* Search, Filter & Sort Controls (Read-Only Filtering Only) */}
            <div className="p-4 rounded-2xl bg-slate-900/90 border border-slate-800 grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3">
              {/* Search by Name */}
              <div className="relative">
                <Search className="w-4 h-4 text-slate-500 absolute left-3 top-1/2 -translate-y-1/2" />
                <input
                  type="text"
                  value={dbSearchTerm}
                  onChange={e => setDbSearchTerm(e.target.value)}
                  placeholder="Search player by name..."
                  className="w-full pl-9 pr-3 py-2 rounded-xl bg-slate-950 border border-slate-800 text-xs text-white placeholder-slate-500 focus:outline-none focus:border-amber-500"
                />
              </div>

              {/* Filter by Grade (Men's Auction Only) */}
              {hasGrades && (
                <select
                  value={dbGradeFilter}
                  onChange={e => setDbGradeFilter(e.target.value)}
                  aria-label="Filter by Grade"
                  className="w-full px-3 py-2 rounded-xl bg-slate-950 border border-slate-800 text-xs text-slate-200 font-semibold focus:outline-none focus:border-amber-500"
                >
                  <option value="all">All Grades ({canonicalPlayers.length})</option>
                  <option value="A+">Grade A+ ({gradeSummary['A+']})</option>
                  <option value="A">Grade A ({gradeSummary.A})</option>
                  <option value="B">Grade B ({gradeSummary.B})</option>
                  <option value="C">Grade C ({gradeSummary.C})</option>
                </select>
              )}

              {/* Filter by Status */}
              <select
                value={dbStatusFilter}
                onChange={e => setDbStatusFilter(e.target.value)}
                aria-label="Filter by Status"
                className="w-full px-3 py-2 rounded-xl bg-slate-950 border border-slate-800 text-xs text-slate-200 font-semibold focus:outline-none focus:border-amber-500"
              >
                <option value="all">All Statuses</option>
                <option value="available">Available</option>
                <option value="in_auction">LIVE NOW</option>
                <option value="sold">Sold</option>
                <option value="unsold">Unsold</option>
              </select>

              {/* Sort Options */}
              <select
                value={dbSortBy}
                onChange={e => setDbSortBy(e.target.value as 'name_asc' | 'name_desc' | 'order' | 'grade')}
                aria-label="Sort Players"
                className="w-full px-3 py-2 rounded-xl bg-slate-950 border border-slate-800 text-xs text-slate-200 font-semibold focus:outline-none focus:border-amber-500"
              >
                <option value="name_asc">Sort: Name (A → Z)</option>
                <option value="name_desc">Sort: Name (Z → A)</option>
                <option value="order">Sort: Auction Order</option>
                {hasGrades && <option value="grade">Sort: Grade (A+ → C)</option>}
              </select>
            </div>

            {/* Results Counter */}
            <div className="flex items-center justify-between text-xs font-mono text-slate-400 px-1">
              <span>
                Showing <strong className="text-white">{filteredDbPlayers.length}</strong> of{' '}
                <strong className="text-white">{canonicalPlayers.length}</strong> players
              </span>
              {(dbSearchTerm || dbGradeFilter !== 'all' || dbStatusFilter !== 'all') && (
                <button
                  type="button"
                  onClick={() => {
                    setDbSearchTerm('');
                    setDbGradeFilter('all');
                    setDbStatusFilter('all');
                  }}
                  className="text-amber-400 hover:text-amber-300 underline font-semibold cursor-pointer"
                >
                  Clear Filters
                </button>
              )}
            </div>

            {/* Read-Only Player Cards Grid */}
            {filteredDbPlayers.length === 0 ? (
              <div className="p-12 rounded-3xl bg-slate-900 border border-dashed border-slate-800 text-center text-xs text-slate-400 font-mono">
                No players match the selected search or filter criteria.
              </div>
            ) : (
              <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-4">
                {filteredDbPlayers.map(p => {
                  const status = getPlayerDbStatus(p);
                  const soldTeam = p.teamId ? teams.find(t => t.id === p.teamId) : null;

                  const statusBadge =
                    status === 'in_auction'
                      ? { label: 'LIVE NOW', cls: 'bg-amber-500 text-slate-950 animate-pulse font-black' }
                      : status === 'sold'
                      ? { label: 'SOLD', cls: 'bg-emerald-500/20 text-emerald-300 border border-emerald-500/40 font-bold' }
                      : status === 'unsold'
                      ? { label: 'UNSOLD', cls: 'bg-rose-500/20 text-rose-300 border border-rose-500/40 font-bold' }
                      : { label: 'AVAILABLE', cls: 'bg-sky-500/15 text-sky-300 border border-sky-500/30 font-bold' };

                  return (
                    <div
                      key={p.id}
                      className={`rounded-2xl bg-slate-900/90 border p-4 flex flex-col justify-between space-y-3 transition-all ${
                        status === 'in_auction'
                          ? 'border-amber-500/80 ring-1 ring-amber-400 shadow-[0_0_20px_rgba(245,158,11,0.2)]'
                          : status === 'sold'
                          ? 'border-emerald-500/35'
                          : 'border-slate-800'
                      }`}
                    >
                      <div className="space-y-3">
                        {/* Top Badges: Grade, Role, Status */}
                        <div className="flex items-center justify-between gap-2 flex-wrap">
                          <div className="flex items-center gap-1.5 flex-wrap">
                            <GradeBadge grade={p.grade} size="sm" />
                            <RoleBadge role={p.role} size="sm" />
                          </div>
                          <span className={`px-2 py-0.5 rounded-lg text-[10px] font-mono tracking-wider uppercase ${statusBadge.cls}`}>
                            {statusBadge.label}
                          </span>
                        </div>

                        {/* Player Name & Photo */}
                        <div className="flex items-center gap-3">
                          <PlayerPhoto
                            src={p.photo}
                            name={p.name}
                            className="w-12 h-12 rounded-xl bg-slate-800 border border-slate-700 text-base text-slate-300 flex-shrink-0"
                          />
                          <div className="min-w-0 flex-1">
                            <div className="flex items-center gap-1.5">
                              <h3 className="font-black text-white text-sm truncate">{p.name}</h3>
                              {p.isCaptain && <Crown className="w-3.5 h-3.5 text-amber-400 flex-shrink-0" />}
                              {p.isViceCaptain && <Star className="w-3.5 h-3.5 text-sky-400 flex-shrink-0" />}
                            </div>
                            <div className="text-[11px] font-mono text-slate-400 mt-0.5">
                              {p.auctionOrder ? `Lot #${p.auctionOrder}` : 'Registered Player'}
                              {p.age ? ` • Age ${p.age}` : ''}
                            </div>
                          </div>
                        </div>

                        {/* Available Career Stats */}
                        {p.stats && (p.stats.matches > 0 || p.stats.runs > 0 || p.stats.wickets > 0) && (
                          <div className="grid grid-cols-3 gap-1.5 text-center font-mono text-[10px] bg-slate-950 p-2 rounded-xl border border-slate-800/80">
                            <div>
                              <span className="text-slate-500 block">MAT</span>
                              <span className="font-bold text-white">{p.stats.matches}</span>
                            </div>
                            <div>
                              <span className="text-slate-500 block">RUNS</span>
                              <span className="font-bold text-amber-400">{p.stats.runs}</span>
                            </div>
                            <div>
                              <span className="text-slate-500 block">WKTS</span>
                              <span className="font-bold text-emerald-400">{p.stats.wickets}</span>
                            </div>
                          </div>
                        )}
                      </div>

                      {/* Bottom Team / Price Strip (Read-Only) */}
                      <div className="pt-2.5 border-t border-slate-800/80 flex items-center justify-between text-xs font-mono">
                        {soldTeam ? (
                          <>
                            <span className="flex items-center gap-1.5 text-emerald-300 font-bold truncate mr-2">
                              <span>{soldTeam.logo}</span>
                              <span className="truncate">{soldTeam.name}</span>
                            </span>
                            <span className="text-amber-400 font-black flex-shrink-0">
                              {(p.soldPrice ?? 0).toLocaleString()} pts
                            </span>
                          </>
                        ) : (
                          <>
                            <span className="text-slate-400">Base Price</span>
                            <span className="text-amber-400 font-bold">
                              {(p.basePrice || 1000).toLocaleString()} pts
                            </span>
                          </>
                        )}
                      </div>
                    </div>
                  );
                })}
              </div>
            )}
          </div>
        )}
      </main>

      {/* Footer */}
      <footer className={`mt-auto px-4 py-3 text-center text-xs font-mono ${
        isDark
          ? 'border-t border-slate-800 bg-slate-950/80 text-slate-400'
          : 'border-t border-violet-200 bg-white/80 text-indigo-500'
      }`}>
        <div>Captain & Vice-Captain Auction View • Read-Only Live Sync Active ({teams.length} Teams)</div>
      </footer>
    </div>
  );
};
