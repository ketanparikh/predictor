import React from 'react';
import { Moon, Sun } from 'lucide-react';
import { useTheme } from '../context/ThemeContext';

export const ThemeToggle: React.FC<{ compact?: boolean }> = ({ compact = false }) => {
  const { isDark, toggleTheme } = useTheme();

  return (
    <button
      type="button"
      onClick={toggleTheme}
      title={isDark ? 'Switch to light theme' : 'Switch to dark theme'}
      className={
        compact
          ? isDark
            ? 'p-2 rounded-xl border border-amber-500/40 bg-slate-900 text-amber-300 hover:bg-slate-800 transition-colors'
            : 'p-2 rounded-xl border border-white/20 bg-white/10 text-white hover:bg-white/20 transition-colors'
          : `px-2.5 py-1.5 rounded-lg border text-xs font-bold flex items-center gap-1.5 transition-colors ${
              isDark
                ? 'border-slate-700 bg-slate-900 text-amber-300 hover:bg-slate-800'
                : 'border-white/20 bg-white/10 text-white hover:bg-white/20'
            }`
      }
    >
      {isDark ? <Sun className="w-4 h-4" /> : <Moon className="w-4 h-4" />}
      {!compact && <span className="hidden sm:inline">{isDark ? 'Light' : 'Dark'}</span>}
    </button>
  );
};
