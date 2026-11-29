import React, { useState, useEffect } from 'react';
import { AuctionCategory, AUCTION_CATEGORY_META } from '../types/auction';
import { loadStoredState } from '../utils/storage';
import { useTheme } from '../context/ThemeContext';
import { ThemeToggle } from '../components/ThemeToggle';
import {
  Trophy,
  Users,
  Shield,
  ArrowRight,
  Crown,
  Sparkles,
  CheckCircle2,
  Clock,
  Radio,
  Layers,
} from 'lucide-react';

interface CategorySummary {
  playersCount: number;
  teamsCount: number;
  soldCount: number;
  status: 'Not Started' | 'Live' | 'Completed';
}

interface AuctionSelectionPageProps {
  onSelectCategory: (category: AuctionCategory) => void;
}

function computeLocalSummary(category: AuctionCategory): CategorySummary {
  const st = loadStoredState(category);
  const players = st.players || [];
  const teams = st.teams || [];
  const transactions = st.transactions || [];
  const soldCount = players.filter(p => p.status === 'sold').length;
  const upcomingCount = players.filter(p => p.status === 'upcoming').length;

  let status: 'Not Started' | 'Live' | 'Completed' = 'Not Started';
  if (st.currentPlayerId || transactions.length > 0 || soldCount > 0) {
    if (players.length > 0 && upcomingCount === 0 && !st.currentPlayerId) {
      status = 'Completed';
    } else {
      status = 'Live';
    }
  }
  return {
    playersCount: players.length,
    teamsCount: teams.length,
    soldCount,
    status,
  };
}

export const AuctionSelectionPage: React.FC<AuctionSelectionPageProps> = ({
  onSelectCategory,
}) => {
  const { isDark } = useTheme();
  const [summaries, setSummaries] = useState<Record<AuctionCategory, CategorySummary>>(() => ({
    MEN: computeLocalSummary('MEN'),
    WOMEN: computeLocalSummary('WOMEN'),
    KIDS: computeLocalSummary('KIDS'),
  }));

  useEffect(() => {
    let active = true;
    fetch('/api/categories-summary')
      .then(res => (res.ok ? res.json() : null))
      .then(data => {
        if (!active || !data) return;
        setSummaries(prev => ({
          MEN: data.MEN?.playersCount || data.MEN?.teamsCount ? data.MEN : prev.MEN,
          WOMEN: data.WOMEN?.playersCount || data.WOMEN?.teamsCount ? data.WOMEN : prev.WOMEN,
          KIDS: data.KIDS?.playersCount || data.KIDS?.teamsCount ? data.KIDS : prev.KIDS,
        }));
      })
      .catch(() => {});
    return () => {
      active = false;
    };
  }, []);

  const cards: Array<{
    category: AuctionCategory;
    accentGradient: string;
    borderAccent: string;
    badgeColor: string;
    buttonClass: string;
    icon: React.ReactNode;
  }> = [
    {
      category: 'MEN',
      accentGradient: 'from-amber-500/20 via-yellow-500/10 to-transparent',
      borderAccent: 'border-amber-500/40 hover:border-amber-400',
      badgeColor: 'bg-amber-500/15 text-amber-300 border-amber-500/40',
      buttonClass: 'bg-gradient-to-r from-amber-500 to-yellow-400 hover:from-amber-400 hover:to-yellow-300 text-slate-950 shadow-amber-500/25',
      icon: <Crown className="w-7 h-7 text-amber-400" />,
    },
    {
      category: 'WOMEN',
      accentGradient: 'from-fuchsia-500/20 via-pink-500/10 to-transparent',
      borderAccent: 'border-fuchsia-500/40 hover:border-fuchsia-400',
      badgeColor: 'bg-fuchsia-500/15 text-fuchsia-300 border-fuchsia-500/40',
      buttonClass: 'bg-gradient-to-r from-fuchsia-600 to-pink-500 hover:from-fuchsia-500 hover:to-pink-400 text-white shadow-fuchsia-500/25',
      icon: <Sparkles className="w-7 h-7 text-fuchsia-400" />,
    },
    {
      category: 'KIDS',
      accentGradient: 'from-sky-500/20 via-cyan-500/10 to-transparent',
      borderAccent: 'border-sky-500/40 hover:border-sky-400',
      badgeColor: 'bg-sky-500/15 text-sky-300 border-sky-500/40',
      buttonClass: 'bg-gradient-to-r from-sky-500 to-cyan-500 hover:from-sky-400 hover:to-cyan-400 text-slate-950 shadow-sky-500/25',
      icon: <Trophy className="w-7 h-7 text-sky-400" />,
    },
  ];

  const getStatusBadge = (status: CategorySummary['status']) => {
    if (status === 'Live') {
      return (
        <span className="px-2.5 py-1 rounded-full bg-emerald-500/20 border border-emerald-500/40 text-emerald-300 font-mono text-[11px] font-black flex items-center gap-1.5">
          <Radio className="w-3 h-3 animate-pulse text-emerald-400" />
          <span>Live</span>
        </span>
      );
    }
    if (status === 'Completed') {
      return (
        <span className="px-2.5 py-1 rounded-full bg-purple-500/20 border border-purple-500/40 text-purple-300 font-mono text-[11px] font-black flex items-center gap-1.5">
          <CheckCircle2 className="w-3 h-3 text-purple-400" />
          <span>Completed</span>
        </span>
      );
    }
    return (
      <span className="px-2.5 py-1 rounded-full bg-slate-800 border border-slate-700 text-slate-300 font-mono text-[11px] font-bold flex items-center gap-1.5">
        <Clock className="w-3 h-3 text-slate-400" />
        <span>Not Started</span>
      </span>
    );
  };

  return (
    <div className={`min-h-screen flex flex-col font-sans ${isDark ? 'bg-slate-950 text-slate-100' : 'auction-studio text-indigo-950'}`}>
      {/* Top Header */}
      <header className={isDark
        ? 'border-b border-slate-800/80 bg-slate-950/90 backdrop-blur-xl px-6 py-4 flex items-center justify-between'
        : 'auction-chrome bg-gradient-to-r from-blue-600 via-indigo-600 to-fuchsia-600 px-6 py-4 flex items-center justify-between shadow-lg'
      }>
        <div className="flex items-center gap-3">
          <div className="w-10 h-10 rounded-2xl bg-gradient-to-br from-amber-400 to-yellow-500 flex items-center justify-center text-slate-950 font-black shadow-lg shadow-amber-500/25">
            <Trophy className="w-5 h-5" />
          </div>
          <div>
            <h1 className="font-black text-white text-lg tracking-tight">JCPL 4 AUCTION CONTROL CENTRE</h1>
            <p className={`text-xs font-mono ${isDark ? 'text-slate-400' : 'text-indigo-100'}`}>
              Select an independent tournament auction environment
            </p>
          </div>
        </div>

        <ThemeToggle compact />
      </header>

      {/* Main Selection Grid */}
      <main className="flex-1 max-w-6xl w-full mx-auto px-4 sm:px-6 py-10 sm:py-14 flex flex-col justify-center space-y-8">
        <div className="text-center space-y-2 max-w-2xl mx-auto">
          <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full bg-amber-500/10 border border-amber-500/30 text-amber-400 text-xs font-mono font-bold uppercase tracking-wider">
            <Layers className="w-3.5 h-3.5" />
            <span>3 Independent Auction Environments</span>
          </div>
          <h2 className={`text-2xl sm:text-4xl font-black tracking-tight ${isDark ? 'text-white' : 'text-indigo-950'}`}>
            Choose Auction Category
          </h2>
          <p className={`text-sm ${isDark ? 'text-slate-400' : 'text-indigo-700/80'}`}>
            Each category maintains its own isolated player database, franchise teams, purses, live bidding session, spectator window, and auction logs.
          </p>
        </div>

        <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
          {cards.map(({ category, accentGradient, borderAccent, badgeColor, buttonClass, icon }) => {
            const meta = AUCTION_CATEGORY_META[category];
            const summary = summaries[category];

            return (
              <div
                key={category}
                className={`relative rounded-3xl bg-slate-900 border-2 ${borderAccent} p-6 flex flex-col justify-between shadow-2xl transition-all duration-200 hover:-translate-y-1 overflow-hidden`}
              >
                <div className={`absolute inset-0 bg-gradient-to-br ${accentGradient} pointer-events-none`} />

                <div className="relative z-10 space-y-5">
                  {/* Top Icon & Status */}
                  <div className="flex items-start justify-between gap-3">
                    <div className="w-14 h-14 rounded-2xl bg-slate-950 border border-slate-800 flex items-center justify-center shadow-inner">
                      {icon}
                    </div>
                    {getStatusBadge(summary.status)}
                  </div>

                  {/* Category Name & Description */}
                  <div>
                    <h3 className="text-xl font-black text-white uppercase tracking-tight">
                      {meta.label}
                    </h3>
                    <p className="text-xs text-slate-400 mt-1.5 leading-relaxed">
                      {meta.description}
                    </p>
                  </div>

                  {/* Stats Grid */}
                  <div className="grid grid-cols-2 gap-3 font-mono">
                    <div className="p-3 rounded-2xl bg-slate-950/90 border border-slate-800">
                      <div className="flex items-center gap-1.5 text-[10px] text-slate-400 uppercase font-bold">
                        <Users className="w-3.5 h-3.5 text-sky-400" />
                        <span>Players</span>
                      </div>
                      <div className="text-2xl font-black text-white mt-1">
                        {summary.playersCount}
                      </div>
                    </div>

                    <div className="p-3 rounded-2xl bg-slate-950/90 border border-slate-800">
                      <div className="flex items-center gap-1.5 text-[10px] text-slate-400 uppercase font-bold">
                        <Shield className="w-3.5 h-3.5 text-emerald-400" />
                        <span>Teams</span>
                      </div>
                      <div className="text-2xl font-black text-white mt-1">
                        {summary.teamsCount}
                      </div>
                    </div>
                  </div>

                  {/* Grading Indicator */}
                  <div className={`px-3 py-1.5 rounded-xl border text-[11px] font-mono font-bold text-center ${badgeColor}`}>
                    {meta.hasGrades ? 'Grades Enabled: A+, A, B, C' : 'No Player Grading System'}
                  </div>
                </div>

                {/* Open Auction Button */}
                <button
                  type="button"
                  onClick={() => onSelectCategory(category)}
                  className={`relative z-10 mt-6 w-full py-3 px-4 rounded-2xl font-black text-sm flex items-center justify-center gap-2 shadow-lg transition-all cursor-pointer active:scale-95 ${buttonClass}`}
                >
                  <span>Open {meta.shortLabel} Auction</span>
                  <ArrowRight className="w-4 h-4" />
                </button>
              </div>
            );
          })}
        </div>
      </main>
    </div>
  );
};
