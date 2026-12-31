import 'package:cricket_predictor/utils/jcpl_team_names.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('captain team names map onto the published franchise names', () {
    expect(JcplTeamNames.display('Team Avinash'), 'Jade Jawans');
    expect(JcplTeamNames.display('Team Dhruv'), 'TripHobo Tigers');
    expect(JcplTeamNames.display('Team Dhurv'), 'TripHobo Tigers');
    expect(JcplTeamNames.display('TripHobo Titans'), 'TripHobo Tigers');
    expect(JcplTeamNames.display('Team Prasad'), 'Jade Titans');
    expect(JcplTeamNames.display('Team Amol'), 'AP 47');
    expect(JcplTeamNames.display('AP47'), 'AP 47');
    expect(JcplTeamNames.display('Team Akshay'), 'HOY Blitzers');
    expect(JcplTeamNames.display('MIOnicks'), 'HOY Blitzers');
    expect(JcplTeamNames.display('Team Tanmay'), 'The Incredibles');
    expect(JcplTeamNames.display('Team Rehet'), 'Mobisoft Panthers');
    expect(JcplTeamNames.display('Team Chetan'), 'Career Builders');
    expect(JcplTeamNames.display('Team Gurmeet'), 'LD Clinic Jade Jaguars');
    expect(JcplTeamNames.display('Team Gaurav'), 'Swing Trading Bulls');
    expect(JcplTeamNames.display('Team Amit'), 'Inergy Strikers');
    expect(JcplTeamNames.display('Team Paras'), 'Global Mavericks');
    expect(JcplTeamNames.same('Team Amol', 'AP 47'), isTrue);

    expect(JcplTeamNames.display('Team Soundrya'), 'Mobisoft Underdogs');
    expect(JcplTeamNames.display('Team Saundarya'), 'Mobisoft Underdogs');
    expect(JcplTeamNames.display('Team Shubhangi'), 'Global Titans');
    expect(JcplTeamNames.display('Team Yoshita'), 'Inergy Eagles');
    expect(JcplTeamNames.display('Team Kanika'), 'Wynisco Strikers');
    expect(JcplTeamNames.display('Team Trupti'), 'HOY Supernovas');
    expect(JcplTeamNames.display('Team Malhar'), 'Jade Destroyers');
    expect(JcplTeamNames.display('Team Vedant'), 'Jade Syndicate');
    expect(JcplTeamNames.display('Team Sharvin'), 'Jade Berserkers');
    expect(JcplTeamNames.display('Team Reyansh'), 'Jade Gladiators');
    expect(JcplTeamNames.same('Team Yoshita', 'Inergy Eagles'), isTrue);
  });
}
