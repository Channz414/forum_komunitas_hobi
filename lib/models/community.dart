class Community {
  final String id, name;
  final String? description, about, rules, imageUrl, ownerId, ownerUsername;
  final List<String> tags;
  int memberCount;
  final int postCount, eventCount;
  bool joined;
  final bool isOwner;

  Community({
    required this.id,
    required this.name,
    this.description,
    this.about,
    this.rules,
    this.imageUrl,
    this.ownerId,
    this.ownerUsername,
    this.tags = const [],
    required this.memberCount,
    this.postCount = 0,
    this.eventCount = 0,
    required this.joined,
    required this.isOwner,
  });

  // aturan disimpan satu teks, satu aturan per baris
  List<String> get ruleList => (rules ?? '')
      .split('\n')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  factory Community.fromMap(Map<String, dynamic> m) => Community(
    id: m['id'],
    name: m['name'],
    description: m['description'],
    about: m['about'],
    rules: m['rules'],
    imageUrl: m['image_url'],
    ownerId: m['created_by'],
    ownerUsername: m['owner_username'],
    tags: ((m['tags'] as List?) ?? const []).map((e) => e.toString()).toList(),
    memberCount: (m['member_count'] as num).toInt(),
    postCount: (m['post_count'] as num?)?.toInt() ?? 0,
    eventCount: (m['event_count'] as num?)?.toInt() ?? 0,
    joined: m['joined'] as bool,
    isOwner: m['is_owner'] as bool,
  );
}
