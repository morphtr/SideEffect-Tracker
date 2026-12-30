# SideEffect Tracker — Student 3 (Mobile app developer and tester)

Weeks 1–6 of the weekly plan (Week 5 = mid-point demo). Built with Flutter 3.50.1, tested on an Android 16 (API 36) emulator (Pixel 8) and in Chrome; Week 5 tested against Student 1's real API with the SIDER 4.1 data.

| Week | Task (from plan) | What was done | Files | Screenshot |
|---|---|---|---|---|
| 1 | Install Flutter + Android emulator, complete the "first app" codelab | Flutter SDK + Android Studio/emulator set up. Official codelab app (*namer_app*) built: random word pairs, Like, Next, Favorites page, NavigationRail. | `mobile/week1_codelab_namer_app/lib/main.dart`, `mobile/week1_codelab_namer_app/test/widget_test.dart` | `mobile/week1_codelab_namer_app/screenshots/1_week1_codelab.png` |
| 2 | Sketch 3 screens; medicine list screen (add/delete, no backend) | Sketches of Medicines / Diary / Report screens. Medicine list: add (name + optional dose), duplicate check, delete with UNDO, saved on the phone. App shell with bottom navigation; Report screen is a placeholder. | `mobile/docs/screen_sketches.png`, `mobile/lib/main.dart`, `mobile/lib/screens/home_shell.dart`, `mobile/lib/screens/medicine_list_screen.dart`, `mobile/lib/screens/report_screen.dart`, `mobile/lib/models/medicine.dart`, `mobile/lib/services/local_storage.dart`, `mobile/lib/utils/date_format.dart` | `mobile/screenshots/2_week2_medicines.png` |
| 3 | Diary screen: write note, save with date, list past notes (stored on phone) | Diary: write a note, pick the day, Save; past notes listed newest first with date + time; delete with UNDO; data stays after the app is closed. Widget tests for both screens. | `mobile/lib/screens/diary_screen.dart`, `mobile/lib/models/diary_entry.dart`, `mobile/test/widget_test.dart` | `mobile/screenshots/3_week3_diary.png` |
| 4 | Report screen with dummy data; alert rules (common vs. rare; red-flag symptoms that need a doctor) | Report screen: summary banner + one coloured card per symptom (see a doctor / rare / known, frequency unknown / common / not a known side effect). Alert rules in code + as a table, (i) button shows the table in the app. Unit tests for every rule. | `mobile/lib/screens/report_screen.dart`, `mobile/lib/logic/alert_rules.dart`, `mobile/lib/models/report.dart`, `mobile/lib/data/demo_report.dart`, `mobile/lib/widgets/report_widgets.dart`, `mobile/docs/alert_rules.md`, `mobile/test/alert_rules_test.dart` | `mobile/screenshots/4_week4_report.png` |
| 5 | Connect the medicine list screen to the backend so it uses real drug data | Adding a medicine calls `GET /drugs/{name}/side-effects` (Student 1's API): the name is checked in SIDER, spelling mistakes are corrected (*asprin* → *Aspirin*), unknown names are refused, the number of known side effects is shown. Tapping a medicine lists all its real side effects with frequency (green = common, orange = rare) and a search box. If the server is offline the medicine can be added and checked later. Tested against the real API with the SIDER 4.1 data; widget tests use a fake backend. | `mobile/lib/services/api_client.dart`, `mobile/lib/models/drug_info.dart`, `mobile/lib/models/medicine.dart`, `mobile/lib/screens/medicine_list_screen.dart`, `mobile/lib/screens/medicine_detail_screen.dart`, `mobile/test/fake_backend.dart`, `mobile/test/widget_test.dart` | `mobile/screenshots/5_week5_medicines_real_data.png`, `mobile/screenshots/5_week5_side_effects.png`, `mobile/screenshots/5_week5_not_found.png` |
| 6 | Connect the diary to the backend + LLM; full flow note -> report (redesigned for clarity after the mid-point demo) | **Home**: the 3 main tasks as big cards in order (My Medicines -> Symptom Diary -> Side Effect Report), next step highlighted, safety warning at the top. **My Medicines**: name, dose, time, start date; add / edit / delete; details split into Common / Rare side effects (SIDER), clear message when no data. **Symptom Diary**: symptom buttons, severity 1-10, related medicine, start date + time, optional description, *Save and Analyze*. **Side Effect Report**: symptom buttons -> `POST /check-side-effects`, description -> `POST /analyze-note` (Gemini, Student 2; offline word list if Gemini is not available); cards *Serious Warning* (first, red *Seek Medical Attention*) / *Common* / *Rare* / *Unknown*, each with medicine, frequency, severity, next step; print / PDF. Sign-in (salted SHA-256, data per user), Demo Mode with sample data, User Testing form (5 questions, real answers only, CSV). | `mobile/lib/screens/home_screen.dart`, `mobile/lib/screens/diary_screen.dart`, `mobile/lib/screens/report_screen.dart`, `mobile/lib/screens/medicine_list_screen.dart`, `mobile/lib/screens/medicine_detail_screen.dart`, `mobile/lib/screens/feedback_screen.dart`, `mobile/lib/screens/login_screen.dart`, `mobile/lib/logic/note_analyzer.dart`, `mobile/lib/logic/alert_rules.dart`, `mobile/lib/data/symptom_presets.dart`, `mobile/lib/data/demo_data.dart`, `mobile/lib/services/auth_service.dart`, `mobile/test/widget_test.dart` | - |

## Run

From Week 5 the app needs Student 1's backend for the medicine list (see the main README, *Backend Setup*):

```
# 1) backend (repository root, on branch student1/backend-weeks-1-5)
python -m uvicorn backend.main:app --port 8000

# 2) app
cd mobile
flutter pub get
flutter run -d chrome          # or: flutter run (Android emulator)
```

Server address: Chrome uses `http://localhost:8000`, the Android emulator `http://10.0.2.2:8000`.
For a real phone on the same Wi-Fi: `flutter run --dart-define=API_URL=http://<PC-IP>:8000`.
If the server cannot be reached, a medicine can still be added (marked "Not checked yet") and checked later.

```
flutter analyze                # No issues found
flutter test                   # 17 tests, all pass (they use a fake backend, no server needed)
```

Medicines and diary notes are stored on the device with `shared_preferences`. The report screen still uses example data; it is connected to the backend in Week 6.
Alert rules table: `mobile/docs/alert_rules.md`.
