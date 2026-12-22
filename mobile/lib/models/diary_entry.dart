/// One symptom diary entry.
///
/// Week 6 (redesign): the user picks symptoms from ready-made buttons
/// ([symptoms], standard SIDER/MedDRA terms such as "Headache") and can
/// add a free-text description ([text], may be empty). The description is
/// analysed by Gemini on the backend.
class DiaryEntry {
  final String id;
  final String text; // optional description, "" if none
  final DateTime date; // the day the symptom started (date only)
  final DateTime createdAt; // when the entry was saved

  final List<String> symptoms; // chosen symptom buttons (SIDER terms)
  final DateTime? startedAt; // day + time the symptom started
  final int? intensity; // 1 = very mild ... 10 = very strong
  final String? medicine; // medicine the user thinks it is about
  final String? bodyArea; // older entries only

  const DiaryEntry({
    required this.id,
    required this.text,
    required this.date,
    required this.createdAt,
    this.symptoms = const [],
    this.startedAt,
    this.intensity,
    this.medicine,
    this.bodyArea,
  });

  /// "Headache, Nausea" or the start of the description.
  String get title {
    if (symptoms.isNotEmpty) return symptoms.join(', ');
    return text;
  }

  /// When the symptom started (the day only for old entries).
  DateTime get start => startedAt ?? date;

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'date': date.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
        'symptoms': symptoms,
        'startedAt': startedAt?.toIso8601String(),
        'intensity': intensity,
        'medicine': medicine,
        'bodyArea': bodyArea,
      };

  factory DiaryEntry.fromJson(Map<String, dynamic> json) => DiaryEntry(
        id: json['id'] as String,
        text: json['text'] as String? ?? '',
        date: DateTime.parse(json['date'] as String),
        createdAt: DateTime.parse(json['createdAt'] as String),
        symptoms: (json['symptoms'] as List<dynamic>? ?? []).cast<String>(),
        startedAt:
            json['startedAt'] == null ? null : DateTime.parse(json['startedAt'] as String),
        intensity: json['intensity'] as int?,
        medicine: json['medicine'] as String?,
        bodyArea: json['bodyArea'] as String?,
      );
}
