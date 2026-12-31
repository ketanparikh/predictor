/// JCPL 4 franchises. Auction and older records still use captain names.
class JcplTeamNames {
  JcplTeamNames._();

  static const Map<String, String> _aliases = {
    'team amol': 'AP 47',
    'ap47': 'AP 47',
    'ap 47': 'AP 47',
    'ak 47': 'AP 47',
    'ak47': 'AP 47',
    'team rehet': 'Mobisoft Panthers',
    'team chetan': 'Career Builders',
    'team akshay': 'HOY Blitzers',
    'mionicks': 'HOY Blitzers',
    'team dhruv': 'TripHobo Tigers',
    'team dhurv': 'TripHobo Tigers',
    'trip hobo titans': 'TripHobo Tigers',
    'triphobo titans': 'TripHobo Tigers',
    'team amit': 'Inergy Strikers',
    'team avinash': 'Jade Jawans',
    'jade jawan': 'Jade Jawans',
    'jade jawans': 'Jade Jawans',
    'team paras': 'Global Mavericks',
    'team prasad': 'Jade Titans',
    'team gurmeet': 'LD Clinic Jade Jaguars',
    'team gaurav': 'Swing Trading Bulls',
    'team tanmay': 'The Incredibles',
    'team soundrya': 'Mobisoft Underdogs',
    'team saundarya': 'Mobisoft Underdogs',
    'team soundarya': 'Mobisoft Underdogs',
    'team kanika': 'Wynisco Strikers',
    'team trupti': 'HOY Supernovas',
    'team shubhangi': 'Global Titans',
    'team yoshita': 'Inergy Eagles',
    'team malhar': 'Jade Destroyers',
    'jade destroyer': 'Jade Destroyers',
    'team vedant': 'Jade Syndicate',
    'team sharvin': 'Jade Berserkers',
    'team reyansh': 'Jade Gladiators',
  };

  /// Returns the published franchise name when [name] is a known alias.
  static String display(String? name) {
    final raw = name?.trim() ?? '';
    if (raw.isEmpty) return raw;
    return _aliases[_key(raw)] ?? raw;
  }

  static bool same(String? a, String? b) {
    final left = display(a).toLowerCase();
    final right = display(b).toLowerCase();
    return left.isNotEmpty && left == right;
  }

  static String _key(String name) =>
      name.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
}
