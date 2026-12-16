import 'package:flutter_test/flutter_test.dart';

import 'package:sideeffect_tracker/data/demo_report.dart';
import 'package:sideeffect_tracker/logic/alert_rules.dart';
import 'package:sideeffect_tracker/models/report.dart';

SymptomResult symptom(String text, {String? term, List<DrugMatch> matches = const []}) =>
    SymptomResult(text: text, term: term, matches: matches);

void main() {
  group('Red flags (rule 1)', () {
    test('chest pain needs a doctor even if it is a common side effect', () {
      final s = symptom('chest pain', term: 'Chest pain', matches: const [
        DrugMatch(drug: 'aspirin', known: true, frequency: 'common', freqLower: 0.01, freqUpper: 1),
      ]);
      expect(alertFor(s).level, AlertLevel.seeDoctor);
    });

    test('user words are checked too ("I can\'t breathe")', () {
      expect(alertFor(symptom("I can't breathe")).level, AlertLevel.seeDoctor);
      expect(redFlagOf(symptom('x', term: 'Dyspnoea')), 'Difficulty breathing');
      expect(redFlagOf(symptom('x', term: 'Anaphylactic shock')), 'Severe allergic reaction');
    });

    test('normal symptom is not a red flag', () {
      expect(redFlagOf(symptom('dizzy', term: 'Dizziness')), isNull);
    });
  });

  group('Frequency (SIDER fractions)', () {
    test('numbers: >= 1 % is common, below is rare', () {
      expect(classifyFrequency(const DrugMatch(drug: 'a', known: true, freqLower: 0.03, freqUpper: 0.03)),
          FrequencyClass.common);
      expect(classifyFrequency(const DrugMatch(drug: 'a', known: true, freqLower: 0.001, freqUpper: 0.01)),
          FrequencyClass.rare);
    });

    test('words when there are no numbers', () {
      expect(classifyFrequency(const DrugMatch(drug: 'a', known: true, frequency: 'very common')),
          FrequencyClass.common);
      expect(classifyFrequency(const DrugMatch(drug: 'a', known: true, frequency: 'postmarketing')),
          FrequencyClass.rare);
      expect(classifyFrequency(const DrugMatch(drug: 'a', known: true, frequency: 'unknown')),
          FrequencyClass.unknown);
    });
  });

  group('Rules 2-5', () {
    test('rare wins over common when two medicines disagree', () {
      final s = symptom('dizzy', term: 'Dizziness', matches: const [
        DrugMatch(drug: 'aspirin', known: true, frequency: 'infrequent', freqLower: 0.001, freqUpper: 0.01),
        DrugMatch(drug: 'ibuprofen', known: true, frequency: '3%', freqLower: 0.03, freqUpper: 0.03),
      ]);
      expect(alertFor(s).level, AlertLevel.rare);
      // The rare medicine is named first, the common one after "Also".
      expect(alertFor(s).message,
          contains('rare side effect of aspirin (infrequent). Also a side effect of ibuprofen (3%).'));
    });

    test('not a side effect of any medicine', () {
      final s = symptom('knee', term: 'Arthralgia', matches: const [
        DrugMatch(drug: 'aspirin', known: false),
      ]);
      expect(alertFor(s).level, AlertLevel.notKnown);
    });

    test('common side effect', () {
      final s = symptom('stomach', term: 'Abdominal pain', matches: const [
        DrugMatch(drug: 'aspirin', known: true, frequency: 'common', freqLower: 0.01, freqUpper: 1),
      ]);
      expect(alertFor(s).level, AlertLevel.common);
      expect(alertFor(s).message, contains('aspirin (common)'));
    });
  });

  test('demo report has no red flag unless the example is added', () {
    expect(mostSerious(demoReport.symptoms), isNot(AlertLevel.seeDoctor));
    final all = [...demoReport.symptoms, demoRedFlag];
    // With the red-flag example every alert level appears.
    expect(all.map((s) => alertFor(s).level).toSet(), AlertLevel.values.toSet());
    expect(mostSerious(all), AlertLevel.seeDoctor);
  });
}
