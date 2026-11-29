import 'package:cricket_predictor/services/cricheroes_live_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses CricHeroes match ids from numbers and scorecard URLs', () {
    expect(parseCricHeroesMatchId('27691416'), 27691416);
    expect(
      parseCricHeroesMatchId(
        'https://cricheroes.com/scorecard/27691416/trinity-u-14-vs-cadence-u-14',
      ),
      27691416,
    );
    expect(parseCricHeroesMatchId('JCPL 4'), isNull);
    expect(parseCricHeroesMatchId(''), isNull);
  });
}
