class FantasyScoringRules {
  final double run;
  final double milestone10;
  final double milestone20;
  final double milestone30;
  final double milestone50;
  final double duck;
  final double dotBall;
  final double wicket;
  final double wicket2;
  final double wicket3;
  final double wicket4;
  final double wicket5;
  final double maiden;
  final double catchPoints;
  final double catch3Bonus;
  final double stumping;
  final double runOut;
  final double captainMultiplier;
  final double viceCaptainMultiplier;

  const FantasyScoringRules({
    this.run = 1,
    this.milestone10 = 4,
    this.milestone20 = 8,
    this.milestone30 = 12,
    this.milestone50 = 16,
    this.duck = -2,
    this.dotBall = 1,
    this.wicket = 20,
    this.wicket2 = 2,
    this.wicket3 = 4,
    this.wicket4 = 8,
    this.wicket5 = 12,
    this.maiden = 12,
    this.catchPoints = 8,
    this.catch3Bonus = 4,
    this.stumping = 12,
    this.runOut = 12,
    this.captainMultiplier = 2,
    this.viceCaptainMultiplier = 1.5,
  });

  static const defaults = FantasyScoringRules();

  factory FantasyScoringRules.fromMap(Map<String, dynamic>? map) {
    if (map == null || map.isEmpty) return defaults;
    double read(String key, double fallback) =>
        (map[key] as num?)?.toDouble() ?? fallback;
    return FantasyScoringRules(
      run: read('run', defaults.run),
      milestone10: read('milestone10', defaults.milestone10),
      milestone20: read('milestone20', defaults.milestone20),
      milestone30: read('milestone30', defaults.milestone30),
      milestone50: read('milestone50', defaults.milestone50),
      duck: read('duck', defaults.duck),
      dotBall: read('dotBall', defaults.dotBall),
      wicket: read('wicket', defaults.wicket),
      wicket2: read('wicket2', defaults.wicket2),
      wicket3: read('wicket3', defaults.wicket3),
      wicket4: read('wicket4', defaults.wicket4),
      wicket5: read('wicket5', defaults.wicket5),
      maiden: read('maiden', defaults.maiden),
      catchPoints: read('catchPoints', defaults.catchPoints),
      catch3Bonus: read('catch3Bonus', defaults.catch3Bonus),
      stumping: read('stumping', defaults.stumping),
      runOut: read('runOut', defaults.runOut),
      captainMultiplier:
          read('captainMultiplier', defaults.captainMultiplier),
      viceCaptainMultiplier:
          read('viceCaptainMultiplier', defaults.viceCaptainMultiplier),
    );
  }

  Map<String, dynamic> toMap() => {
        'run': run,
        'milestone10': milestone10,
        'milestone20': milestone20,
        'milestone30': milestone30,
        'milestone50': milestone50,
        'duck': duck,
        'dotBall': dotBall,
        'wicket': wicket,
        'wicket2': wicket2,
        'wicket3': wicket3,
        'wicket4': wicket4,
        'wicket5': wicket5,
        'maiden': maiden,
        'catchPoints': catchPoints,
        'catch3Bonus': catch3Bonus,
        'stumping': stumping,
        'runOut': runOut,
        'captainMultiplier': captainMultiplier,
        'viceCaptainMultiplier': viceCaptainMultiplier,
      };

  FantasyScoringRules copyWith({
    double? run,
    double? milestone10,
    double? milestone20,
    double? milestone30,
    double? milestone50,
    double? duck,
    double? dotBall,
    double? wicket,
    double? wicket2,
    double? wicket3,
    double? wicket4,
    double? wicket5,
    double? maiden,
    double? catchPoints,
    double? catch3Bonus,
    double? stumping,
    double? runOut,
    double? captainMultiplier,
    double? viceCaptainMultiplier,
  }) {
    return FantasyScoringRules(
      run: run ?? this.run,
      milestone10: milestone10 ?? this.milestone10,
      milestone20: milestone20 ?? this.milestone20,
      milestone30: milestone30 ?? this.milestone30,
      milestone50: milestone50 ?? this.milestone50,
      duck: duck ?? this.duck,
      dotBall: dotBall ?? this.dotBall,
      wicket: wicket ?? this.wicket,
      wicket2: wicket2 ?? this.wicket2,
      wicket3: wicket3 ?? this.wicket3,
      wicket4: wicket4 ?? this.wicket4,
      wicket5: wicket5 ?? this.wicket5,
      maiden: maiden ?? this.maiden,
      catchPoints: catchPoints ?? this.catchPoints,
      catch3Bonus: catch3Bonus ?? this.catch3Bonus,
      stumping: stumping ?? this.stumping,
      runOut: runOut ?? this.runOut,
      captainMultiplier: captainMultiplier ?? this.captainMultiplier,
      viceCaptainMultiplier:
          viceCaptainMultiplier ?? this.viceCaptainMultiplier,
    );
  }

  String get summary {
    String n(double value) =>
        value == value.roundToDouble() ? value.toStringAsFixed(0) : '$value';
    return 'Each run +${n(run)}, so a four is +${n(run * 4)} and a six is +${n(run * 6)}. '
        '10/20/30/50 milestones +${n(milestone10)}/+${n(milestone20)}/+${n(milestone30)}/+${n(milestone50)}, '
        'duck ${n(duck)}. Dot ball +${n(dotBall)}, wicket +${n(wicket)}, '
        '2/3/4/5 wickets +${n(wicket2)}/+${n(wicket3)}/+${n(wicket4)}/+${n(wicket5)}, '
        'maiden +${n(maiden)}. Catch +${n(catchPoints)}, 3 catches +${n(catch3Bonus)}, '
        'stumping +${n(stumping)}, run out +${n(runOut)}. '
        'Captain ${n(captainMultiplier)}x, vice-captain ${n(viceCaptainMultiplier)}x.';
  }
}
