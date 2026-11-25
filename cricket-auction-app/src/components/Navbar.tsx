import React from 'react';
import { useAuction } from '../context/AuctionContext';
import { ActiveNavTab } from '../types/auction';
import { Tv, QrCode, Menu, Award, Trophy, Radio } from 'lucide-react';
import { ThemeToggle } from './ThemeToggle';
import { useTheme } from '../context/ThemeContext';

interface NavbarProps {
  currentTab: ActiveNavTab;
  onSelectTab: (tab: ActiveNavTab) => void;
  onOpenProjector: () => void;
  onOpenQRCode: () => void;
  onToggleMobileMenu: () => void;
}

export const Navbar: React.FC<NavbarProps> = ({
  onSelectTab,
  onOpenProjector,
  onOpenQRCode,
  onToggleMobileMenu,
}) => {

  const { tournament, currentPlayer, players, teams } = useAuction();
  const { isDark } = useTheme();

  return (
    <header className={isDark
      ? 'sticky top-0 z-40 w-full bg-slate-950/80 backdrop-blur-xl border-b border-slate-800/80 px-4 lg:px-6 py-3 flex items-center justify-between'
      : 'auction-chrome sticky top-0 z-40 w-full bg-gradient-to-r from-blue-600 via-indigo-600 to-fuchsia-600 px-4 lg:px-6 py-3 flex items-center justify-between shadow-lg shadow-fuchsia-500/20'
    }>
      {/* Left: Branding & Mobile Menu */}
      <div className="flex items-center gap-3">
        <button
          onClick={onToggleMobileMenu}
          className="lg:hidden p-2 rounded-lg bg-white/10 border border-white/20 text-white/80 hover:text-white"
        >
          <Menu className="w-5 h-5" />
        </button>

        <div className="flex items-center gap-2.5">
          <div className="w-9 h-9 rounded-xl bg-gradient-to-tr from-violet-400 to-pink-400 flex items-center justify-center text-white font-black shadow-lg shadow-violet-900/30">
            <Trophy className="w-5 h-5" />
          </div>
          <div>
            <div className="flex items-center gap-2">
              <h1 className="font-extrabold text-white text-base tracking-tight truncate max-w-[200px] sm:max-w-xs md:max-w-md">
                {tournament.name}
              </h1>
              <span className="hidden sm:inline-flex items-center px-2 py-0.5 rounded-full text-[11px] font-semibold bg-white/15 text-white border border-white/25">
                {tournament.season}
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
      <div className="flex items-center gap-2">
        {/* Player Pool Counter Pill */}
        <button
          onClick={() => onSelectTab('players')}
          title="View Tournament Players Database"
          className="px-2.5 py-1.5 rounded-lg border border-white/20 bg-white/10 text-white hover:bg-white/20 transition-colors flex items-center gap-1.5 text-xs font-mono font-bold"
        >
          <Award className="w-3.5 h-3.5 text-amber-400" />
          <span>{players.length} Players</span>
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
          <span className="hidden xs:inline">Projector View</span>
        </button>
      </div>
    </header>
  );
};
