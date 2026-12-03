class CommunityMember {
  final String userId, username;
  final String? avatarUrl;
  final bool isOwner;
  final bool isModerator;

  CommunityMember({
    required this.userId,
    required this.username,
    this.avatarUrl,
    required this.isOwner,
    this.isModerator = false,
  });
}
