import React, { useState } from 'react';
import { useAuction } from '../context/AuctionContext';
import { Team } from '../types/auction';
import { TeamDetailModal } from '../components/TeamDetailModal';
import { getTeamGradeMetrics } from '../utils/auctionValidation';
import { EditTeamModal } from '../components/EditTeamModal';
import { QuickRenameTeamsModal } from '../components/QuickRenameTeamsModal';
import { AddTeamModal } from '../components/AddTeamModal';
import { DirectPlayerAddModal } from '../components/DirectPlayerAddModal';
import {
  Shield,
  Eye,
  Edit2,
  Edit3,
  User,
  Coins,
  Users,
  CheckCircle2,
  Plus,
  Trash2,
  Star,
  Crown,
  UserPlus,
} from 'lucide-react';

export const TeamsPage: React.FC = () => {
  const {
    category,
    teams,
    players,
    rules,
    addTeam,
    removeTeam,
    updateTeam,
    updateAllTeams,
    resetTeamBudget,
    removePlayerFromSquad,
  } = useAuction();

  const [selectedTeam, setSelectedTeam] = useState<Team | null>(null);
  const [isDetailModalOpen, setIsDetailModalOpen] = useState(false);

  const [teamToEdit, setTeamToEdit] = useState<Team | null>(null);
  const [isEditModalOpen, setIsEditModalOpen] = useState(false);

  const [isAddModalOpen, setIsAddModalOpen] = useState(false);
  const [isQuickRenameOpen, setIsQuickRenameOpen] = useState(false);
  const [isDirectAddOpen, setIsDirectAddOpen] = useState(false);
  const [directAddTeamId, setDirectAddTeamId] = useState<string | undefined>(undefined);
  const [notification, setNotification] = useState<string | null>(null);

  const showNotification = (msg: string) => {
    setNotification(msg);
    setTimeout(() => setNotification(null), 3500);
  };

  const handleOpenDetail = (team: Team) => {
    setSelectedTeam(team);
    setIsDetailModalOpen(true);
  };

  const handleOpenEdit = (team: Team) => {
    setTeamToEdit(team);
    setIsEditModalOpen(true);
  };

  const handleSaveTeam = (updated: Team) => {
    updateTeam(updated);
    showNotification(`Successfully updated ${updated.name}!`);
  };

  const handleSaveAllTeams = (updatedList: Team[]) => {
    updateAllTeams(updatedList);
    showNotification('All 10 franchise team names updated successfully!');
  };

  return (
    <div className="space-y-6">
      {/* Toast Notification */}
      {notification && (
        <div className="fixed top-20 right-6 z-50 p-3.5 rounded-xl bg-emerald-500/15 border border-emerald-500/40 text-emerald-300 text-xs font-semibold flex items-center gap-2 shadow-2xl backdrop-blur-md animate-fade-in">
          <CheckCircle2 className="w-4 h-4 text-emerald-400" />
          <span>{notification}</span>
        </div>
      )}

      {/* Page Header with Add Team and Quick Rename Action */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div>
          <h1 className="text-xl sm:text-2xl font-black text-white tracking-tight flex items-center gap-2.5">
            <Shield className="w-6 h-6 text-amber-400" />
            <span>Tournament Franchise Hub ({teams.length} Teams)</span>
          </h1>
          <p className="text-xs text-slate-400">
            Add or remove franchise teams (minimum {category === 'MEN' ? 12 : category === 'WOMEN' ? 5 : 4} for tournament), customize codes and colors, monitor purses, and inspect squad rosters.
          </p>
        </div>

        <div className="flex items-center gap-2.5 flex-wrap">
          <button
            onClick={() => {
              setDirectAddTeamId(undefined);
              setIsDirectAddOpen(true);
            }}
            className="px-4 py-2.5 rounded-xl bg-gradient-to-r from-emerald-500 to-emerald-600 hover:from-emerald-400 hover:to-emerald-500 text-slate-950 font-black text-xs transition-all shadow-lg shadow-emerald-500/20 flex items-center gap-2 cursor-pointer"
          >
            <UserPlus className="w-4 h-4" />
            <span>+ Direct Player Add</span>
          </button>

          <button
            onClick={() => setIsAddModalOpen(true)}
            className="px-4 py-2.5 rounded-xl bg-gradient-to-r from-amber-500 to-amber-600 hover:from-amber-400 hover:to-amber-500 text-slate-950 font-black text-xs transition-all shadow-lg shadow-amber-500/20 flex items-center gap-2 cursor-pointer"
          >
            <Plus className="w-4 h-4" />
            <span>Add New Team</span>
          </button>

          <button
            onClick={() => setIsQuickRenameOpen(true)}
            className="px-4 py-2.5 rounded-xl bg-slate-800 hover:bg-slate-700 text-slate-200 hover:text-white border border-slate-700 text-xs font-bold transition-all shadow flex items-center gap-2 group cursor-pointer"
          >
            <Edit3 className="w-4 h-4 text-amber-400 group-hover:rotate-12 transition-transform" />
            <span>Rename Teams</span>
          </button>
        </div>
      </div>

      {/* 10 Team Cards Grid */}
      <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-5">
        {teams.map(team => {
          const squadPlayers = players.filter(p =>
            (team.squad.includes(p.id) && (p.status === 'sold' || p.isCaptain || p.isViceCaptain)) ||
            (p.teamId === team.id && p.status === 'sold') ||
            p.id === team.captainPlayerId ||
            p.id === team.viceCaptainPlayerId ||
            p.captainOfTeamId === team.id ||
            p.viceCaptainOfTeamId === team.id
          );
          const captainPlayer = players.find(p =>
            (team.captainPlayerId && p.id === team.captainPlayerId) ||
            p.captainOfTeamId === team.id ||
            ((p.teamId === team.id || team.squad.includes(p.id)) && (p.isCaptain || p.isPreAssignedCaptain)) ||
            (team.captain && p.name.trim().toLowerCase() === team.captain.trim().toLowerCase())
          );
          const percentSpent = (team.totalSpent / team.startingBudget) * 100;
          const batsmenCount = squadPlayers.filter(p => p.role === 'Batsman').length;
          const bowlersCount = squadPlayers.filter(p => p.role === 'Bowler').length;
          const wkCount = squadPlayers.filter(p => p.role === 'Wicketkeeper').length;
          const sponsoredPlayer = squadPlayers.find(p => p.isSponsored || (p.sponsorTag && p.sponsorTag.trim()));

          return (
            <div
              key={team.id}
              style={{ borderTopColor: team.color || '#3b82f6' }}
              className="rounded-2xl bg-slate-900/90 border border-slate-800 border-t-4 p-5 flex flex-col justify-between hover:border-slate-700 transition-all hover:shadow-xl space-y-4 relative group"
            >
              {/* Header: Logo, Name & Code */}
              <div>
                <div className="flex items-start justify-between gap-3">
                  <div className="flex items-center gap-3">
                    <span
                      onClick={() => handleOpenEdit(team)}
                      title="Click to change team logo or details"
                      className="text-3xl p-2 rounded-xl bg-slate-950 border border-slate-800 cursor-pointer hover:scale-105 transition-transform"
                    >
                      {team.logo}
                    </span>
                    <div>
                      <div className="flex items-center gap-1.5">
                        <h3 className="font-bold text-white text-base leading-tight">
                          {team.name || <span className="text-slate-400 italic">Team Slot (Click Edit to Name)</span>}
                        </h3>
                        <button
                          onClick={() => handleOpenEdit(team)}
                          title="Edit team name"
                          className="opacity-60 hover:opacity-100 p-1 text-slate-400 hover:text-amber-400 transition-colors"
                        >
                          <Edit2 className="w-3.5 h-3.5" />
                        </button>
                      </div>
                      <div className="text-xs text-slate-400 font-mono mt-0.5 flex items-center gap-1.5 flex-wrap">
                        <span className="text-amber-400 font-bold bg-amber-500/10 px-1.5 py-0.5 rounded border border-amber-500/20 text-[10px]">
                          {team.shortName}
                        </span>
                        <span>•</span>
                        <span className="text-amber-300 font-semibold flex items-center gap-1.5 text-xs">
                          {captainPlayer?.photo ? (
                            <img
                              src={captainPlayer.photo}
                              alt={captainPlayer.name}
                              className="w-4 h-4 rounded-full object-cover border border-amber-400/60"
                              onError={(e) => {
                                (e.target as HTMLElement).style.display = 'none';
                              }}
                            />
                          ) : (
                            <span>👑</span>
                          )}
                          <span>{captainPlayer ? captainPlayer.name : (team.captain || 'Captain TBD')}</span>
                        </span>
                      </div>
                    </div>
                  </div>

                  <span
                    className={`px-2 py-0.5 rounded text-[11px] font-mono font-bold ${
                      squadPlayers.length >= 9
                        ? 'bg-emerald-500/20 text-emerald-300 border border-emerald-500/40'
                        : 'bg-slate-800 text-slate-300'
                    }`}
                  >
                    {squadPlayers.length} / 9 Players
                  </span>
                </div>

                {/* Captain Showcase Banner */}
                {captainPlayer ? (
                  <div className="mt-3.5 p-2.5 rounded-xl bg-slate-950/80 border border-amber-500/30 flex items-center justify-between gap-2.5">
                    <div className="flex items-center gap-2.5 min-w-0">
                      <div className="relative flex-shrink-0">
                        <img
                          src={captainPlayer.photo || 'https://images.unsplash.com/photo-1540747913346-19e32dc3e97e?auto=format&fit=crop&w=120&q=80'}
                          alt={captainPlayer.name}
                          className="w-9 h-9 rounded-full object-cover border-2 border-amber-400 shadow-sm"
                          onError={(e) => {
                            (e.target as HTMLImageElement).src = 'https://images.unsplash.com/photo-1540747913346-19e32dc3e97e?auto=format&fit=crop&w=120&q=80';
                          }}
                        />
                        <span className="absolute -bottom-1 -right-1 bg-amber-500 text-slate-950 text-[10px] w-3.5 h-3.5 rounded-full flex items-center justify-center font-bold">
                          👑
                        </span>
                      </div>
                      <div className="min-w-0">
                        <div className="flex items-center gap-1.5">
                          <span className="font-bold text-white text-xs truncate">{captainPlayer.name}</span>
                          {category === 'MEN' && (
                            <span className="text-[9px] font-black px-1.5 py-0.2 bg-amber-400/20 text-amber-300 rounded border border-amber-400/30">
                              Grade {captainPlayer.grade || 'A'}
                            </span>
                          )}
                        </div>
                        <p className="text-[11px] text-slate-400 truncate">
                          Team Captain • {captainPlayer.role}
                        </p>
                      </div>
                    </div>
                    <span className="text-[10px] font-mono text-emerald-400 bg-emerald-500/10 px-2 py-0.5 rounded border border-emerald-500/20 flex-shrink-0">
                      {captainPlayer.soldPrice ? `${captainPlayer.soldPrice.toLocaleString()} pts` : 'Assigned'}
                    </span>
                  </div>
                ) : team.captain ? (
                  <div className="mt-3.5 p-2.5 rounded-xl bg-slate-950/80 border border-amber-500/30 flex items-center justify-between gap-2.5">
                    <div className="flex items-center gap-2.5 min-w-0">
                      <div className="w-8 h-8 rounded-full bg-amber-500/10 border border-amber-500/30 flex items-center justify-center text-amber-400 font-bold text-sm">
                        👑
                      </div>
                      <div className="min-w-0">
                        <span className="font-bold text-white text-xs truncate block">{team.captain}</span>
                        <p className="text-[11px] text-amber-400 truncate">Designated Captain</p>
                      </div>
                    </div>
                  </div>
                ) : (
                  <div className="mt-3.5 p-2 rounded-xl bg-slate-950/40 border border-dashed border-slate-800 flex items-center justify-center gap-1.5 text-[11px] text-slate-500">
                    <span>👑</span>
                    <span>Captain TBD</span>
                  </div>
                )}

                {/* Vice-Captain Card */}
                {(() => {
                  const vc = players.find(p =>
                    (team.viceCaptainPlayerId && p.id === team.viceCaptainPlayerId) ||
                    p.viceCaptainOfTeamId === team.id ||
                    ((p.teamId === team.id || team.squad.includes(p.id)) && p.isViceCaptain) ||
                    (team.viceCaptain && p.name.trim().toLowerCase() === team.viceCaptain.trim().toLowerCase())
                  );
                  return vc ? (
                    <div className="mt-2 p-2 rounded-xl bg-slate-950/80 border border-blue-500/30 flex items-center justify-between gap-2 text-xs">
                      <div className="flex items-center gap-2 truncate">
                        <Star className="w-3.5 h-3.5 text-blue-400 fill-current" />
                        <span className="font-bold text-white truncate">{vc.name}</span>
                        <span className="text-[10px] text-blue-300 font-mono font-bold bg-blue-500/20 px-1 py-0.2 rounded">VC</span>
                      </div>
                      <span className="text-[10px] font-mono text-blue-400 bg-blue-500/10 px-1.5 py-0.5 rounded border border-blue-500/20">
                        {vc.soldPrice ? `₹${vc.soldPrice.toLocaleString()} pts` : 'Assigned'}
                      </span>
                    </div>
                  ) : (
                    <div className="mt-2 p-1.5 rounded-lg bg-slate-950/30 border border-dashed border-slate-800/80 flex items-center justify-center gap-1 text-[11px] text-slate-500 font-mono">
                      <Star className="w-3 h-3 text-slate-600" />
                      <span>Vice-Captain TBD</span>
                    </div>
                  );
                })()}

                {/* Budget Progress Meter */}
                <div className="mt-4 p-3 rounded-xl bg-slate-950/60 border border-slate-800/80 space-y-1.5">
                  <div className="flex justify-between items-center text-xs font-mono">
                    <span className="text-slate-400">Remaining Purse:</span>
                    <span className="font-bold text-emerald-400">{team.remainingBudget.toLocaleString()} pts</span>
                  </div>
                  <div className="w-full bg-slate-800 h-2 rounded-full overflow-hidden">
                    <div
                      style={{ width: `${percentSpent}%`, backgroundColor: team.color || '#eab308' }}
                      className="h-full transition-all duration-300"
                    />
                  </div>
                  <div className="flex justify-between text-[10px] font-mono text-slate-500">
                    <span>Spent: {team.totalSpent.toLocaleString()} pts</span>
                    <span>{Math.round(percentSpent)}%</span>
                  </div>
                </div>

                {/* Squad Capacity & Smart Purse Overview */}
                {(() => {
                  const m = getTeamGradeMetrics(team, players, rules);
                  const maxSlots = rules.squadRules?.maxSquadSize || 9;
                  const openSlots = Math.max(0, maxSlots - squadPlayers.length);
                  const mandatoryReserve = Math.max(0, openSlots - 1) * 1000;
                  const capVcLimitK = Math.round(
                    Math.min(
                      rules.squadRules?.maxCaptainViceCaptainSpending ?? (category === 'MEN' ? 50000 : (team.startingBudget || rules.startingBudget || 50000)),
                      team.startingBudget || rules.startingBudget || 50000
                    ) / 1000
                  );
                  return (
                    <div className="mt-3 p-2.5 rounded-xl bg-slate-950/80 border border-slate-800 text-[11px] font-mono space-y-1.5">
                      <div className="flex items-center justify-between text-slate-300">
                        <span className="font-bold text-slate-400">SQUAD & PURSE:</span>
                        <span className="text-[10px] text-indigo-300">C+VC: ₹{m.combinedCapCost.toLocaleString('en-IN')}/{capVcLimitK}k</span>
                      </div>
                      <div className="grid grid-cols-2 gap-2 text-center text-[10px]">
                        <div className="p-1.5 rounded bg-slate-900 text-slate-300 border border-slate-800">
                          <div className="text-slate-400 font-semibold">Available Slots</div>
                          <div className="text-white font-bold text-xs mt-0.5">{openSlots} slot{openSlots !== 1 ? 's' : ''} left</div>
                        </div>
                        <div className="p-1.5 rounded bg-slate-900 text-slate-300 border border-slate-800">
                          <div className="text-slate-400 font-semibold">Squad Reserve</div>
                          <div className="text-emerald-400 font-bold text-xs mt-0.5">₹{mandatoryReserve.toLocaleString('en-IN')} pts</div>
                        </div>
                      </div>
                    </div>
                  );
                })()}

                {/* Role Balance Counters & Sponsor Tag */}
                <div className="mt-3 grid grid-cols-4 gap-1.5 text-center text-xs font-mono">
                  <div className="p-2 rounded-lg border bg-slate-950 border-slate-800/80 text-rose-300">
                    <div className="text-[10px] text-slate-400">BAT</div>
                    <div className="font-bold text-sm mt-0.5">{batsmenCount}</div>
                  </div>

                  <div className="p-2 rounded-lg border bg-slate-950 border-slate-800/80 text-indigo-300">
                    <div className="text-[10px] text-slate-400">BOWL</div>
                    <div className="font-bold text-sm mt-0.5">{bowlersCount}</div>
                  </div>

                  <div className="p-2 rounded-lg border bg-slate-950 border-slate-800/80 text-amber-300">
                    <div className="text-[10px] text-slate-400">WK</div>
                    <div className="font-bold text-sm mt-0.5">{wkCount}</div>
                  </div>

                  <div className={`p-2 rounded-lg border ${sponsoredPlayer ? 'bg-emerald-500/10 border-emerald-500/30 text-emerald-300' : 'bg-slate-950 border-slate-800/80 text-slate-500'}`}>
                    <div className="text-[10px]">SPONSOR</div>
                    <div className="font-bold text-sm mt-0.5">{sponsoredPlayer ? '1/1' : '0/1'}</div>
                  </div>
                </div>
              </div>

              {/* Card Footer: Edit Team, Delete Team & Inspect Squad Buttons */}
              <div className="pt-3 border-t border-slate-800/80 flex items-center justify-between gap-2">
                <div className="flex items-center gap-1.5">
                  <button
                    onClick={() => handleOpenEdit(team)}
                    className="px-3 py-1.5 rounded-lg bg-slate-800/80 hover:bg-slate-800 text-slate-300 hover:text-white text-xs font-semibold transition-colors flex items-center gap-1.5 border border-slate-700/60 cursor-pointer"
                  >
                    <Edit2 className="w-3.5 h-3.5 text-amber-400" />
                    <span>Edit</span>
                  </button>

                  <button
                    onClick={() => {
                      const minTeams = category === 'MEN' ? 12 : 4;
                      if (teams.length <= minTeams) {
                        alert(`Tournament Rule: A minimum of ${minTeams} teams is required for this tournament.`);
                        return;
                      }
                      if (window.confirm(`Are you sure you want to remove franchise "${team.name || team.shortName}"? Squad members will return to the auction player pool.`)) {
                        const res = removeTeam(team.id);
                        showNotification(res.message);
                      }
                    }}
                    title={teams.length <= (category === 'MEN' ? 12 : 4) ? `Minimum ${category === 'MEN' ? 12 : 4} teams required` : `Remove ${team.name || team.shortName}`}
                    className={`p-1.5 rounded-lg border transition-colors ${
                      teams.length <= (category === 'MEN' ? 12 : 4)
                        ? 'border-slate-800 text-slate-700 cursor-not-allowed'
                        : 'border-slate-800 hover:border-rose-500/50 text-slate-400 hover:text-rose-400 hover:bg-rose-500/10 cursor-pointer'
                    }`}
                  >
                    <Trash2 className="w-3.5 h-3.5" />
                  </button>
                </div>

                <button
                  onClick={() => handleOpenDetail(team)}
                  className="px-3.5 py-1.5 rounded-lg bg-amber-500/10 hover:bg-amber-500/20 text-amber-300 border border-amber-500/30 text-xs font-bold transition-all flex items-center gap-1.5 cursor-pointer"
                >
                  <Eye className="w-3.5 h-3.5" />
                  <span>Inspect Squad</span>
                </button>
              </div>
            </div>
          );
        })}
      </div>

      {/* Add New Team Modal */}
      <AddTeamModal
        isOpen={isAddModalOpen}
        onClose={() => setIsAddModalOpen(false)}
        onSuccess={(name) => showNotification(`Added ${name} successfully!`)}
      />

      {/* Edit Single Team Modal */}
      <EditTeamModal
        isOpen={isEditModalOpen}
        onClose={() => {
          setIsEditModalOpen(false);
          setTeamToEdit(null);
        }}
        team={teamToEdit}
        onSave={handleSaveTeam}
      />

      {/* Quick Rename All 10 Teams Modal */}
      <QuickRenameTeamsModal
        isOpen={isQuickRenameOpen}
        onClose={() => setIsQuickRenameOpen(false)}
        teams={teams}
        onSaveAll={handleSaveAllTeams}
      />

      {/* Team Details & Squad Roster Modal */}
      <TeamDetailModal
        isOpen={isDetailModalOpen}
        onClose={() => {
          setIsDetailModalOpen(false);
          setSelectedTeam(null);
        }}
        team={selectedTeam}
        allPlayers={players}
        onUpdateTeam={updateTeam}
        onResetBudget={resetTeamBudget}
        onRemovePlayerFromSquad={removePlayerFromSquad}
      />

      {/* Direct Player Add Modal */}
      <DirectPlayerAddModal
        isOpen={isDirectAddOpen}
        onClose={() => {
          setIsDirectAddOpen(false);
          setDirectAddTeamId(undefined);
        }}
        preselectedTeamId={directAddTeamId}
        onSuccess={(msg) => showNotification(msg)}
      />
    </div>
  );
};
