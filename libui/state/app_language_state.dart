import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppLanguage {
  khmer('km', 'ខ្មែរ'),
  english('en', 'English');

  const AppLanguage(this.code, this.label);

  final String code;
  final String label;

  static AppLanguage fromCode(Object? code) => AppLanguage.values.firstWhere(
        (language) => language.code == code,
        orElse: () => AppLanguage.khmer,
      );
}

class AppLanguageState extends ChangeNotifier {
  AppLanguageState({required this.userId});

  final String userId;
  static const _preferencePrefix = 'appLanguage.';

  AppLanguage _language = AppLanguage.khmer;
  AppLanguage get language => _language;
  Object? loadError;

  Future<void> load() async {
    final preferences = SharedPreferencesAsync();
    final cachedCode = await preferences.getString('$_preferencePrefix$userId');
    if (cachedCode != null) {
      _language = AppLanguage.fromCode(cachedCode);
      notifyListeners();
    }

    try {
      final profile = await FirebaseFirestore.instance
          .collection('authorized_users')
          .doc(userId)
          .get(const GetOptions(source: Source.serverAndCache));
      final language = AppLanguage.fromCode(profile.data()?['language']);
      _language = language;
      await preferences.setString(
        '$_preferencePrefix$userId',
        language.code,
      );
      loadError = null;
      notifyListeners();
    } catch (error, stackTrace) {
      loadError = error;
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'App language settings',
        ),
      );
      notifyListeners();
    }
  }

  Future<void> setLanguage(AppLanguage language) async {
    if (_language == language) return;

    await FirebaseFirestore.instance
        .collection('authorized_users')
        .doc(userId)
        .update({'language': language.code});
    await SharedPreferencesAsync().setString(
      '$_preferencePrefix$userId',
      language.code,
    );
    _language = language;
    notifyListeners();
  }
}
