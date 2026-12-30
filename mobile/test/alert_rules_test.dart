import 'package:flutter_test/flutter_test.dart';

import 'package:sideeffect_tracker/data/demo_report.dart';
import 'package:sideeffect_tracker/logic/alert_rules.dart';
import 'package:sideeffect_tracker/models/report.dart';

SymptomResult symptom(String text, {String? term, List<DrugMatch> matches = const []}) =>
    SymptomResult(text: text, term: term, matches: matches);

const commonAspirin =
    DrugMatch(drug: 'aspirin', known: true, frequency: 'common', freqLower: 0.01, freqUpper: 1);

void main() {
  group('Serious Warning (safety list)', () {
    test('a common side effect can still be serious: seriousness wins', () {
      final a = alertFor(symptom('chest pain', term: 'Chest pain', matches: const [commonAspirin]));
      expect(a.level, AlertLevel.serious);
      expect(a.redFlag, 'Chest pain');
      // The card still says how common it is (judged separately).
      expect(a.frequency, contains('Common (1 or more in 100 people): Aspirin (common)'));
      expect(a.nextStep, contains('Seek medical attention'));
    });

    test('user words and new safety groups are checked', () {
      expect(alertFor(symptom("I can't breathe")).level, AlertLevel.serious);
      expect(redFlagOf(symptom('x', term: 'Dyspnoea')), 'Difficulty breathing');
      expect(redFlagOf(symptom('x', term: 'Anaphylactic shock')), 'Severe allergic reaction');
      expect(redFlagOf(symptom('x', term: 'Syncope')), 'Fainting');
      expect(redFlagOf(symptom('I was vomiting blood')), 'Serious bleeding');
      expect(redFlagOf(symptom('I have a high fever')), 'High fever');
      expect(redFlagOf(symptom('x', term: 'Hyperpyrexia')), 'High fever');
    });

    test('normal symptom is not on the safety list', () {
      expect(redFlagOf(symptom('dizzy', term: 'Dizziness')), isNull);
    });
  });

  group('Frequency (SIDER fractions)', () {
    test('numbers: >= 1 % is common, below is rare', () {
      expect(
          classifyFrequency(
              const DrugMatch(drug: 'a', known: true, freqLower: 0.03, freqUpper: 0.03)),
          FrequencyClass.common);
      expect(
          classifyFrequency(
              const DrugMatch(drug: 'a', known: true, freqLower: 0.001, freqUpper: 0.01)),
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

  group('Common / Rare / Unknown', () {
    test('rare wins when two medicines disagree; both are shown', () {
      final a = alertFor(symptom('dizzy', term: 'Dizziness', matches: const [
        DrugMatch(
            drug: 'aspirin',
            known: true,
            frequency: 'infrequent',
            freqLower: 0.001,
            freqUpper: 0.01),
        DrugMatch(
            drug: 'ibuprofen', known: true, frequency: '3%', freqLower: 0.03, freqUpper: 0.03),
      ]));
      expect(a.level, AlertLevel.rare);
      expect(a.medicines, 'Aspirin, Ibuprofen');
      expect(a.frequency, contains('Common (1 or more in 100 people): Ibuprofen (3%)'));
      expect(a.frequency, contains('Rare (less than 1 in 100 people): Aspirin (infrequent)'));
    });

    test('not listed for any medicine -> Unknown', () {
      final a = alertFor(symptom('knee', term: 'Arthralgia', matches: const [
        DrugMatch(drug: 'aspirin', known: false),
      ]));
      expect(a.level, AlertLevel.unknown);
      expect(a.medicines, 'None of your medicines lists this symptom');
    });

    test('listed without a frequency -> Unknown', () {
      final a = alertFor(symptom('headache', term: 'Headache', matches: const [
        DrugMatch(drug: 'ibuprofen', known: true, frequency: 'unknown'),
      ]));
      expect(a.level, AlertLevel.unknown);
      expect(a.frequency, contains('how often is not known'));
    });

    test('common side effect; a strong severity changes only the advice', () {
      final s = symptom('stomach', term: 'Abdominal pain', matches: const [commonAspirin]);
      expect(alertFor(s).level, AlertLevel.common);
      expect(alertFor(s, intensity: 9).level, AlertLevel.common);
      expect(alertFor(s, intensity: 9).nextStep, contains('You rated it 9/10'));
      expect(alertFor(s, intensity: 4).nextStep, isNot(contains('rated')));
    });

    test('advice never tells the user to stop or change a medicine', () {
      for (final s in [...demoReport.symptoms, demoRedFlag]) {
        final step = alertFor(s, intensity: 10).nextStep.toLowerCase();
        expect(step, isNot(contains('stop')));
        expect(step, isNot(contains('dose')));
      }
    });
  });

  test('demo report has no serious warning unless the example is added', () {
    expect(mostSerious(demoReport.symptoms), isNot(AlertLevel.serious));
    final all = [...demoReport.symptoms, demoRedFlag];
    // With the red-flag example every category appears.
    expect(all.map((s) => alertFor(s).level).toSet(), AlertLevel.values.toSet());
    expect(mostSerious(all), AlertLevel.serious);
  });
}
