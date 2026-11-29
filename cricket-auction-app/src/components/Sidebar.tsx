import React from 'react';
import { ActiveNavTab } from '../types/auction';
import { useAuction } from '../context/AuctionContext';
import { useTheme } from '../context/ThemeContext';
import {
  LayoutDashboard,
  Gavel,
  Users,
  Shield,
  History,
  UserX,
  BarChart3,
  Bot,
  FileSpreadsheet,
  Settings,
  Trophy,
  X,
  ListOrdered,
  Crown,
  Star,
  Database,
} from 'lucide-react';

interface SidebarProps {
  currentTab: ActiveNavTab;
  onSelectTab: (tab: ActiveNavTab) => void;
  isMobileOpen: boolean;
  onCloseMobile: () => void;
}

export const Sidebar: React.FC<SidebarProps> = ({
  currentTab,
  onSelectTab,
  isMobileOpen,
  onCloseMobile,
}) => {
  const { players, teams, transactions, saveLogs } = useAuction();
  const { isDark } = useTheme();

  const totalPlayers = players.length;
  const soldPlayers = players.filter(p => p.status === 'sold').length;
  const unsoldPlayers = players.filter(p => p.status === 'unsold').length;
  const upcomingPlayers = players.filter(p => p.status === 'upcoming').length;

  const navItems: Array<{
    id: ActiveNavTab;
    label: string;
    icon: React.ComponentType<{ className?: string }>;
    badge?: string | number;
    badgeColor?: string;
  }> = [
    { id: 'dashboard', label: 'Dashboard', icon: LayoutDashboard },
    {
      id: 'live_auction',
      label: 'Live Auction',
      icon: Gavel,
      badge: upcomingPlayers > 0 ? `${upcomingPlayers} Left` : 'Done',
      badgeColor: upcomingPlayers > 0 ? 'bg-violet-100 text-violet-700 border-violet-200' : 'bg-slate-100 text-slate-500',
    },
    {
      id: 'auction_order',
      label: 'Auction Order',
      icon: ListOrdered,
      badge: 'Queue',
      badgeColor: 'bg-violet-100 text-violet-700 border-violet-200',
    },
    {
      id: 'captain_management',
      label: 'Captain Allocation',
      icon: Crown,
      badge: `${teams.filter(t => t.captain).length}/${teams.length}`,
      badgeColor: 'bg-amber-100 text-amber-800 border-amber-200',
    },
    {
      id: 'vice_captain_management',
      label: 'Vice-Captain Allocation',
      icon: Star,
      badge: `${teams.filter(t => t.viceCaptain).length}/${teams.length}`,
      badgeColor: 'bg-indigo-100 text-indigo-700 border-indigo-200',
    },
    {
      id: 'players',
      label: 'Players Database',
      icon: Users,
      badge: totalPlayers,
      badgeColor: 'bg-violet-100 text-violet-700',
    },
    {
      id: 'teams',
      label: `Teams (${teams.length})`,
      icon: Shield,
      badge: teams.length,
      badgeColor: 'bg-sky-100 text-sky-700 border-sky-200',
    },
    {
      id: 'history',
      label: 'Auction History',
      icon: History,
      badge: transactions.filter(t => !t.undone).length,
      badgeColor: 'bg-emerald-100 text-emerald-700 border-emerald-200',
    },
    {
      id: 'unsold',
      label: 'Unsold Pool',
      icon: UserX,
      badge: unsoldPlayers > 0 ? unsoldPlayers : undefined,
      badgeColor: 'bg-rose-100 text-rose-700 border-rose-200',
    },
    {
      id: 'save_logs',
      label: 'Save Data & Logs',
      icon: Database,
      badge: saveLogs.length > 0 ? `${saveLogs.length}` : undefined,
      badgeColor: 'bg-emerald-100 text-emerald-700 border-emerald-200',
    },
    { id: 'analytics', label: 'Analytics', icon: BarChart3 },
    { id: 'ai_assistant', label: 'AI Strategy Assistant', icon: Bot },
    { id: 'import_excel', label: 'Import Excel / CSV', icon: FileSpreadsheet },
    { id: 'settings', label: 'Admin Settings', icon: Settings },
    { id: 'complete', label: 'Final Result & Report', icon: Trophy },
  ];

  const handleSelect = (tab: ActiveNavTab) => {
    onSelectTab(tab);
    onCloseMobile();
  };

  return (
    <>
      {/* Mobile Backdrop */}
      {isMobileOpen && (
        <div
          onClick={onCloseMobile}
          className="fixed inset-0 z-40 bg-black/70 backdrop-blur-sm lg:hidden"
        />
      )}

      {/* Sidebar Container */}
      <aside
        className={`fixed top-0 bottom-0 left-0 z-50 w-64 backdrop-blur-xl flex flex-col transition-transform duration-300 ease-in-out lg:top-16 lg:z-30 lg:translate-x-0 ${
          isDark
            ? 'bg-slate-950/95 lg:bg-slate-950/80 border-r border-slate-800/80'
            : 'bg-white/90 lg:bg-white/90 border-r border-violet-200 shadow-sm'
        } ${isMobileOpen ? 'translate-x-0' : '-translate-x-full'}`}
      >
        {/* Sidebar Header (Mobile close) */}
        <div className={`p-4 flex items-center justify-between lg:hidden ${
          isDark ? 'border-b border-slate-800' : 'border-b border-violet-100'
        }`}>
          <div className="flex items-center gap-2">
            <Trophy className={`w-5 h-5 ${isDark ? 'text-amber-400' : 'text-indigo-600'}`} />
            <span className={`font-bold text-sm ${isDark ? 'text-white' : 'text-indigo-950'}`}>Navigation</span>
          </div>
          <button
            onClick={onCloseMobile}
            className={isDark
              ? 'p-1.5 rounded-lg text-slate-400 hover:text-white hover:bg-slate-800'
              : 'p-1.5 rounded-lg text-indigo-400 hover:text-indigo-700 hover:bg-violet-50'
            }
          >
            <X className="w-5 h-5" />
          </button>
        </div>

        {/* Quick Overview Pill on Top */}
        <div className="p-4 pt-5 pb-3">
          <div className={`p-3 rounded-xl text-xs ${
            isDark ? 'bg-slate-900 border border-slate-800' : 'bg-[#F5F3FF] border border-violet-100'
          }`}>
            <div className={`flex justify-between items-center mb-1.5 font-mono ${isDark ? 'text-slate-400' : 'text-indigo-400'}`}>
              <span>AUCTION PROGRESS</span>
              <span className={`font-bold ${isDark ? 'text-amber-300' : 'text-indigo-700'}`}>
                {totalPlayers > 0 ? Math.round((soldPlayers / totalPlayers) * 100) : 0}%
              </span>
            </div>
            <div className={`w-full h-2 rounded-full overflow-hidden flex ${isDark ? 'bg-slate-800' : 'bg-violet-100'}`}>
              <div
                style={{ width: `${totalPlayers > 0 ? (soldPlayers / totalPlayers) * 100 : 0}%` }}
                className="bg-emerald-500 h-full transition-all duration-500"
              />
              <div
                style={{ width: `${totalPlayers > 0 ? (unsoldPlayers / totalPlayers) * 100 : 0}%` }}
                className="bg-rose-400 h-full transition-all duration-500"
              />
            </div>
            <div className={`flex justify-between items-center text-[10px] mt-2 font-mono ${isDark ? 'text-slate-500' : 'text-indigo-400'}`}>
              <span className={isDark ? 'text-emerald-400' : 'text-emerald-600'}>● {soldPlayers} Sold</span>
              <span className="text-rose-500">● {unsoldPlayers} Unsold</span>
              <span className={isDark ? 'text-slate-400' : 'text-indigo-400'}>● {upcomingPlayers} Pool</span>
            </div>
          </div>
        </div>

        {/* Navigation Items List */}
        <nav className="flex-1 overflow-y-auto px-3 py-2 space-y-1">
          {navItems.map(item => {
            const Icon = item.icon;
            const isActive = currentTab === item.id;
            return (
              <button
                key={item.id}
                onClick={() => handleSelect(item.id)}
                className={`w-full flex items-center justify-between px-3.5 py-2.5 rounded-xl font-medium text-xs transition-all duration-150 ${
                  isActive
                    ? isDark
                      ? 'bg-gradient-to-r from-amber-500/15 to-yellow-500/10 text-amber-300 border border-amber-500/40 shadow-sm shadow-amber-500/10 font-semibold'
                      : 'auction-chrome bg-gradient-to-r from-indigo-600 to-fuchsia-500 text-white border border-transparent shadow-md shadow-fuchsia-500/25 font-semibold'
                    : isDark
                      ? 'text-slate-400 hover:text-slate-200 hover:bg-slate-900/70 border border-transparent'
                      : 'text-slate-500 hover:text-indigo-800 hover:bg-violet-50 border border-transparent'
                }`}
              >
                <div className="flex items-center gap-3">
                  <Icon className={`w-4 h-4 ${isActive ? (isDark ? 'text-amber-400' : 'text-white') : 'text-slate-400'}`} />
                  <span>{item.label}</span>
                </div>

                {item.badge !== undefined && (
                  <span
                    className={`px-2 py-0.5 rounded-full text-[10px] font-mono border ${
                      item.badgeColor || 'bg-slate-100 text-slate-500'
                    }`}
                  >
                    {item.badge}
                  </span>
                )}
              </button>
            );
          })}
        </nav>

        {/* Sidebar Footer */}
        <div className={`p-3 ${
          isDark ? 'border-t border-slate-800 bg-slate-950/80' : 'border-t border-violet-100 bg-[#F5F3FF]/80'
        }`}>
          <div className={`flex items-center justify-between text-[11px] px-1 ${isDark ? 'text-slate-500' : 'text-indigo-400'}`}>
            <span>JCPL 4 Auction Engine</span>
            <span className={`${isDark ? 'text-emerald-400' : 'text-emerald-600'} flex items-center gap-1 font-mono`}>
              <span className="w-1.5 h-1.5 rounded-full bg-emerald-500 animate-pulse"></span>
              Live
            </span>
          </div>
        </div>
      </aside>
    </>
  );
};
