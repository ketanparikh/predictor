import React, { useState, useEffect, useMemo, useRef } from 'react';
import { useAuction } from '../context/AuctionContext';
import { playerBelongsToAuctionCategory } from '../utils/jcpl4Registrations';
import { AuctionCategory, PlayerRole } from '../types/auction';
import { useTheme } from '../context/ThemeContext';
import { ThemeToggle } from '../components/ThemeToggle';
import { RoleBadge } from '../components/RoleBadge';
import { PlayerPhoto } from '../components/PlayerPhoto';
import {
  Trophy,
  Shield,
  Users,
  Eye,
  Maximize2,
  Minimize2,
  Crown,
  Zap,
  Flame,
  Award,
  Radio,
  CheckCircle2,
} from 'lucide-react';

type SpectatorSection = 'teams' | 'players_sold' | 'purse_ranking';

const SPECTATOR_AUCTIONS: { id: AuctionCategory; label: string }[] = [
  { id: 'MEN', label: "Men's" },
  { id: 'WOMEN', label: "Women's" },
  { id: 'KIDS', label: 'Boys' },
];

export const SpectatorView: React.FC<{
  onSelectCategory?: (category: AuctionCategory) => void;
}> = ({ onSelectCategory }) => {
  const {
    category,
    tournament,
    currentPlayer,
    teams,
    players,
    isLoaded,
    getOrderedUpcomingPlayers,
  } = useAuction();
  const categoryTitle =
    category === 'MEN'
      ? "MEN'S"
      : category === 'WOMEN'
      ? "WOMEN'S"
      : 'BOYS';
  const { isDark } = useTheme();

  const [activeTab, setActiveTab] = useState<SpectatorSection>('teams');
  const [isFullscreen, setIsFullscreen] = useState(false);
  const [selectedTeamFilter, setSelectedTeamFilter] = useState<string>('all');

  const auctionPlayers = useMemo(
    () => players.filter(p => playerBelongsToAuctionCategory(p, category)),
    [players, category]
  );
  const soldPlayers = useMemo(
    () => auctionPlayers.filter(p => Boolean(p.teamId) && (p.status === 'sold' || p.isCaptain || p.isViceCaptain)),
    [auctionPlayers]
  );
  const nextPlayer = useMemo(
    () => getOrderedUpcomingPlayers().find(p => playerBelongsToAuctionCategory(p, category)) || null,
    [getOrderedUpcomingPlayers, category]
  );
  const [soldNotice, setSoldNotice] = useState<{ playerId: string; playerName: string; teamName: string; role: PlayerRole; photo?: string } | null>(null);
  const knownSoldIds = useRef<Set<string> | null>(null);

  useEffect(() => {
    const soldNow = auctionPlayers.filter(p => Boolean(p.teamId) && (p.status === 'sold' || p.isCaptain || p.isViceCaptain));
    if (!isLoaded || players.length === 0) return;
    if (knownSoldIds.current === null) {
      knownSoldIds.current = new Set(soldNow.map(p => p.id));
      return;
    }
    const fresh = soldNow.filter(p => !knownSoldIds.current?.has(p.id));
    knownSoldIds.current = new Set(soldNow.map(p => p.id));
    if (fresh.length !== 1) {
      if (fresh.length === 0) {
        setSoldNotice(current => (current && !soldNow.some(p => p.id === current.playerId) ? null : current));
      }
      return;
    }
    const player = fresh[fresh.length - 1];
    const team = teams.find(t => t.id === player.teamId);
    setSoldNotice({
      playerId: player.id,
      playerName: player.name,
      teamName: team?.name || 'a franchise',
      role: player.role,
      photo: player.photo,
    });
  }, [auctionPlayers, players.length, teams, isLoaded]);

  useEffect(() => {
    if (currentPlayer) setSoldNotice(null);
  }, [currentPlayer]);

  // Dynamic Purse Ranking: sorted from highest remaining purse to lowest (no financial figures exposed)
  const purseRankedTeams = useMemo(() => {
    return [...teams].sort((a, b) => {
      if (category === 'MEN' && typeof a.purseRank === 'number' && typeof b.purseRank === 'number' && a.purseRank !== b.purseRank) {
        return a.purseRank - b.purseRank;
      }
      if (b.remainingBudget !== a.remainingBudget) {
        return b.remainingBudget - a.remainingBudget;
      }
      return a.name.localeCompare(b.name);
    });
  }, [teams, category]);

  // Helper to get all players belonging to a team (covers bidding, Direct Sell, Direct Add, Captain/VC)
  const getTeamPlayers = (teamId: string, squadIds: string[]) => {
    const seen = new Set<string>();
    return players.filter(p => {
      const belongs =
        squadIds.includes(p.id) ||
        (p.teamId === teamId && (p.status === 'sold' || p.isCaptain || p.isViceCaptain));
      if (!belongs || seen.has(p.id)) return false;
      seen.add(p.id);
      return true;
    });
  };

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

  const tabBtn = (active: boolean) =>
    `px-4 py-2 rounded-xl text-xs font-black transition-all flex items-center gap-2 cursor-pointer ${
      active
        ? isDark
          ? 'bg-gradient-to-r from-amber-500/15 to-yellow-500/10 text-amber-300 border border-amber-500/40 shadow-sm scale-105'
          : 'auction-chrome bg-gradient-to-r from-indigo-600 to-fuchsia-500 text-white shadow-lg shadow-fuchsia-500/30 scale-105'
        : isDark
          ? 'text-slate-400 hover:text-slate-200 hover:bg-slate-900/70'
          : 'text-indigo-600 hover:text-fuchsia-600 hover:bg-violet-50'
    }`;

  return (
    <div className={`min-h-screen flex flex-col font-sans overflow-x-hidden ${isDark ? 'text-slate-100 selection:bg-amber-500/30' : 'text-indigo-950 selection:bg-fuchsia-200 selection:text-indigo-950'}`}>
      {/* Top Live Broadcast Bar & Live Status Ticker (Points-Free) */}
      <div className={isDark
        ? 'bg-amber-500 text-slate-950 text-xs font-black px-4 py-1.5 flex items-center justify-between shadow-md overflow-hidden'
        : 'auction-chrome bg-gradient-to-r from-blue-600 via-violet-600 to-pink-500 text-white text-xs font-black px-4 py-1.5 flex items-center justify-between shadow-md overflow-hidden'
      }>
        <div className="flex items-center gap-2 flex-shrink-0">
          <span className={`w-2 h-2 rounded-full animate-ping ${isDark ? 'bg-slate-950' : 'bg-white'}`}></span>
          <span className="tracking-widest uppercase font-mono text-[11px]">OFFICIAL LIVE MATCH CENTRE</span>
        </div>

        <div className="truncate mx-4 text-center font-mono text-[11px] hidden sm:block">
          {currentPlayer ? (
            <span>
              🔴 ON THE BLOCK: <span className="underline">{currentPlayer.name}</span> ({currentPlayer.role})
            </span>
          ) : soldNotice ? (
            <span>
              SOLD: <span className="underline">{soldNotice.playerName}</span> • SOLD TO {soldNotice.teamName}
            </span>
          ) : nextPlayer ? (
            <span>
              NEXT ON THE BLOCK: <span className="underline">{nextPlayer.name}</span> ({nextPlayer.role}) • {soldPlayers.length}/{auctionPlayers.length} PLAYERS SOLD
            </span>
          ) : (
            <span>
              STANDBY FOR NEXT LOT • {soldPlayers.length}/{auctionPlayers.length} PLAYERS SOLD • {teams.length} FRANCHISE TEAMS COMPETING
            </span>
          )}
        </div>

        <div className="flex items-center gap-1.5 font-mono text-[11px] flex-shrink-0">
          <Flame className={`w-3.5 h-3.5 ${isDark ? 'fill-slate-950' : 'fill-white'}`} />
          <span>SEASON 2026</span>
        </div>
      </div>

      {/* Main Broadcast Header */}
      <header className={isDark
        ? 'sticky top-0 z-40 bg-slate-950/90 backdrop-blur-xl border-b border-slate-800 px-3 sm:px-6 py-2.5 sm:py-3 flex flex-wrap items-center justify-between gap-2'
        : 'auction-chrome sticky top-0 z-40 bg-gradient-to-r from-blue-600 via-indigo-600 to-fuchsia-600 px-3 sm:px-6 py-2.5 sm:py-3 flex flex-wrap items-center justify-between gap-2 shadow-lg shadow-fuchsia-500/20'
      }>
        <div className="flex items-center gap-3 min-w-0">
          <div className="w-9 h-9 sm:w-10 sm:h-10 rounded-2xl bg-gradient-to-br from-violet-300 to-pink-400 flex items-center justify-center text-white font-black shadow-lg shadow-pink-500/30 flex-shrink-0">
            <Trophy className="w-5 h-5" />
          </div>
          <div className="min-w-0">
            <h1 className="font-black text-white text-base sm:text-lg leading-tight truncate tracking-tight">
              {category === 'KIDS' ? "JCPL 4 — Boys' Auction" : tournament.name}
            </h1>
            <div className={`text-[11px] font-mono flex items-center gap-2 mt-0.5 ${isDark ? 'text-slate-400' : 'text-indigo-100'}`}>
              <span className="flex items-center gap-1 text-emerald-200 font-bold">
                <span className="w-2 h-2 rounded-full bg-emerald-300 animate-pulse"></span>
                <span>LIVE FEED</span>
              </span>
              <span>•</span>
              <span className="truncate">{teams.length} Franchises</span>
              <span>•</span>
              <span className="truncate">{tournament.venue || 'Auction Arena'}</span>
            </div>
          </div>
        </div>

        {/* View-Only Badge & Fullscreen Action */}
        <div className="flex items-center gap-2 flex-shrink-0">
          <div className="hidden md:flex items-center gap-1.5 px-3 py-1 rounded-full bg-white/15 border border-white/25 text-white font-mono font-bold text-xs shadow-sm">
            <Zap className="w-3 h-3 text-emerald-200" />
            <span>REAL-TIME SYNC</span>
          </div>

          <div className="flex items-center gap-1.5 px-2.5 sm:px-3 py-1 rounded-full bg-white/15 border border-white/25 text-white font-mono text-xs">
            <Eye className="w-3.5 h-3.5 text-pink-200 flex-shrink-0" />
            <span className="font-bold hidden sm:inline">{categoryTitle}</span>
            <span className="font-bold sm:hidden">{category}</span>
          </div>

          <ThemeToggle compact />

          <button
            onClick={toggleFullscreen}
            title={isFullscreen ? 'Exit Fullscreen' : 'Enter Fullscreen'}
            className="p-2 rounded-xl bg-white/15 hover:bg-white/25 border border-white/20 text-white transition-all cursor-pointer shadow"
          >
            {isFullscreen ? <Minimize2 className="w-4 h-4" /> : <Maximize2 className="w-4 h-4" />}
          </button>
        </div>
      </header>

      <div className={`px-4 sm:px-6 py-2.5 flex items-center gap-2 overflow-x-auto no-scrollbar ${
        isDark ? 'bg-slate-950 border-b border-slate-800' : 'bg-indigo-50 border-b border-violet-200'
      }`}>
        <span className={`text-[11px] font-black uppercase tracking-wider flex-shrink-0 ${isDark ? 'text-slate-400' : 'text-indigo-700'}`}>
          Auction
        </span>
        {SPECTATOR_AUCTIONS.map((item) => {
          const selected = category === item.id;
          return (
            <button
              key={item.id}
              type="button"
              onClick={() => {
                if (!selected) onSelectCategory?.(item.id);
              }}
              className={`px-4 py-2 rounded-xl text-xs font-black transition-all cursor-pointer flex-shrink-0 ${
                selected
                  ? isDark
                    ? 'bg-amber-500 text-slate-950 shadow'
                    : 'bg-indigo-600 text-white shadow'
                  : isDark
                    ? 'bg-slate-900 text-slate-300 border border-slate-700 hover:text-white'
                    : 'bg-white text-indigo-700 border border-violet-200 hover:border-indigo-400'
              }`}
            >
              {item.label}
            </button>
          );
        })}
      </div>

      {/* Broadcast Navigation Sub-bar: 3 Main Sections */}
      <div className={`backdrop-blur-md px-4 sm:px-6 py-2.5 flex items-center justify-between gap-3 overflow-x-auto no-scrollbar ${
        isDark ? 'bg-slate-950/80 border-b border-slate-800' : 'bg-white/80 border-b border-violet-200'
      }`}>
        <div className="flex items-center gap-2 flex-shrink-0">
          <button
            onClick={() => setActiveTab('teams')}
            className={tabBtn(activeTab === 'teams')}
          >
            <Shield className="w-3.5 h-3.5" />
            <span>Teams ({teams.length})</span>
          </button>

          <button
            onClick={() => setActiveTab('players_sold')}
            className={tabBtn(activeTab === 'players_sold')}
          >
            <Users className="w-3.5 h-3.5" />
            <span>Players Sold ({soldPlayers.length})</span>
          </button>

          <button
            onClick={() => setActiveTab('purse_ranking')}
            className={tabBtn(activeTab === 'purse_ranking')}
          >
            <Award className="w-3.5 h-3.5" />
            <span>Purse Ranking</span>
          </button>
        </div>

        <div className="hidden lg:flex items-center gap-4 text-xs font-mono text-slate-400">
          <div>
            Pool Sold: <span className="text-amber-400 font-bold">{soldPlayers.length}</span> / {auctionPlayers.length}
          </div>
          {(currentPlayer || nextPlayer) && (
            <>
              <div>•</div>
              <div className="flex items-center gap-1.5 text-amber-400 font-bold">
                <Radio className="w-3.5 h-3.5 animate-pulse" />
                <span>{currentPlayer ? `Live: ${currentPlayer.name}` : soldNotice ? `Sold to ${soldNotice.teamName}` : `Next: ${nextPlayer?.name}`}</span>
              </div>
            </>
          )}
        </div>
      </div>

      {/* Main Content Area */}
      <main className="flex-1 p-4 sm:p-6 lg:p-8 max-w-7xl w-full mx-auto space-y-6">
        {(currentPlayer || soldNotice || nextPlayer) && (
          <div className={`p-4 sm:p-5 rounded-3xl border-2 shadow-[0_0_30px_rgba(245,158,11,0.15)] relative overflow-hidden ${
            soldNotice && !currentPlayer
              ? 'bg-emerald-950/95 border-emerald-400/70'
              : 'bg-slate-900/95 border-amber-500/50'
          }`}>
            {soldNotice && !currentPlayer ? (
              <div className="flex items-center gap-4 min-w-0">
                <PlayerPhoto
                  src={soldNotice.photo}
                  name={soldNotice.playerName}
                  className="w-16 h-16 rounded-2xl bg-emerald-900 border-2 border-emerald-300/70 text-xl text-emerald-100 flex-shrink-0"
                />
                <div className="min-w-0">
                  <div className="flex items-center gap-2 flex-wrap">
                    <span className="px-2 py-0.5 rounded-full bg-emerald-400 text-emerald-950 font-mono font-black text-[10px] tracking-wider uppercase">
                      Sold
                    </span>
                    <RoleBadge role={soldNotice.role} size="sm" />
                  </div>
                  <h2 className="text-xl sm:text-2xl font-black text-white truncate mt-1">
                    {soldNotice.playerName}
                  </h2>
                  <p className="text-sm sm:text-base font-black text-emerald-300 mt-0.5">
                    Sold to {soldNotice.teamName}
                  </p>
                </div>
              </div>
            ) : (
              <div className="flex items-center gap-4 min-w-0">
                <PlayerPhoto
                  src={(currentPlayer || nextPlayer)?.photo}
                  name={(currentPlayer || nextPlayer)?.name || ''}
                  className="w-16 h-16 rounded-2xl bg-slate-800 border-2 border-amber-400/60 text-xl text-slate-200 flex-shrink-0"
                />
                <div className="min-w-0">
                  <div className="flex items-center gap-2 flex-wrap">
                    <span className={`px-2 py-0.5 rounded-full font-mono font-black text-[10px] tracking-wider uppercase flex items-center gap-1 ${
                      currentPlayer
                        ? 'bg-rose-500/20 border border-rose-500/40 text-rose-300 animate-pulse'
                        : 'bg-amber-500/20 border border-amber-500/40 text-amber-300'
                    }`}>
                      {currentPlayer && <span className="w-1.5 h-1.5 rounded-full bg-rose-400"></span>}
                      {currentPlayer ? 'ON THE BLOCK' : 'NEXT ON THE BLOCK'}
                    </span>
                    <RoleBadge role={(currentPlayer || nextPlayer)!.role} size="sm" />
                  </div>
                  <h2 className="text-xl sm:text-2xl font-black text-white truncate mt-1">
                    {(currentPlayer || nextPlayer)?.name}
                  </h2>
                </div>
              </div>
            )}
          </div>
        )}

        {/* SECTION 1: TEAMS */}
        {activeTab === 'teams' && (
          <div className="space-y-5">
            <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-2">
              <div>
                <h2 className="text-lg font-black text-white flex items-center gap-2">
                  <Shield className="w-5 h-5 text-amber-400" />
                  <span>Participating Franchises ({teams.length})</span>
                </h2>
                <p className="text-xs text-slate-400 mt-0.5">
                  All competing JCPL 4 teams, leadership, and current squad composition
                </p>
              </div>
            </div>

            <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-5">
              {teams.map(team => {
                const squadPlayers = getTeamPlayers(team.id, team.squad);
                const batsmen = squadPlayers.filter(p => p.role === 'Batsman').length;
                const bowlers = squadPlayers.filter(p => p.role === 'Bowler').length;
                const wk = squadPlayers.filter(p => p.role === 'Wicketkeeper').length;

                return (
                  <div
                    key={team.id}
                    style={{ borderTopColor: team.color || '#eab308' }}
                    className="rounded-3xl bg-slate-900/90 border border-slate-800 border-t-4 p-5 flex flex-col justify-between hover:border-slate-700 transition-all shadow-xl space-y-4"
                  >
                    <div className="space-y-4">
                      {/* Franchise Card Header */}
                      <div className="flex flex-col gap-2 sm:flex-row sm:items-start sm:justify-between sm:gap-3">
                        <div className="flex items-start gap-3 min-w-0">
                          <span className="text-3xl p-2.5 rounded-2xl bg-slate-950 border border-slate-800 shadow-inner flex-shrink-0">
                            {team.logo}
                          </span>
                          <div className="min-w-0">
                            <div className="flex items-center gap-1.5 flex-wrap">
                              <h3 className="font-black text-white text-base leading-tight break-words">{team.name}</h3>
                              <span className="text-amber-400 font-mono text-[10px] font-bold px-1.5 py-0.5 rounded bg-amber-500/10 border border-amber-500/20 flex-shrink-0">
                                {team.shortName}
                              </span>
                            </div>
                            <div className="text-xs text-amber-300 font-medium flex items-start gap-1 mt-1">
                              <Crown className="w-3.5 h-3.5 text-amber-400 flex-shrink-0 mt-0.5" />
                              <span className="break-words">Captain: {team.captain || 'TBD'}</span>
                            </div>
                          </div>
                        </div>

                        <span className="self-start px-2.5 py-1 rounded-xl bg-slate-950 border border-slate-800 text-xs font-mono font-bold text-slate-300 flex-shrink-0">
                          {squadPlayers.length} Players
                        </span>
                      </div>

                      {/* Role Distribution Pills */}
                      <div className="grid grid-cols-3 gap-2 text-center text-xs font-mono">
                        <div className="p-2 rounded-xl bg-slate-950 border border-slate-800">
                          <span className="text-[10px] text-slate-500 uppercase block">Batsmen</span>
                          <span className="font-bold text-rose-400 text-sm">{batsmen}</span>
                        </div>
                        <div className="p-2 rounded-xl bg-slate-950 border border-slate-800">
                          <span className="text-[10px] text-slate-500 uppercase block">Bowlers</span>
                          <span className="font-bold text-indigo-400 text-sm">{bowlers}</span>
                        </div>
                        <div className="p-2 rounded-xl bg-slate-950 border border-slate-800">
                          <span className="text-[10px] text-slate-500 uppercase block">WK</span>
                          <span className="font-bold text-amber-400 text-sm">{wk}</span>
                        </div>
                      </div>
                    </div>

                    <button
                      onClick={() => {
                        setSelectedTeamFilter(team.id);
                        setActiveTab('players_sold');
                      }}
                      className="w-full py-2 rounded-xl bg-slate-950 hover:bg-slate-800 border border-slate-800 text-xs font-bold text-slate-300 hover:text-amber-300 transition-colors cursor-pointer flex items-center justify-center gap-1.5"
                    >
                      <Users className="w-3.5 h-3.5" />
                      <span>View Sold Players ({squadPlayers.length})</span>
                    </button>
                  </div>
                );
              })}
            </div>
          </div>
        )}

        {/* SECTION 2: PLAYERS SOLD */}
        {activeTab === 'players_sold' && (
          <div className="space-y-5">
            <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-2">
              <div>
                <h2 className="text-lg font-black text-white flex items-center gap-2">
                  <CheckCircle2 className="w-5 h-5 text-emerald-400" />
                  <span>Players Sold by Franchise ({soldPlayers.length} Total)</span>
                </h2>
                <p className="text-xs text-slate-400 mt-0.5">
                  Only players allotted to a franchise (sold, captain, and vice-captain)
                </p>
              </div>
            </div>

            {/* Team Filter Buttons */}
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

            {/* Teams & Their Sold Players Grid */}
            <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-5">
              {teams
                .filter(t => selectedTeamFilter === 'all' || t.id === selectedTeamFilter)
                .map(team => {
                  const squadPlayers = getTeamPlayers(team.id, team.squad);

                  return (
                    <div
                      key={team.id}
                      style={{ borderTopColor: team.color || '#eab308' }}
                      className="rounded-3xl bg-slate-900/90 border border-slate-800 border-t-4 p-5 flex flex-col justify-between hover:border-slate-700 transition-all shadow-xl space-y-4"
                    >
                      <div className="space-y-3">
                        {/* Franchise Header */}
                        <div className="flex items-center justify-between gap-3">
                          <div className="flex items-center gap-3 min-w-0">
                            <span className="text-2xl p-2 rounded-2xl bg-slate-950 border border-slate-800 shadow-inner flex-shrink-0">
                              {team.logo}
                            </span>
                            <div className="min-w-0">
                              <div className="flex items-center gap-1.5">
                                <h3 className="font-black text-white text-base leading-tight truncate">{team.name}</h3>
                                <span className="text-amber-400 font-mono text-[10px] font-bold px-1.5 py-0.5 rounded bg-amber-500/10 border border-amber-500/20">
                                  {team.shortName}
                                </span>
                              </div>
                            </div>
                          </div>

                          <span className="px-2.5 py-1 rounded-xl bg-emerald-500/15 border border-emerald-500/30 text-xs font-mono font-bold text-emerald-300 flex-shrink-0">
                            {squadPlayers.length} Sold
                          </span>
                        </div>

                        {/* Acquired Players List (No Prices) */}
                        <div className="space-y-1.5 max-h-64 overflow-y-auto pr-1">
                          {squadPlayers.length === 0 ? (
                            <div className="text-center py-8 text-xs text-slate-500 font-mono border border-dashed border-slate-800 rounded-xl">
                              No players sold to this team yet.
                            </div>
                          ) : (
                            squadPlayers.map(p => (
                              <div
                                key={p.id}
                                className="p-2.5 rounded-xl bg-slate-950 border border-slate-800 flex items-center justify-between text-xs gap-2"
                              >
                                <div className="flex items-start gap-2 min-w-0">
                                  <span className="font-semibold text-white break-words">{p.name}</span>
                                  {p.isCaptain && <span title="Captain" className="text-[11px] flex-shrink-0">👑</span>}
                                  {p.isViceCaptain && <span title="Vice-Captain" className="text-[11px] flex-shrink-0">⭐</span>}
                                </div>
                                <div className="flex items-center gap-1.5 flex-shrink-0">
                                  <RoleBadge role={p.role} size="sm" />
                                </div>
                              </div>
                            ))
                          )}
                        </div>
                      </div>
                    </div>
                  );
                })}
            </div>
          </div>
        )}

        {/* SECTION 3: PURSE RANKING (Rankings Only — Strictly NO Numerical Purse Values) */}
        {activeTab === 'purse_ranking' && (
          <div className="p-6 sm:p-8 rounded-3xl bg-slate-900 border border-slate-800 shadow-2xl space-y-5">
            <div className="border-b border-slate-800 pb-4">
              <h2 className="text-base sm:text-lg font-black text-white uppercase font-mono tracking-wider flex items-center gap-2">
                <Award className="w-5 h-5 text-amber-400" />
                <span>Franchise Purse Ranking ({purseRankedTeams.length} Teams)</span>
              </h2>
              <p className="text-xs text-slate-400 mt-1">
                Live rankings ordered from highest remaining purse to lowest — updates automatically after every transaction
              </p>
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
                    className="p-4 rounded-2xl bg-slate-950 border border-slate-800 border-l-4 flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between transition-all hover:border-slate-700"
                  >
                    <div className="flex items-start gap-3 min-w-0">
                      <span className={`w-9 h-9 rounded-xl border font-mono font-black text-sm flex items-center justify-center flex-shrink-0 ${rankBadgeStyle}`}>
                        #{rank}
                      </span>
                      <span className="text-2xl sm:text-3xl flex-shrink-0 leading-none">{t.logo}</span>
                      <div className="min-w-0">
                        <div className="flex flex-wrap items-center gap-x-2 gap-y-1">
                          <span className="font-black text-white text-sm sm:text-base break-words">{t.name}</span>
                          <span className="text-[10px] font-mono font-bold text-amber-400 px-1.5 py-0.5 rounded bg-amber-500/10 border border-amber-500/20 flex-shrink-0">
                            {t.shortName}
                          </span>
                        </div>
                        <div className="text-[11px] text-slate-400 font-mono mt-0.5 break-words">
                          Captain: {t.captain || 'TBD'}
                        </div>
                      </div>
                    </div>

                    <div className="text-right font-mono flex-shrink-0 sm:pt-1">
                      <span className="px-2.5 py-1 rounded-xl bg-slate-900 border border-slate-800 text-xs font-bold text-slate-300">
                        {squadCount} Players
                      </span>
                    </div>
                  </div>
                );
              })}
            </div>
          </div>
        )}
      </main>

      {/* Broadcast Footer */}
      <footer className={`mt-auto px-4 py-3 text-center text-xs font-mono ${
        isDark
          ? 'border-t border-slate-800 bg-slate-950/80 text-slate-400'
          : 'border-t border-violet-200 bg-white/80 text-indigo-500'
      }`}>
        <div>Official Tournament Auction Broadcast Feed • Live Sync Active ({teams.length} Teams)</div>
      </footer>
    </div>
  );
};
