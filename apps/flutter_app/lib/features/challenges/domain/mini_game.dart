class MiniGame {
  const MiniGame({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.maxScore,
    required this.isImplemented,
    this.isActive = true,
    this.sortOrder = 0,
  });

  final String id;
  final String name;
  final String category;
  final String description;
  final int maxScore;
  final bool isImplemented;
  final bool isActive;
  final int sortOrder;

  factory MiniGame.fromJson(Map<String, dynamic> json) {
    return MiniGame(
      id: (json['id'] ?? json['game_id']) as String,
      name: json['name'] as String,
      category: json['category'] as String,
      description: json['description'] as String,
      maxScore: (json['max_score'] as num?)?.toInt() ?? 20,
      isImplemented: json['is_implemented'] as bool? ?? false,
      isActive: json['is_active'] as bool? ?? true,
      sortOrder: (json['sort_order'] ?? json['slot_order'] as num?)?.toInt() ?? 0,
    );
  }
}
