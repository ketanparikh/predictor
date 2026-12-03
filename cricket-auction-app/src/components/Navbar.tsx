import React from 'react';
import { useAuction } from '../context/AuctionContext';
import { ActiveNavTab } from '../types/auction';
import { Tv, QrCode, Menu, Award, Trophy, Radio, Eye, Crown, ArrowLeft } from 'lucide-react';
import { AUCTION_CATEGORY_META } from '../types/auction';
import { ThemeToggle } from './ThemeToggle';
import { useTheme } from '../context/ThemeContext';

interface NavbarProps {
  currentTab: ActiveNavTab;
  onSelectTab: (tab: ActiveNavTab) => void;
  onOpenProjector: () => void;
  onOpenQRCode: () => void;
  onToggleMobileMenu: () => void;
  onBackToSelection?: () => void;
}

export const Navbar: React.FC<NavbarProps> = ({
  onSelectTab,
  onOpenProjector,
  onOpenQRCode,
  onToggleMobileMenu,
  onBackToSelection,
}) => {

  const { tournament, currentPlayer, players, teams, category } = useAuction();
  const categoryMeta = AUCTION_CATEGORY_META[category];
  const { isDark } = useTheme();

  return (
    <header className={isDark
      ? 'sticky top-0 z-40 w-full bg-slate-950/80 backdrop-blur-xl border-b border-slate-800/80 px-3 sm:px-4 lg:px-6 py-2.5 sm:py-3 flex flex-wrap items-center justify-between gap-2'
      : 'auction-chrome sticky top-0 z-40 w-full bg-gradient-to-r from-blue-600 via-indigo-600 to-fuchsia-600 px-3 sm:px-4 lg:px-6 py-2.5 sm:py-3 flex flex-wrap items-center justify-between gap-2 shadow-lg shadow-fuchsia-500/20'
    }>
      {/* Left: Branding & Mobile Menu */}
      <div className="flex items-center gap-2 sm:gap-3 min-w-0">
        <button
          onClick={onToggleMobileMenu}
          className="lg:hidden p-2 rounded-lg bg-white/10 border border-white/20 text-white/80 hover:text-white"
        >
          <Menu className="w-5 h-5" />
        </button>

        {onBackToSelection && (
          <button
            onClick={onBackToSelection}
            title="Return to Main Auction Selection"
            className="px-2.5 py-1.5 rounded-lg border border-white/25 bg-white/10 hover:bg-white/20 text-white transition-all flex items-center gap-1 text-xs font-bold cursor-pointer"
          >
            <ArrowLeft className="w-3.5 h-3.5" />
            <span className="hidden sm:inline">Auctions</span>
          </button>
        )}

        <div className="flex items-center gap-2.5">
          <div className="w-9 h-9 rounded-xl bg-gradient-to-tr from-violet-400 to-pink-400 flex items-center justify-center text-white font-black shadow-lg shadow-violet-900/30">
            <Trophy className="w-5 h-5" />
          </div>
          <div>
            <div className="flex items-center gap-2">
              <h1 className="font-extrabold text-white text-sm sm:text-base tracking-tight truncate max-w-[140px] sm:max-w-xs md:max-w-md">
                {tournament.name}
              </h1>
              <span className={`inline-flex items-center px-2 py-0.5 rounded-full text-[10px] font-mono font-black uppercase border ${
                category === 'MEN'
                  ? 'bg-amber-500/20 text-amber-300 border-amber-400/40'
                  : category === 'WOMEN'
                  ? 'bg-fuchsia-500/25 text-fuchsia-200 border-fuchsia-400/50'
                  : 'bg-sky-500/25 text-sky-200 border-sky-400/50'
              }`}>
                {categoryMeta.label}
              </span>
            </div>
            <div className={`text-[11px] truncate max-w-[250px] hidden md:block ${isDark ? 'text-slate-400' : 'text-indigo-100'}`}>
              {tournament.organizer} • {teams.length} Teams Auction Studio
            </div>
          </div>
        </div>
      </div>

      {/* Center: Live Auction Block Status Indicator */}
      <div className="hidden xl:flex items-center gap-2 px-3 py-1.5 rounded-full bg-white/10 border border-white/15 text-xs">
        {currentPlayer ? (
          <div className="flex items-center gap-2">
            <span className="relative flex h-2.5 w-2.5">
              <span className="animate-ping absolute inline-flex h-full w-full rounded-full bg-pink-300 opacity-75"></span>
              <span className="relative inline-flex rounded-full h-2.5 w-2.5 bg-pink-400"></span>
            </span>
            <span className="text-indigo-100 font-mono">ON BLOCK:</span>
            <span className="font-bold text-white">{currentPlayer.name}</span>
            <span className="text-indigo-200">({currentPlayer.role})</span>
          </div>
        ) : (
          <div className="flex items-center gap-2 text-indigo-100">
            <Radio className="w-3.5 h-3.5 text-indigo-200" />
            <span>Auction Standby • Select a player to begin</span>
          </div>
        )}
      </div>

      {/* Right: Quick Action Controls */}
      <div className="flex items-center gap-1.5 sm:gap-2 flex-wrap justify-end flex-shrink-0">
        {/* Player Pool Counter Pill */}
        <button
          onClick={() => onSelectTab('players')}
          title="View Tournament Players Database"
          className="px-2 sm:px-2.5 py-1.5 rounded-lg border border-white/20 bg-white/10 text-white hover:bg-white/20 transition-colors flex items-center gap-1.5 text-xs font-mono font-bold"
        >
          <Award className="w-3.5 h-3.5 text-amber-400" />
          <span>{players.length}<span className="hidden md:inline"> Players</span></span>
        </button>


        {/* Open Captain & VC View */}
        <button
          onClick={() => {
            const basePath = window.location.pathname.startsWith('/auction') ? '/auction/' : '/';
            window.open(`${window.location.origin}${basePath}?category=${category}#captain-view`, '_blank');
          }}
          title="Open Captain & Vice-Captain Auction View in new tab"
          className="px-3 py-1.5 rounded-lg border border-amber-400/40 bg-amber-500/15 hover:bg-amber-500/25 text-amber-200 transition-all flex items-center gap-1.5 text-xs font-semibold cursor-pointer"
        >
          <Crown className="w-4 h-4 text-amber-300" />
          <span className="hidden sm:inline">C & VC View</span>
        </button>

        {/* Open Spectator Window */}
        <button
          onClick={() => {
            const basePath = window.location.pathname.startsWith('/auction') ? '/auction/' : '/';
            window.open(`${window.location.origin}${basePath}?category=${category}#spectator`, '_blank');
          }}
          title="Open Spectator Window in new tab"
          className="px-3 py-1.5 rounded-lg border border-white/25 bg-white/10 hover:bg-white/20 text-white transition-all flex items-center gap-1.5 text-xs font-semibold cursor-pointer"
        >
          <Eye className="w-4 h-4 text-emerald-300" />
          <span className="hidden sm:inline">Spectator View</span>
        </button>

        {/* QR Code / Share Spectator */}
        <button
          onClick={onOpenQRCode}
          title="Share Spectator QR Code & Live Links"
          className="px-3 py-1.5 rounded-lg border border-white/25 bg-white/10 hover:bg-white/20 text-white transition-all flex items-center gap-1.5 text-xs font-semibold cursor-pointer"
        >
          <QrCode className="w-4 h-4 text-cyan-400" />
          <span className="hidden sm:inline">Spectator QR</span>
        </button>

        <ThemeToggle compact />

        {/* Projector Mode Launch */}
        <button
          onClick={onOpenProjector}
          title="Launch Projector / TV Big Screen Mode"
          className={isDark
            ? 'px-3 py-2 rounded-lg bg-gradient-to-r from-amber-500 to-amber-600 hover:from-amber-400 hover:to-amber-500 text-slate-950 font-bold text-xs transition-all shadow-md shadow-amber-500/20 flex items-center gap-1.5'
            : 'px-3 py-2 rounded-lg bg-white text-indigo-700 hover:bg-violet-50 font-bold text-xs transition-all shadow-sm flex items-center gap-1.5'
          }
        >
          <Tv className="w-4 h-4" />
          <span className="hidden sm:inline">Projector View</span>
        </button>
      </div>
    </header>
  );
};
