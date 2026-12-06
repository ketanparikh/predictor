import { describe, expect, it } from 'vitest';
import type { Player, Team } from '../types/auction';
import { reattachAllottedSquads } from './jcpl4Registrations';

function player(id: string, name: string): Player {
  return {
    id,
    name,
    age: 24,
    ageCategory: 'Above 15',
    gender: 'Female',
    experience: 0,
    role: 'Batsman',
    battingStyle: 'Right-hand bat',
    bowlingStyle: 'Right-arm medium',
    grade: 'B',
    basePrice: 1000,
    status: 'upcoming',
    isSponsored: false,
    stats: {
      matches: 0,
      runs: 0,
      average: 0,
      strikeRate: 0,
      highestScore: 0,
      fifties: 0,
      hundreds: 0,
      wickets: 0,
      bowlingAverage: 0,
      economyRate: 0,
      bestBowling: '',
      catches: 0,
      stumpings: 0,
    },
  };
}

function team(partial: Partial<Team> & Pick<Team, 'id' | 'name'>): Team {
  return {
    shortName: 'T',
    logo: '👑',
    color: '#f43f5e',
    startingBudget: 50000,
    remainingBudget: 50000,
    totalSpent: 0,
    squad: [],
    ...partial,
  };
}

describe('reattachAllottedSquads', () => {
  it('reconnects women captains when the old squad ids are gone', () => {
    const teams = [
      team({
        id: 'women-team-3',
        name: 'Team Kanika',
        captain: 'Kanika',
        viceCaptain: 'Pallavi Vichare',
        squad: ['old-kanika', 'old-pallavi'],
      }),
      team({
        id: 'women-team-4',
        name: 'Team Yoshita',
        captain: 'Yoshita',
        viceCaptain: 'Priya Narayanan',
        squad: ['old-yoshita', 'old-priya'],
      }),
      team({
        id: 'women-team-2',
        name: 'Team Soundarya',
        captain: 'Soundarya Kad',
        viceCaptain: 'Akshita',
        squad: ['old-soundarya', 'old-akshita'],
      }),
    ];
    const players = [
      player('new-kanika', 'Kanika Mutreja Singh'),
      player('new-pallavi', 'Pallavi Vichare'),
      player('new-yoshita', 'Yoshita Bhatti'),
      player('new-priya', 'Priya Narayanan'),
      player('new-soundarya', 'Soundarya Kad'),
      player('new-khushboo', 'Khushboo Behede'),
    ];

    const linked = reattachAllottedSquads(teams, players, 'womens');
    const byTeam = new Map(linked.teams.map((item) => [item.id, item]));
    const kanika = byTeam.get('women-team-3')!;
    expect(kanika.squad).toEqual(['new-kanika', 'new-pallavi']);
    expect(kanika.captain).toBe('Kanika Mutreja Singh');
    expect(linked.players.find((item) => item.id === 'new-kanika')?.status).toBe('sold');
    expect(linked.players.find((item) => item.id === 'new-kanika')?.isCaptain).toBe(true);

    const yoshita = byTeam.get('women-team-4')!;
    expect(yoshita.squad).toEqual(['new-yoshita', 'new-priya']);
    expect(yoshita.captain).toBe('Yoshita Bhatti');

    const soundarya = byTeam.get('women-team-2')!;
    expect(soundarya.squad[0]).toBe('new-soundarya');
    expect(soundarya.viceCaptain).toBe('Akshita');
    const akshita = linked.players.find((item) => item.id === 'old-akshita');
    expect(akshita?.name).toBe('Akshita');
    expect(akshita?.teamId).toBe('women-team-2');
    expect(akshita?.isViceCaptain).toBe(true);
    expect(akshita?.soldPrice).toBe(11000);
    expect(linked.players.find((item) => item.id === 'new-pallavi')?.soldPrice).toBe(20000);
  });

  it('leaves a squad alone when its player ids still exist', () => {
    const teams = [
      team({
        id: 'team-1',
        name: 'Team Sharvin',
        captain: 'Sharvin Batwal',
        squad: ['boy-1'],
      }),
    ];
    const players = [player('boy-1', 'Sharvin Batwal')];
    const linked = reattachAllottedSquads(teams, players, 'kids');
    expect(linked.teams[0].squad).toEqual(['boy-1']);
    expect(linked.players).toHaveLength(1);
    expect(linked.players[0].isCaptain).toBe(true);
  });
});
