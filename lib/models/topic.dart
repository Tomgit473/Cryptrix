class Topic {
  const Topic({
    required this.id,
    required this.name,
    required this.description,
    required this.modelUrl,
  });

  final String id;
  final String name;
  final String description;
  final String modelUrl;

  factory Topic.fromMap(Map<String, dynamic> data) {
    return Topic(
      id: (data['id'] ?? '').toString(),
      name: (data['name'] as String?)?.trim() ?? '',
      description: (data['description'] as String?)?.trim() ?? '',
      modelUrl: (data['model_url'] as String?)?.trim() ?? '',
    );
  }

  Topic copyWith({
    String? id,
    String? name,
    String? description,
    String? modelUrl,
  }) {
    return Topic(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      modelUrl: modelUrl ?? this.modelUrl,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'description': description,
      'model_url': modelUrl,
    };
  }
}
