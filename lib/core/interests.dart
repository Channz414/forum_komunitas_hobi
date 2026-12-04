class InterestOption {
  final String name, emoji;
  const InterestOption(this.name, this.emoji);
}

const kMaxInterests = 10;

// nama dibuat satu kata supaya enak dipakai sebagai tagar (#Hiking)
const kInterests = <InterestOption>[
  InterestOption('Hiking', '🥾'),
  InterestOption('Camping', '⛺'),
  InterestOption('Bersepeda', '🚴'),
  InterestOption('Futsal', '⚽'),
  InterestOption('Basket', '🏀'),
  InterestOption('Memancing', '🎣'),
  InterestOption('Membaca', '📚'),
  InterestOption('Editing', '✏️'),
  InterestOption('Menulis', '✍️'),
  InterestOption('Menggambar', '🎨'),
  InterestOption('Kerajinan', '🧶'),
  InterestOption('Fotografi', '📷'),
  InterestOption('Musik', '🎵'),
  InterestOption('Film', '🎬'),
  InterestOption('Anime', '🍥'),
  InterestOption('Gaming', '🎮'),
  InterestOption('Coding', '💻'),
  InterestOption('Astronomi', '🔭'),
  InterestOption('Memasak', '🍳'),
  InterestOption('Kuliner', '🍜'),
  InterestOption('Kopi', '☕'),
  InterestOption('Traveling', '✈️'),
  InterestOption('Berkebun', '🌱'),
  InterestOption('Otomotif', '🚗'),
  InterestOption('Fashion', '👗'),
];
