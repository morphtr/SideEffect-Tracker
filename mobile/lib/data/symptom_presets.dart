/// Ready-made symptom buttons for the diary: (button text, SIDER term).
/// Every term exists in the SIDER 4.1 database, so it can be checked
/// directly against the user's medicines without asking Gemini.
const symptomPresets = <(String, String)>[
  ('Headache', 'Headache'),
  ('Dizziness', 'Dizziness'),
  ('Nausea', 'Nausea'),
  ('Vomiting', 'Vomiting'),
  ('Stomach pain', 'Abdominal pain'),
  ('Diarrhoea', 'Diarrhoea'),
  ('Constipation', 'Constipation'),
  ('Heartburn', 'Dyspepsia'),
  ('Tiredness', 'Fatigue'),
  ('Trouble sleeping', 'Insomnia'),
  ('Rash', 'Rash'),
  ('Itching', 'Pruritus'),
  ('Dry mouth', 'Dry mouth'),
  ('Muscle pain', 'Myalgia'),
  ('Cough', 'Cough'),
  ('Fast heartbeat', 'Palpitations'),
];

/// Warning signs: shown in their own row, they always give a
/// "Serious Warning" on the report (see logic/alert_rules.dart).
const warningPresets = <(String, String)>[
  ('Chest pain', 'Chest pain'),
  ('Shortness of breath', 'Dyspnoea'),
  ('Swollen face or lips', 'Angioedema'),
  ('Fainting', 'Syncope'),
];

/// Button text for a SIDER term ("Abdominal pain" -> "Stomach pain").
String presetLabel(String term) {
  for (final (label, t) in [...symptomPresets, ...warningPresets]) {
    if (t == term) return label;
  }
  return term;
}
