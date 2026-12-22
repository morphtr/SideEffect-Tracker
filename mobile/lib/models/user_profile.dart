/// The user's health profile (Profile screen). Saved on the phone only.
///
/// It is used for two real checks, nothing more:
/// - allergies are compared with the names of the saved medicines;
/// - everything is printed on the doctor report, so the doctor sees it.
class UserProfile {
  const UserProfile({this.age, this.gender, this.allergies = const [], this.conditions = const {}});

  final int? age;

  /// 'Female', 'Male' or null (prefer not to say).
  final String? gender;

  /// Free text, e.g. "Penicillin", "Aspirin".
  final List<String> allergies;

  /// Names from [chronicConditions].
  final Set<String> conditions;

  static const chronicConditions = [
    'Diabetes',
    'High blood pressure',
    'Heart disease',
    'Kidney disease',
    'Liver disease',
    'Asthma / COPD',
    'Thyroid disorder',
    'Epilepsy',
  ];

  bool get isEmpty => age == null && gender == null && allergies.isEmpty && conditions.isEmpty;

  UserProfile copyWith({
    int? Function()? age,
    String? Function()? gender,
    List<String>? allergies,
    Set<String>? conditions,
  }) =>
      UserProfile(
        age: age == null ? this.age : age(),
        gender: gender == null ? this.gender : gender(),
        allergies: allergies ?? this.allergies,
        conditions: conditions ?? this.conditions,
      );

  /// The allergy that matches a medicine name, or null.
  /// "Aspirin" matches "aspirin" and "Aspirin 100 mg" (case is ignored).
  String? allergyFor(String medicineName) {
    final name = medicineName.toLowerCase().trim();
    for (final a in allergies) {
      final allergy = a.toLowerCase().trim();
      if (allergy.length < 3) continue;
      if (name.contains(allergy) || allergy.contains(name)) return a;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'age': age,
        'gender': gender,
        'allergies': allergies,
        'conditions': conditions.toList(),
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        age: json['age'] as int?,
        gender: json['gender'] as String?,
        allergies: [for (final a in (json['allergies'] as List<dynamic>? ?? [])) a as String],
        conditions: {for (final c in (json['conditions'] as List<dynamic>? ?? [])) c as String},
      );
}
