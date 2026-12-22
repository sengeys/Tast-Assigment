# task_assignment

The app stores assignments and settings locally in SQLite and does not
require an account or an internet connection. Existing notification and theme
settings are copied from SharedPreferences into SQLite on first launch after
the update; the legacy values remain available for rollback.

Assignments and templates can contain multiple dates and time slots. They
are stored in SQLite, conflicts are checked for every slot, and enabled
reminders are scheduled for each upcoming slot. Statistics count an
assignment once within the selected period.

A new Flutter project.

## Getting Started

Building requires Flutter 3.47 or newer and Dart 3.10 or newer; the currently
locked dependencies require Dart 3.13 or newer. Android builds use the
Android Gradle Plugin's built-in Kotlin support.

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
