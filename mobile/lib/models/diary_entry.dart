/// One free-text diary note, e.g. "I feel dizzy and my stomach hurts".
/// Week 6: [text] will be sent to the backend, which extracts the symptoms.
class DiaryEntry {
  final String id;
  final String text;
  final DateTime date; // the day the note is about (date only)
  final DateTime createdAt; // when the note was actually written

  const DiaryEntry({
    required this.id,
    required this.text,
    required this.date,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'date': date.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory DiaryEntry.fromJson(Map<String, dynamic> json) => DiaryEntry(
        id: json['id'] as String,
        text: json['text'] as String,
        date: DateTime.parse(json['date'] as String),
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}
