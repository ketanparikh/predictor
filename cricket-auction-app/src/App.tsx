import React, { useState, useEffect } from 'react';
import { AuctionProvider, useAuction } from './context/AuctionContext';
import { ActiveNavTab, Player, AuctionCategory } from './types/auction';
import { AuctionSelectionPage } from './pages/AuctionSelectionPage';
import { ProjectorView } from './pages/ProjectorView';
import { SpectatorView } from './pages/SpectatorView';
import { CaptainViceCaptainView } from './pages/CaptainViceCaptainView';
import { MensSpectatorAccessGate } from './components/MensSpectatorAccessGate';
import { Dashboard } from './pages/Dashboard';
import { LiveAuction } from './pages/LiveAuction';
import { PlayersPage } from './pages/PlayersPage';
import { TeamsPage } from './pages/TeamsPage';
import { AuctionHistoryPage } from './pages/AuctionHistoryPage';
import { UnsoldPlayersPage } from './pages/UnsoldPlayersPage';
import { AnalyticsPage } from './pages/AnalyticsPage';
import { AIAssistantPage } from './pages/AIAssistantPage';
import { ExcelImportPage } from './pages/ExcelImportPage';
import { SettingsPage } from './pages/SettingsPage';
import { AuctionCompletePage } from './pages/AuctionCompletePage';
import { AuctionOrderPage } from './pages/AuctionOrderPage';
import { CaptainManagementPage } from './pages/CaptainManagementPage';
import { ViceCaptainManagementPage } from './pages/ViceCaptainManagementPage';
import { SaveLogsPage } from './pages/SaveLogsPage';
import { Navbar } from './components/Navbar';
import { Sidebar } from './components/Sidebar';
import { QRCodeModal } from './components/QRCodeModal';
import { useTheme } from './context/ThemeContext';

class AdminErrorBoundary extends React.Component<
  { children: React.ReactNode },
  { error: string | null }
> {
  state = { error: null as string | null };

  static getDerivedStateFromError(error: Error) {
    return { error: error.message || 'Auction studio failed to load' };
  }

  render() {
    if (this.state.error) {
      return (
        <div className="min-h-screen bg-[#F5F3FF] text-indigo-950 flex items-center justify-center p-8">
          <div className="max-w-md text-center space-y-3">
            <p className="font-mono text-violet-600 text-sm">Auction studio error</p>
            <p className="text-slate-600 text-sm">{this.state.error}</p>
            <button
              className="px-4 py-2 rounded-lg bg-indigo-600 text-white text-sm font-bold"
              onClick={() => window.location.reload()}
            >
              Reload
            </button>
          </div>
        </div>
      );
    }
    return this.props.children;
  }
}

<<<<<<< HEAD
interface AppContentProps {
  onBackToSelection?: () => void;
  spectatorCategoryChosen: boolean;
  onSelectSpectatorCategory: (category: AuctionCategory) => void;
  onResetSpectatorCategory: () => void;
  onSwitchCategory: (category: AuctionCategory) => void;
}

const AppContent: React.FC<AppContentProps> = ({
  onBackToSelection,
  spectatorCategoryChosen,
  onSelectSpectatorCategory,
  onResetSpectatorCategory,
  onSwitchCategory,
}) => {
  const { startAuctionForPlayer, category, isCvcAuthenticated, isCvcAuthLoading } = useAuction();
  const { isDark } = useTheme();
=======
if (typeof window !== 'undefined') {
  try {
    sessionStorage.removeItem('jcpl_public_spectator');
  } catch {}
}

const AppContent: React.FC<{
  onBackToSelection?: () => void;
  onSelectCategory?: (category: AuctionCategory) => void;
}> = ({ onBackToSelection, onSelectCategory }) => {
  const { startAuctionForPlayer, category, isCvcAuthenticated, isCvcAuthLoading } = useAuction();
  const { isDark } = useTheme();
  const [publicSpectatorChosen, setPublicSpectatorChosen] = useState(() => {
    try {
      return sessionStorage.getItem('jcpl_public_spectator') === '1';
    } catch {
      return false;
    }
  });
  const choosePublicSpectator = () => {
    try {
      sessionStorage.setItem('jcpl_public_spectator', '1');
    } catch {}
    setPublicSpectatorChosen(true);
  };
  const openCaptainsView = () => {
    window.location.hash = 'captain-view';
    setViewMode('captain-view');
  };
  const openSpectatorView = () => {
    choosePublicSpectator();
    window.location.hash = 'spectator';
    setViewMode('spectator');
  };
>>>>>>> c5c0e6bb0d3629ed78309fee981f7832fe6cb64e
  const shellClass = isDark
    ? 'auction-dark min-h-screen bg-slate-950 text-slate-100'
    : 'auction-studio min-h-screen text-indigo-950';

  const [currentTab, setCurrentTab] = useState<ActiveNavTab>(() => {
    if (typeof window !== 'undefined') {
      const hash = window.location.hash.toLowerCase();
      if (hash === '#admin' || hash === '#auction' || hash === '#live_auction') {
        return 'live_auction';
      }
    }
    return 'live_auction';
  });
  const [viewMode, setViewMode] = useState<'admin' | 'projector' | 'spectator' | 'captain-view'>(() => {
    if (typeof window !== 'undefined') {
      const hash = window.location.hash.toLowerCase();
      if (hash === '#spectator') return 'spectator';
      if (hash === '#projector') return 'projector';
      if (hash === '#captain-view') return 'captain-view';
      const isRemoteTunnel = window.location.hostname.includes('trycloudflare.com');
      if (isRemoteTunnel && hash !== '#admin') return 'spectator';
    }
    return 'admin';
  });
  const [isQRCodeModalOpen, setIsQRCodeModalOpen] = useState(false);
  const [isMobileSidebarOpen, setIsMobileSidebarOpen] = useState(false);

  useEffect(() => {
    const handleHashChange = () => {
      const hash = window.location.hash.toLowerCase();
      const isRemoteTunnel = typeof window !== 'undefined' && window.location.hostname.includes('trycloudflare.com');

      if (hash === '#projector') {
        setViewMode('projector');
      } else if (hash === '#captain-view') {
        setViewMode('captain-view');
      } else if (hash === '#spectator' || (isRemoteTunnel && hash !== '#admin')) {
        setViewMode('spectator');
      } else {
        setViewMode('admin');
        if (hash === '#admin' || hash === '#auction' || hash === '#live_auction') {
          setCurrentTab('live_auction');
        }
      }
    };

    handleHashChange();
    window.addEventListener('hashchange', handleHashChange);
    return () => window.removeEventListener('hashchange', handleHashChange);
  }, []);

  const handleStartAuction = (player: Player) => {
    const result = startAuctionForPlayer(player.id);
    if (!result.success) {
      alert(`⚠️ ${result.message}`);
      return;
    }
    setCurrentTab('live_auction');
  };

  const handleOpenProjector = () => {
    window.location.hash = 'projector';
    setViewMode('projector');
  };

  const handleOpenSpectator = () => {
    onResetSpectatorCategory();
    window.location.hash = 'spectator';
    setViewMode('spectator');
  };

  const handleCloseProjector = () => {
    window.location.hash = 'admin';
    setViewMode('admin');
  };

  if (viewMode === 'projector') {
    return (
      <div className={shellClass}>
        <ProjectorView onClose={handleCloseProjector} />
      </div>
    );
  }

  if (viewMode === 'spectator') {
<<<<<<< HEAD
    return (
      <div className={shellClass}>
        <SpectatorView
          showCategoryScreen={!spectatorCategoryChosen}
          onSelectCategory={onSelectSpectatorCategory}
          onShowCategoryScreen={onResetSpectatorCategory}
          onOpenCvcWindow={() => {
            onSwitchCategory('MEN');
            window.location.hash = 'captain-view';
            setViewMode('captain-view');
          }}
        />
=======
    if (!publicSpectatorChosen) {
      return (
        <div className={shellClass}>
          <MensSpectatorAccessGate
            initialMode="choose"
            onEnterPublicSpectator={choosePublicSpectator}
            onUnlockCvc={openCaptainsView}
          />
        </div>
      );
    }
    return (
      <div className={shellClass}>
        <SpectatorView onSelectCategory={onSelectCategory} />
>>>>>>> c5c0e6bb0d3629ed78309fee981f7832fe6cb64e
      </div>
    );
  }

  if (viewMode === 'captain-view') {
    if (category === 'MEN') {
      if (isCvcAuthLoading) {
        return (
          <div className={`${shellClass} flex items-center justify-center`}>
            <div className="text-sm font-mono text-amber-400 animate-pulse">
              Verifying captain authorization...
            </div>
          </div>
        );
      }
      if (!isCvcAuthenticated) {
        return (
          <div className={shellClass}>
            <MensSpectatorAccessGate
              initialMode="password"
<<<<<<< HEAD
              onEnterPublicSpectator={() => {
                window.location.hash = 'spectator';
                setViewMode('spectator');
              }}
=======
              onEnterPublicSpectator={openSpectatorView}
>>>>>>> c5c0e6bb0d3629ed78309fee981f7832fe6cb64e
              onUnlockCvc={() => {
                window.location.hash = 'captain-view';
                setViewMode('captain-view');
              }}
            />
          </div>
        );
      }
    }
    return (
      <div className={shellClass}>
        <CaptainViceCaptainView />
      </div>
    );
  }

  return (
    <div className={`${shellClass} flex flex-col font-sans`}>
      <Navbar
        currentTab={currentTab}
        onSelectTab={setCurrentTab}
        onOpenProjector={handleOpenProjector}
        onOpenQRCode={() => setIsQRCodeModalOpen(true)}
        onToggleMobileMenu={() => setIsMobileSidebarOpen(prev => !prev)}
        onBackToSelection={onBackToSelection}
      />

      <div className="flex-1 flex">
        <Sidebar
          currentTab={currentTab}
          onSelectTab={setCurrentTab}
          isMobileOpen={isMobileSidebarOpen}
          onCloseMobile={() => setIsMobileSidebarOpen(false)}
        />

        <main className="flex-1 lg:ml-64 p-4 sm:p-6 lg:p-8 max-w-7xl w-full mx-auto overflow-x-hidden">
          {currentTab === 'dashboard' && (
            <Dashboard
              onNavigate={setCurrentTab}
              onStartAuction={handleStartAuction}
              onOpenProjector={handleOpenProjector}
              onOpenQRCode={() => setIsQRCodeModalOpen(true)}
            />
          )}

          {currentTab === 'live_auction' && (
            <LiveAuction onOpenProjector={handleOpenProjector} />
          )}

          {currentTab === 'players' && (
            <PlayersPage
              onStartAuction={handleStartAuction}
              onNavigate={setCurrentTab}
            />
          )}

          {currentTab === 'teams' && <TeamsPage />}

          {currentTab === 'history' && <AuctionHistoryPage />}

          {currentTab === 'unsold' && (
            <UnsoldPlayersPage onStartAuction={handleStartAuction} />
          )}

          {currentTab === 'analytics' && <AnalyticsPage />}

          {currentTab === 'ai_assistant' && <AIAssistantPage />}

          {currentTab === 'import_excel' && (
            <ExcelImportPage onNavigateToPlayers={() => setCurrentTab('players')} />
          )}

          {currentTab === 'settings' && <SettingsPage />}

          {currentTab === 'auction_order' && (
            <AuctionOrderPage onStartAuction={handleStartAuction} />
          )}

          {currentTab === 'captain_management' && (
            <CaptainManagementPage />
          )}

          {currentTab === 'vice_captain_management' && (
            <ViceCaptainManagementPage />
          )}

          {currentTab === 'save_logs' && (
            <SaveLogsPage />
          )}

          {currentTab === 'complete' && <AuctionCompletePage />}
        </main>
      </div>

      {isQRCodeModalOpen && (
        <QRCodeModal
          isOpen={isQRCodeModalOpen}
          onClose={() => setIsQRCodeModalOpen(false)}
          onOpenProjector={handleOpenProjector}
          onOpenSpectator={handleOpenSpectator}
        />
      )}
    </div>
  );
};

function getInitialCategoryFromUrl(): AuctionCategory | null {
  if (typeof window === 'undefined') return null;
  const params = new URLSearchParams(window.location.search);
  const cat = String(params.get('category') || '').toUpperCase();
  if (cat === 'MEN' || cat === 'WOMEN' || cat === 'KIDS') {
    return cat as AuctionCategory;
  }
  const hash = window.location.hash.toLowerCase();
  if (hash === '#spectator' || hash === '#projector' || hash === '#captain-view') {
    return 'MEN';
  }
  return null;
}

export const App: React.FC = () => {
  const [selectedCategory, setSelectedCategory] = useState<AuctionCategory | null>(() =>
    getInitialCategoryFromUrl()
  );
  const [spectatorCategoryChosen, setSpectatorCategoryChosen] = useState(false);

  const handleSelectCategory = (category: AuctionCategory) => {
    if (typeof window !== 'undefined') {
      const url = new URL(window.location.href);
      url.searchParams.set('category', category);
      window.history.replaceState({}, '', url.toString());
    }
    setSpectatorCategoryChosen(false);
    setSelectedCategory(category);
  };

  const handleSelectSpectatorCategory = (category: AuctionCategory) => {
    if (typeof window !== 'undefined') {
      const url = new URL(window.location.href);
      url.searchParams.set('category', category);
      window.history.replaceState({}, '', url.toString());
    }
    setSpectatorCategoryChosen(true);
    setSelectedCategory(category);
  };

  const handleSwitchCategory = (category: AuctionCategory) => {
    if (typeof window !== 'undefined') {
      const url = new URL(window.location.href);
      url.searchParams.set('category', category);
      window.history.replaceState({}, '', url.toString());
    }
    setSelectedCategory(category);
  };

  const handleBackToSelection = () => {
    if (typeof window !== 'undefined') {
      const url = new URL(window.location.href);
      url.searchParams.delete('category');
      url.hash = '';
      window.history.replaceState({}, '', url.toString());
    }
    setSpectatorCategoryChosen(false);
    setSelectedCategory(null);
  };

  return (
    <AdminErrorBoundary>
      {!selectedCategory ? (
        <AuctionSelectionPage onSelectCategory={handleSelectCategory} />
      ) : (
        <AuctionProvider key={selectedCategory} category={selectedCategory}>
          <AppContent
            onBackToSelection={handleBackToSelection}
<<<<<<< HEAD
            spectatorCategoryChosen={spectatorCategoryChosen}
            onSelectSpectatorCategory={handleSelectSpectatorCategory}
            onResetSpectatorCategory={() => setSpectatorCategoryChosen(false)}
            onSwitchCategory={handleSwitchCategory}
=======
            onSelectCategory={handleSelectCategory}
>>>>>>> c5c0e6bb0d3629ed78309fee981f7832fe6cb64e
          />
        </AuctionProvider>
      )}
    </AdminErrorBoundary>
  );
};

export default App;
