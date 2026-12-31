import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('girls teams list Wicket Warriors and Star Forge squads', () {
    final data = json.decode(
      File('assets/config/teams.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final teams = (data['girlsTeams'] as List).cast<Map<String, dynamic>>();

    expect(teams, hasLength(2));

    final warriors = teams.firstWhere((team) => team['name'] == 'Wicket Warriors');
    expect(warriors['captain'], 'Gauri Kulkarni');
    expect(warriors['viceCaptain'], 'Vridhi Goyal');
    expect(warriors['players'], [
      'Gauri Kulkarni',
      'Vridhi Goyal',
      'Ananya Gaikwad',
      'Arya Gupta',
      'Tanisha Kaur Arora',
      'Riana Sahoo',
      'Swara Wagh',
      'Anvee Mekha',
      'Sanavi Charpe',
    ]);

    final forge = teams.firstWhere((team) => team['name'] == 'Star Forge');
    expect(forge['captain'], 'Aarvi Behede');
    expect(forge['viceCaptain'], 'Sanvi Gaikwad');
    expect(forge['players'], [
      'Aarvi Behede',
      'Sanvi Gaikwad',
      'Siddhie Khanna',
      'Vishika Goyal',
      'Jisha Nadkarni',
      'Avisha Singhal',
      'Amaira Madan',
      'Gargi Newaskar',
      'Kiara Magar',
    ]);
  });
}
