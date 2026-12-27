class MiniGame {
  const MiniGame({
    required this.id,
    required this.slug,
    required this.name,
    required this.category,
    required this.description,
    required this.maxScore,
    this.position = 0,
    this.gameSeed = '',
    this.configVersion = 1,
    this.config = const {},
    this.sortOrder = 0,
  });

  final String id;
  final String slug;
  final String name;
  final String category;
  final String description;
  final int maxScore;
  final int position;
  final String gameSeed;
  final int configVersion;
  final Map<String, dynamic> config;
  final int sortOrder;

  factory MiniGame.fromJson(Map<String, dynamic> json) {
    final cfg = json['config'] ?? json['default_config'];
    return MiniGame(
      id: (json['game_id'] ?? json['id']) as String,
      slug: json['slug'] as String? ?? '',
      name: json['name'] as String,
      category: json['category'] as String? ?? 'perception',
      description: json['description'] as String? ?? '',
      maxScore: (json['max_score'] as num?)?.toInt() ?? 20,
      position: (json['position'] as num?)?.toInt() ?? 0,
      gameSeed: json['game_seed'] as String? ?? '',
      configVersion: (json['config_version'] as num?)?.toInt() ?? 1,
      config: cfg is Map<String, dynamic> ? cfg : const {},
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'game_id': id,
        'slug': slug,
        'name': name,
        'category': category,
        'description': description,
        'max_score': maxScore,
        'position': position,
        'game_seed': gameSeed,
        'config_version': configVersion,
        'config': config,
        'sort_order': sortOrder,
      };
}
