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
  ('High fever', 'Hyperpyrexia'),
];

/// The sentence a button adds to the diary note, so a few taps write the
/// note for the user. Each sentence is understood by the offline word list
/// (and by Gemini) as the same symptom as the button.
const presetPhrases = <String, String>{
  'Headache': 'I have a headache.',
  'Dizziness': 'I feel dizzy.',
  'Nausea': 'I feel sick to my stomach.',
  'Vomiting': 'I am vomiting.',
  'Abdominal pain': 'My stomach hurts.',
  'Diarrhoea': 'I have diarrhoea.',
  'Constipation': 'I am constipated.',
  'Dyspepsia': 'I have heartburn.',
  'Fatigue': 'I feel tired.',
  'Insomnia': 'I cannot sleep.',
  'Rash': 'I have a rash.',
  'Pruritus': 'My skin is itchy.',
  'Dry mouth': 'My mouth is dry.',
  'Myalgia': 'My muscles hurt.',
  'Cough': 'I have a cough.',
  'Palpitations': 'My heart is racing.',
  'Chest pain': 'I have chest pain.',
  'Dyspnoea': 'I am short of breath.',
  'Angioedema': 'I have a swollen face or swollen lips.',
  'Syncope': 'I fainted.',
  'Hyperpyrexia': 'I have a high fever.',
};

/// Button text for a SIDER term ("Abdominal pain" -> "Stomach pain").
String presetLabel(String term) {
  for (final (label, t) in [...symptomPresets, ...warningPresets]) {
    if (t == term) return label;
  }
  return term;
}
