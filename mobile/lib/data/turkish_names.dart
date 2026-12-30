/// Turkish names of the active ingredients, and brands sold in Turkey that the
/// backend list (tr_equivalents.json) does not have yet.
///
/// Only names are here: side effects and warnings always come from the backend.
library;

/// Active ingredient (database name) -> Turkish name.
const _turkish = {
  'acetaminophen': 'parasetamol',
  'allopurinol': 'allopurinol',
  'alprazolam': 'alprazolam',
  'amlodipine': 'amlodipin',
  'amoxicillin': 'amoksisilin',
  'apixaban': 'apiksaban',
  'ascorbic acid': 'askorbik asit (C vitamini)',
  'aspirin': 'asetilsalisilik asit',
  'atorvastatin': 'atorvastatin',
  'azithromycin': 'azitromisin',
  'betahistine': 'betahistin',
  'bisoprolol': 'bisoprolol',
  'caffeine': 'kafein',
  'carbamazepine': 'karbamazepin',
  'cefuroxime': 'sefuroksim',
  'cetirizine': 'setirizin',
  'chlorpheniramine': 'klorfeniramin',
  'ciprofloxacin': 'siprofloksasin',
  'clarithromycin': 'klaritromisin',
  'clavulanate': 'klavulanat',
  'clopidogrel': 'klopidogrel',
  'colchicine': 'kolşisin',
  'dapagliflozin': 'dapagliflozin',
  'desloratadine': 'desloratadin',
  'diazepam': 'diazepam',
  'diclofenac': 'diklofenak',
  'digoxin': 'digoksin',
  'doxycycline': 'doksisiklin',
  'duloxetine': 'duloksetin',
  'empagliflozin': 'empagliflozin',
  'enalapril': 'enalapril',
  'escitalopram': 'essitalopram',
  'esomeprazole': 'esomeprazol',
  'etodolac': 'etodolak',
  'famotidine': 'famotidin',
  'fexofenadine': 'feksofenadin',
  'fluoxetine': 'fluoksetin',
  'flurbiprofen': 'flurbiprofen',
  'furosemide': 'furosemid',
  'gabapentin': 'gabapentin',
  'gliclazide': 'gliklazid',
  'ibuprofen': 'ibuprofen',
  'insulin': 'insülin',
  'isotretinoin': 'izotretinoin',
  'ketoprofen': 'ketoprofen',
  'lamotrigine': 'lamotrijin',
  'lansoprazole': 'lansoprazol',
  'levetiracetam': 'levetirasetam',
  'levocetirizine': 'levosetirizin',
  'levothyroxine': 'levotiroksin',
  'loratadine': 'loratadin',
  'losartan': 'losartan',
  'metformin': 'metformin',
  'methylphenidate': 'metilfenidat',
  'methylprednisolone': 'metilprednizolon',
  'metoclopramide': 'metoklopramid',
  'metoprolol': 'metoprolol',
  'metronidazole': 'metronidazol',
  'montelukast': 'montelukast',
  'morphine': 'morfin',
  'naproxen': 'naproksen',
  'omeprazole': 'omeprazol',
  'ondansetron': 'ondansetron',
  'pantoprazole': 'pantoprazol',
  'penicillin': 'penisilin',
  'prednisolone': 'prednizolon',
  'pregabalin': 'pregabalin',
  'pseudoephedrine': 'psödoefedrin',
  'quetiapine': 'ketiapin',
  'ramipril': 'ramipril',
  'rivaroxaban': 'rivaroksaban',
  'rosuvastatin': 'rosuvastatin',
  'salbutamol': 'salbutamol',
  'sertraline': 'sertralin',
  'sildenafil': 'sildenafil',
  'sitagliptin': 'sitagliptin',
  'spironolactone': 'spironolakton',
  'tramadol': 'tramadol',
  'valsartan': 'valsartan',
  'venlafaxine': 'venlafaksin',
  'warfarin': 'varfarin',
};

/// Brand -> active ingredient. One-ingredient medicines only.
const _brands = {
  'Arveles': 'dexketoprofen',
  'Beloc': 'metoprolol',
  'Cipralex': 'escitalopram',
  'Claritin': 'loratadine',
  'Claritine': 'loratadine',
  'Concerta': 'methylphenidate',
  'Concor': 'bisoprolol',
  'Cymbalta': 'duloxetine',
  'Diamicron': 'gliclazide',
  'Diovan': 'valsartan',
  'Dolorex': 'diclofenac',
  'Eliquis': 'apixaban',
  'Euthyrox': 'levothyroxine',
  'Flagyl': 'metronidazole',
  'Forziga': 'dapagliflozin',
  'Januvia': 'sitagliptin',
  'Jardiance': 'empagliflozin',
  'Keppra': 'levetiracetam',
  'Lamictal': 'lamotrigine',
  'Lasix': 'furosemide',
  'Levotiron': 'levothyroxine',
  'Lyrica': 'pregabalin',
  'Neurontin': 'gabapentin',
  'Ritalin': 'methylphenidate',
  'Roaccutane': 'isotretinoin',
  'Seroquel': 'quetiapine',
  'Tegretol': 'carbamazepine',
  'Telfast': 'fexofenadine',
  'Viagra': 'sildenafil',
  'Xanax': 'alprazolam',
  'Xarelto': 'rivaroxaban',
  'Xyzal': 'levocetirizine',
  'Zofran': 'ondansetron',
};

/// Real medicines that the database does not have. Without this list the
/// spelling correction finds a different medicine with a similar name
/// (metamizole -> methimazole, calcium carbonate -> lithium carbonate).
const _notInDatabase = {
  'novalgin',
  'metamizol',
  'metamizole',
  'dipyrone',
  'rennie',
  'calcium carbonate',
  'kalsiyum karbonat',
};

/// Lower case that also works for Turkish letters (İ, I, ı -> i).
String _key(String s) =>
    s.trim().replaceAll(RegExp('[İIı]'), 'i').toLowerCase().replaceAll('\u0307', '');

final _toDatabase = {
  for (final e in _turkish.entries) _key(e.value): e.key,
  for (final e in _brands.entries) _key(e.key): e.value,
  'paracetamol': 'acetaminophen',
  'c vitamini': 'ascorbic acid',
  'vitamin c': 'ascorbic acid',
};

/// "Xarelto" -> "rivaroxaban", "Parasetamol" -> "acetaminophen". Other names
/// are returned as they are: the backend knows them or says "not found".
String databaseName(String name) => _toDatabase[_key(name)] ?? name.trim();

bool isMissingFromDatabase(String name) => _notInDatabase.contains(_key(name));

/// Turkish name of an active ingredient, or null.
String? turkishName(String ingredient) => _turkish[_key(ingredient)];

/// The Turkish name to show next to [shown], or null when it adds nothing.
String? turkishNameBeside(String shown, String? ingredient) {
  final tr = ingredient == null ? null : turkishName(ingredient);
  return tr == null || _key(tr) == _key(shown) ? null : tr;
}

/// Brands of [ingredient] in our own list.
List<String> extraBrandsOf(String ingredient) => [
      for (final e in _brands.entries)
        if (e.value == _key(ingredient) && e.key != 'Claritine') e.key,
    ];
