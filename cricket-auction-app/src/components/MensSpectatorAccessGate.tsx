import React, { useState } from 'react';
import { useAuction } from '../context/AuctionContext';
import { useTheme } from '../context/ThemeContext';
import { ThemeToggle } from './ThemeToggle';
import {
  Eye,
  Crown,
  Lock,
  ArrowLeft,
  ArrowRight,
  ShieldCheck,
  AlertCircle,
  Trophy,
  KeyRound,
  EyeOff,
} from 'lucide-react';

interface MensSpectatorAccessGateProps {
  initialMode: 'choose' | 'password';
  onEnterPublicSpectator: () => void;
  onUnlockCvc: () => void;
  onBackToSelection?: () => void;
}

export const MensSpectatorAccessGate: React.FC<MensSpectatorAccessGateProps> = ({
  initialMode,
  onEnterPublicSpectator,
  onUnlockCvc,
  onBackToSelection,
}) => {
  const { loginMensCvc, tournament } = useAuction();
  const { isDark } = useTheme();

  const [step, setStep] = useState<'choose' | 'password'>(initialMode);
  const [password, setPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [isSubmitting, setIsSubmitting] = useState(false);

  const handlePasswordSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    if (!password.trim()) {
      setError('Please enter the Captain & Vice-Captain access password.');
      return;
    }

    setIsSubmitting(true);
    const result = await loginMensCvc(password);
    setIsSubmitting(false);

    if (result.success) {
      setPassword('');
      onUnlockCvc();
    } else {
      setError(result.error || 'Incorrect password. Please try again.');
    }
  };

  return (
    <div className={`min-h-screen flex flex-col font-sans ${isDark ? 'bg-slate-950 text-slate-100' : 'auction-studio text-indigo-950'}`}>
      {/* Header */}
      <header className={isDark
        ? 'border-b border-slate-800/80 bg-slate-950/90 backdrop-blur-xl px-6 py-4 flex items-center justify-between'
        : 'auction-chrome bg-gradient-to-r from-blue-600 via-indigo-600 to-fuchsia-600 px-6 py-4 flex items-center justify-between shadow-lg'
      }>
        <div className="flex items-center gap-3">
          <div className="w-10 h-10 rounded-2xl bg-gradient-to-br from-amber-400 to-yellow-500 flex items-center justify-center text-slate-950 font-black shadow-lg shadow-amber-500/25">
            <Trophy className="w-5 h-5" />
          </div>
          <div>
            <h1 className="font-black text-white text-base sm:text-lg tracking-tight">
              {tournament.name} — Men&apos;s Auction Access
            </h1>
            <p className={`text-xs font-mono ${isDark ? 'text-slate-400' : 'text-indigo-100'}`}>
              Select your viewing window
            </p>
          </div>
        </div>

        <ThemeToggle compact />
      </header>

      {/* Main Content */}
      <main className="flex-1 flex items-center justify-center p-4 sm:p-6">
        {step === 'choose' ? (
          <div className="w-full max-w-3xl space-y-6">
            <div className="text-center space-y-2">
              <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-amber-500/15 border border-amber-500/30 text-amber-400 text-xs font-mono font-bold uppercase tracking-wider">
                <ShieldCheck className="w-3.5 h-3.5" />
                <span>Men&apos;s Spectator Access</span>
              </span>
              <h2 className={`text-2xl sm:text-3xl font-black tracking-tight ${isDark ? 'text-white' : 'text-indigo-950'}`}>
                Choose Men&apos;s Viewing Portal
              </h2>
              <p className={`text-xs sm:text-sm max-w-xl mx-auto ${isDark ? 'text-slate-400' : 'text-indigo-700/80'}`}>
                Public spectators can view teams, sold players, and rankings without a password. Captains &amp; Vice-Captains require authorization to view financial figures.
              </p>
            </div>

            <div className="grid grid-cols-1 md:grid-cols-2 gap-5">
              {/* OPTION 1 – SPECTATOR WINDOW */}
              <div className="rounded-3xl bg-slate-900 border-2 border-emerald-500/40 hover:border-emerald-400 p-6 flex flex-col justify-between shadow-2xl transition-all space-y-5">
                <div className="space-y-4">
                  <div className="flex items-center justify-between">
                    <div className="w-12 h-12 rounded-2xl bg-emerald-500/15 border border-emerald-500/30 flex items-center justify-center text-emerald-400">
                      <Eye className="w-6 h-6" />
                    </div>
                    <span className="px-2.5 py-1 rounded-full bg-emerald-500/15 border border-emerald-500/30 text-emerald-300 font-mono text-[10px] font-bold uppercase">
                      No Password Required
                    </span>
                  </div>

                  <div>
                    <div className="text-[11px] font-mono font-bold text-emerald-400 uppercase tracking-wider">
                      OPTION 1
                    </div>
                    <h3 className="text-xl font-black text-white mt-0.5">
                      SPECTATOR WINDOW
                    </h3>
                    <p className="text-xs text-slate-400 mt-1.5 leading-relaxed">
                      Public Men&apos;s Spectator Window showing participating teams, sold players, and purse rankings without numerical points or bid amounts.
                    </p>
                  </div>
                </div>

                <button
                  type="button"
                  onClick={onEnterPublicSpectator}
                  className="w-full py-3 px-4 rounded-2xl bg-gradient-to-r from-emerald-500 to-teal-500 hover:from-emerald-400 hover:to-teal-400 text-slate-950 font-black text-sm flex items-center justify-center gap-2 shadow-lg shadow-emerald-500/20 transition-all cursor-pointer active:scale-95"
                >
                  <span>Open Spectator Window</span>
                  <ArrowRight className="w-4 h-4" />
                </button>
              </div>

              {/* OPTION 2 – CAPTAIN & VICE-CAPTAIN WINDOW */}
              <div className="rounded-3xl bg-slate-900 border-2 border-amber-500/40 hover:border-amber-400 p-6 flex flex-col justify-between shadow-2xl transition-all space-y-5">
                <div className="space-y-4">
                  <div className="flex items-center justify-between">
                    <div className="w-12 h-12 rounded-2xl bg-amber-500/15 border border-amber-500/30 flex items-center justify-center text-amber-400">
                      <Crown className="w-6 h-6" />
                    </div>
                    <span className="px-2.5 py-1 rounded-full bg-amber-500/15 border border-amber-500/30 text-amber-300 font-mono text-[10px] font-bold uppercase flex items-center gap-1">
                      <Lock className="w-3 h-3" />
                      <span>Password Protected</span>
                    </span>
                  </div>

                  <div>
                    <div className="text-[11px] font-mono font-bold text-amber-400 uppercase tracking-wider">
                      OPTION 2
                    </div>
                    <h3 className="text-xl font-black text-white mt-0.5">
                      CAPTAIN &amp; VICE-CAPTAIN WINDOW
                    </h3>
                    <p className="text-xs text-slate-400 mt-1.5 leading-relaxed">
                      Authorized Men&apos;s C/VC portal with full team purse balances, live bidding feed with points, sold player prices, rankings, and read-only player database.
                    </p>
                  </div>
                </div>

                <button
                  type="button"
                  onClick={() => {
                    setError(null);
                    setStep('password');
                  }}
                  className="w-full py-3 px-4 rounded-2xl bg-gradient-to-r from-amber-500 to-yellow-400 hover:from-amber-400 hover:to-yellow-300 text-slate-950 font-black text-sm flex items-center justify-center gap-2 shadow-lg shadow-amber-500/20 transition-all cursor-pointer active:scale-95"
                >
                  <Lock className="w-4 h-4" />
                  <span>Unlock C/VC Window</span>
                </button>
              </div>
            </div>

            {onBackToSelection && (
              <div className="text-center pt-2">
                <button
                  type="button"
                  onClick={onBackToSelection}
                  className="text-xs font-mono text-slate-400 hover:text-amber-300 underline cursor-pointer"
                >
                  ← Return to Auction Selection
                </button>
              </div>
            )}
          </div>
        ) : (
          /* PASSWORD ENTRY SCREEN */
          <div className="w-full max-w-md rounded-3xl bg-slate-900 border-2 border-amber-500/40 p-6 sm:p-8 shadow-2xl space-y-6">
            <div className="text-center space-y-2">
              <div className="w-14 h-14 rounded-2xl bg-amber-500/15 border border-amber-500/40 text-amber-400 flex items-center justify-center mx-auto">
                <KeyRound className="w-7 h-7" />
              </div>
              <h2 className="text-xl font-black text-white">
                Men&apos;s C/VC Authentication
              </h2>
              <p className="text-xs text-slate-400">
                Enter the authorized Captain &amp; Vice-Captain password to unlock the Men&apos;s C/VC Auction View.
              </p>
            </div>

            <form onSubmit={handlePasswordSubmit} className="space-y-4">
              <div>
                <label className="block text-xs font-bold text-slate-300 mb-1.5">
                  Access Password
                </label>
                <div className="relative">
                  <Lock className="w-4 h-4 text-slate-500 absolute left-3.5 top-1/2 -translate-y-1/2" />
                  <input
                    type={showPassword ? 'text' : 'password'}
                    value={password}
                    onChange={e => {
                      setPassword(e.target.value);
                      if (error) setError(null);
                    }}
                    placeholder="Enter C/VC password..."
                    autoFocus
                    className="w-full pl-10 pr-10 py-3 rounded-xl bg-slate-950 border border-slate-700 text-sm text-white placeholder-slate-500 focus:outline-none focus:border-amber-500 font-mono"
                  />
                  <button
                    type="button"
                    onClick={() => setShowPassword(prev => !prev)}
                    className="absolute right-3 top-1/2 -translate-y-1/2 text-slate-400 hover:text-white cursor-pointer"
                    aria-label={showPassword ? 'Hide password' : 'Show password'}
                  >
                    {showPassword ? <EyeOff className="w-4 h-4" /> : <Eye className="w-4 h-4" />}
                  </button>
                </div>
              </div>

              {error && (
                <div className="p-3 rounded-xl bg-rose-500/15 border border-rose-500/40 text-rose-300 text-xs flex items-center gap-2">
                  <AlertCircle className="w-4 h-4 flex-shrink-0 text-rose-400" />
                  <span>{error}</span>
                </div>
              )}

              <div className="flex items-center gap-3 pt-1">
                <button
                  type="button"
                  onClick={() => {
                    setError(null);
                    setPassword('');
                    if (typeof window !== 'undefined') {
                      window.location.hash = 'spectator';
                    }
                    setStep('choose');
                  }}
                  className="px-4 py-3 rounded-xl bg-slate-800 hover:bg-slate-700 text-slate-300 font-bold text-xs flex items-center gap-1.5 transition-colors cursor-pointer"
                >
                  <ArrowLeft className="w-4 h-4" />
                  <span>Back</span>
                </button>

                <button
                  type="submit"
                  disabled={isSubmitting}
                  className="flex-1 py-3 px-4 rounded-xl bg-gradient-to-r from-amber-500 to-yellow-400 hover:from-amber-400 hover:to-yellow-300 text-slate-950 font-black text-sm flex items-center justify-center gap-2 shadow-lg shadow-amber-500/20 transition-all cursor-pointer disabled:opacity-60"
                >
                  <Lock className="w-4 h-4" />
                  <span>{isSubmitting ? 'Verifying...' : 'Enter / Unlock'}</span>
                </button>
              </div>
            </form>
          </div>
        )}
      </main>
    </div>
  );
};
