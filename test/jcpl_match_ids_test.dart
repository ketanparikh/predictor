import 'package:cricket_predictor/utils/jcpl_match_ids.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('JCPL 3 date match ids are treated as legacy', () {
    expect(isLegacyJcpl3MatchId('match_2026_01_10_1'), isTrue);
    expect(isLegacyJcpl3MatchId('match_2026_01_18_4'), isTrue);
    expect(isLegacyJcpl3MatchId('match_mens_1'), isFalse);
    expect(isLegacyJcpl3MatchId('match_girls_3'), isFalse);
    expect(isLegacyJcpl3MatchId('ch-27691416'), isFalse);
  });

  test('legacy match ids are dropped from saved picks', () {
    final cleaned = withoutLegacyJcpl3MatchIds({
      'match_2026_01_10_10': 'SBCC Titans',
      'match_mens_1': 'AP 47',
    });
    expect(cleaned, {'match_mens_1': 'AP 47'});
  });
}
