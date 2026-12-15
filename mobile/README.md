# SideEffect Tracker — Student 3 (Mobile app developer and tester)

Weeks 1–6 of the weekly plan. Built with Flutter 3.50.1, tested on an Android 16 (API 36) emulator (Pixel 8).

| Week | Task (from plan) | What was done | Files | Screenshot |
|---|---|---|---|---|
| 1 | Install Flutter + Android emulator, complete the "first app" codelab | Flutter SDK + Android Studio/emulator set up. Official codelab app (*namer_app*) built: random word pairs, Like, Next, Favorites page, NavigationRail. | `mobile/week1_codelab_namer_app/lib/main.dart`, `mobile/week1_codelab_namer_app/test/widget_test.dart` | `mobile/week1_codelab_namer_app/screenshots/1_week1_codelab.png` |
| 2 | Sketch 3 screens; medicine list screen (add/delete, no backend) | Sketches of Medicines / Diary / Report screens. Medicine list: add (name + optional dose), duplicate check, delete with UNDO, saved on the phone. App shell with bottom navigation; Report screen is a placeholder. | `mobile/docs/screen_sketches.png`, `mobile/lib/main.dart`, `mobile/lib/screens/home_shell.dart`, `mobile/lib/screens/medicine_list_screen.dart`, `mobile/lib/screens/report_screen.dart`, `mobile/lib/models/medicine.dart`, `mobile/lib/services/local_storage.dart`, `mobile/lib/utils/date_format.dart` | `mobile/screenshots/2_week2_medicines.png` |
| 3 | Diary screen: write note, save with date, list past notes (stored on phone) | Diary: write a note, pick the day, Save; past notes listed newest first with date + time; delete with UNDO; data stays after the app is closed. Widget tests for both screens. | `mobile/lib/screens/diary_screen.dart`, `mobile/lib/models/diary_entry.dart`, `mobile/test/widget_test.dart` | `mobile/screenshots/3_week3_diary.png` |
| 4 | Report screen with dummy data; alert rules (common vs. rare; red-flag symptoms that need a doctor) | Report screen: summary banner + one coloured card per symptom (see a doctor / rare / known, frequency unknown / common / not a known side effect). Alert rules in code + as a table, (i) button shows the table in the app. Unit tests for every rule. | `mobile/lib/screens/report_screen.dart`, `mobile/lib/logic/alert_rules.dart`, `mobile/lib/models/report.dart`, `mobile/lib/data/demo_report.dart`, `mobile/lib/widgets/report_widgets.dart`, `mobile/docs/alert_rules.md`, `mobile/test/alert_rules_test.dart` | `mobile/screenshots/4_week4_report.png` |

## Run

```
cd mobile                      # or: cd mobile/week1_codelab_namer_app
flutter pub get
flutter run                    # with the Android emulator running
flutter analyze
flutter test
```

Data is stored locally with `shared_preferences`; there are no backend calls yet (planned for Weeks 5–6).
Alert rules table: `mobile/docs/alert_rules.md`.
