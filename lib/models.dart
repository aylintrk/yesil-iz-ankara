class Criterion {
  const Criterion({required this.id, required this.category, required this.question});
  final String id;
  final String category;
  final String question;
}

class CityObject {
  CityObject({
    required this.id,
    required this.name,
    required this.type,
    required this.latitude,
    required this.longitude,
    this.description = '',
    this.photoPath,
    this.answers = const {},
    this.score,
    this.coverage = 0,
    this.createdAt,
  });

  final String id;
  final String name;
  final String type;
  final double latitude;
  final double longitude;
  final String description;
  final String? photoPath;
  final Map<String, int?> answers;
  final double? score;
  final double coverage;
  final DateTime? createdAt;

  CityObject copyWith({
    Map<String, int?>? answers,
    double? score,
    double? coverage,
  }) {
    return CityObject(
      id: id,
      name: name,
      type: type,
      latitude: latitude,
      longitude: longitude,
      description: description,
      photoPath: photoPath,
      answers: answers ?? this.answers,
      score: score ?? this.score,
      coverage: coverage ?? this.coverage,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type,
        'latitude': latitude,
        'longitude': longitude,
        'description': description,
        'photoPath': photoPath,
        'answers': answers,
        'score': score,
        'coverage': coverage,
        'createdAt': createdAt?.toIso8601String(),
      };

  factory CityObject.fromJson(Map<String, dynamic> json) {
    final rawAnswers = (json['answers'] as Map?) ?? {};
    return CityObject(
      id: json['id'] as String,
      name: json['name'] as String,
      type: json['type'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      description: (json['description'] as String?) ?? '',
      photoPath: json['photoPath'] as String?,
      answers: rawAnswers.map((key, value) => MapEntry(
            key.toString(),
            value == null ? null : (value as num).toInt(),
          )),
      score: (json['score'] as num?)?.toDouble(),
      coverage: (json['coverage'] as num?)?.toDouble() ?? 0,
      createdAt: json['createdAt'] == null
          ? null
          : DateTime.tryParse(json['createdAt'] as String),
    );
  }
}
