/// A medicine the user is taking.
/// Week 5: [name] will be matched against the backend's SIDER drug list.
class Medicine {
  final String id;
  final String name;
  final String? dose; // optional, e.g. "500 mg, twice a day"
  final DateTime addedAt;

  const Medicine({
    required this.id,
    required this.name,
    this.dose,
    required this.addedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'dose': dose,
        'addedAt': addedAt.toIso8601String(),
      };

  factory Medicine.fromJson(Map<String, dynamic> json) => Medicine(
        id: json['id'] as String,
        name: json['name'] as String,
        dose: json['dose'] as String?,
        addedAt: DateTime.parse(json['addedAt'] as String),
      );
}
