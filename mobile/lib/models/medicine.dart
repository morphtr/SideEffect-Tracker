/// A medicine the user is taking.
/// Week 5: when it is added, [name] is checked against the backend's SIDER
/// drug list. [matchedDrug] is the name found there (null = not checked,
/// e.g. the server was not reachable).
class Medicine {
  final String id;
  final String name;
  final String? dose; // optional, e.g. "500 mg, twice a day"
  final DateTime addedAt;
  final String? matchedDrug; // e.g. "aspirin"
  final int? sideEffectCount; // known side effects in SIDER
  final String? time; // Week 6: when to take it, "09:00" (null = no set time)
  final DateTime? startDate; // when the user started taking it (optional)

  const Medicine({
    required this.id,
    required this.name,
    this.dose,
    required this.addedAt,
    this.matchedDrug,
    this.sideEffectCount,
    this.time,
    this.startDate,
  });

  Medicine copyWith({String? matchedDrug, int? sideEffectCount}) => Medicine(
        id: id,
        name: name,
        dose: dose,
        addedAt: addedAt,
        matchedDrug: matchedDrug ?? this.matchedDrug,
        sideEffectCount: sideEffectCount ?? this.sideEffectCount,
        time: time,
        startDate: startDate,
      );

  bool get isChecked => matchedDrug != null;

  /// Name to send to the backend: the SIDER name if we know it.
  String get apiName => matchedDrug ?? name;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'dose': dose,
        'addedAt': addedAt.toIso8601String(),
        'matchedDrug': matchedDrug,
        'sideEffectCount': sideEffectCount,
        'time': time,
        'startDate': startDate?.toIso8601String(),
      };

  // Medicines saved in Weeks 2-4 have no matchedDrug: they load as "not checked".
  factory Medicine.fromJson(Map<String, dynamic> json) => Medicine(
        id: json['id'] as String,
        name: json['name'] as String,
        dose: json['dose'] as String?,
        addedAt: DateTime.parse(json['addedAt'] as String),
        matchedDrug: json['matchedDrug'] as String?,
        sideEffectCount: json['sideEffectCount'] as int?,
        time: json['time'] as String?,
        startDate: json['startDate'] == null ? null : DateTime.parse(json['startDate'] as String),
      );
}
