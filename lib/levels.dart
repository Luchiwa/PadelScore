/// Grille de niveau de padel 1 à 10 utilisée dans les clubs français.
/// Non officielle : la FFT ne publie qu'un classement de tournoi.
class LevelCategory {
  const LevelCategory(this.min, this.max, this.name, this.description);

  final int min;
  final int max;
  final String name;
  final String description;

  String get range => min == max ? '$min' : '$min – $max';
}

const kLevelGrid = [
  LevelCategory(
    1,
    2,
    'Initiation',
    'Premiers contacts avec la raquette. Tu apprends les coups de base, '
        'sans compétition.',
  ),
  LevelCategory(
    3,
    3,
    'Débutant',
    'Coups de base à peu près maîtrisés, premiers lobs et balles après la '
        'vitre. Tu joues 1 à 2 fois par mois.',
  ),
  LevelCategory(
    4,
    5,
    'Confirmé',
    'Smash, volées et rebonds sur la vitre assimilés. Tu joues 3 à 5 fois '
        'par mois, quelques tournois P25.',
  ),
  LevelCategory(
    6,
    7,
    'Avancé',
    "Smash et finitions efficaces, tu t'adaptes au jeu adverse. Tournois "
        'P100 et P250 réguliers.',
  ),
  LevelCategory(
    8,
    8,
    'Expert',
    'Tous les coups maîtrisés, doubles vitres renvoyées régulièrement. '
        'Nombreux tournois, dont des P500.',
  ),
  LevelCategory(
    9,
    10,
    'Élite',
    'Technique irréprochable et jeu tactique. Parmi les 400 meilleurs '
        'français, P500 et P1000.',
  ),
];

LevelCategory? levelCategory(int level) =>
    kLevelGrid.where((c) => level >= c.min && level <= c.max).firstOrNull;
