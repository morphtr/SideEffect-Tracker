import '../models/diary_entry.dart';
import '../models/medicine.dart';
import '../models/user_profile.dart';
import '../services/local_storage.dart';

/// Demo Mode: sample medicines and diary entries, so every feature can be
/// tried at once. Only used for the demo account, and only when it has no
/// data yet. (User-testing answers are NEVER created here: those must come
/// from real participants.)
Future<void> seedDemoData() async {
  const storage = LocalStorage();
  if ((await storage.loadMedicines()).isNotEmpty || (await storage.loadDiaryEntries()).isNotEmpty) {
    return;
  }
  final now = DateTime.now();
  DateTime day(int daysAgo, int hour) {
    final d = now.subtract(Duration(days: daysAgo));
    return DateTime(d.year, d.month, d.day, hour);
  }

  await storage.saveProfile(const UserProfile(
    age: 45,
    allergies: ['Penicillin'],
    conditions: {'High blood pressure'},
  ));
  await storage.saveMedicines([
    Medicine(
      id: 'demo-aspirin',
      name: 'Aspirin',
      dose: '100 mg, once a day',
      time: '09:00',
      startDate: day(20, 9),
      addedAt: day(20, 9),
      matchedDrug: 'aspirin',
    ),
    Medicine(
      id: 'demo-ibuprofen',
      name: 'Ibuprofen',
      dose: '400 mg, after meals',
      time: '13:00',
      startDate: day(5, 13),
      addedAt: day(5, 13),
      matchedDrug: 'ibuprofen',
    ),
  ]);

  DiaryEntry entry(String id, int daysAgo, int hour, List<String> symptoms, int intensity,
          String? medicine, String text) =>
      DiaryEntry(
        id: id,
        text: text,
        date: day(daysAgo, 0),
        startedAt: day(daysAgo, hour),
        createdAt: day(daysAgo, hour + 1),
        symptoms: symptoms,
        intensity: intensity,
        medicine: medicine,
      );

  await storage.saveDiaryEntries([
    entry('demo-1', 0, 10, ['Dizziness', 'Abdominal pain'], 5, 'Ibuprofen',
        'Started about an hour after lunch.'),
    entry('demo-2', 1, 8, ['Headache', 'Fatigue'], 3, 'Aspirin', ''),
    entry('demo-3', 3, 21, ['Chest pain'], 7, null, 'Short pain while climbing stairs.'),
  ]);
}
