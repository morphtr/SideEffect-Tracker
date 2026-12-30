import 'package:flutter_test/flutter_test.dart';

import 'package:sideeffect_tracker/logic/note_analyzer.dart';

List<String?> terms(String note) => findSymptomsOffline(note).map((f) => f.term).toList();

void main() {
  test('finds everyday words as SIDER terms', () {
    expect(
        terms('I feel dizzy and my stomach hurts'), containsAll(['Dizziness', 'Abdominal pain']));
    expect(terms('My skin is itchy'), ['Pruritus']);
    expect(terms('I felt nausous after lunch'), ['Nausea']);
  });

  test('skips denied symptoms', () {
    expect(terms('No headache today, but I felt dizzy.'), ['Dizziness']);
    expect(terms('I am not tired.'), isEmpty);
  });

  test('longer phrase wins and each term is listed once', () {
    expect(terms('Chest pain, chest pain again'), ['Chest pain']);
  });

  test('a note without symptoms gives an empty list', () {
    expect(terms('I took my usual tablet after breakfast.'), isEmpty);
  });
}
