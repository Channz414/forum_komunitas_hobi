class Event {
  final String id, communityId, communityName, createdBy, title;
  final String? description, location, creatorUsername, creatorAvatar;
  final double? latitude, longitude;
  final DateTime startsAt;
  int attendeeCount;
  bool joinedByMe;

  Event({
    required this.id,
    required this.communityId,
    required this.communityName,
    required this.createdBy,
    required this.title,
    this.description,
    this.location,
    this.creatorUsername,
    this.creatorAvatar,
    this.latitude,
    this.longitude,
    required this.startsAt,
    required this.attendeeCount,
    required this.joinedByMe,
  });

  bool get isPast => startsAt.isBefore(DateTime.now());
  bool get hasCoordinates => latitude != null && longitude != null;

  factory Event.fromMap(Map<String, dynamic> m) => Event(
    id: m['id'].toString(),
    communityId: m['community_id'].toString(),
    communityName: m['community_name'],
    // event buatan SQL manual bisa tanpa pembuat, jadi dibuat aman
    createdBy: (m['created_by'] ?? '').toString(),
    title: m['title'],
    description: m['description'],
    location: m['location'],
    creatorUsername: m['creator_username'],
    creatorAvatar: m['creator_avatar'],
    latitude: (m['latitude'] as num?)?.toDouble(),
    longitude: (m['longitude'] as num?)?.toDouble(),
    startsAt: DateTime.parse(m['starts_at']).toLocal(),
    attendeeCount: (m['attendee_count'] as num).toInt(),
    joinedByMe: m['joined_by_me'] as bool,
  );
}
