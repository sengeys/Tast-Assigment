import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';

import 'notification_service.dart';

class OneSignalService {
  OneSignalService._();

  static final OneSignalService instance = OneSignalService._();
  static const String _appId = '2deda895-d087-40cb-87b9-6e8c0af1481a';

  Future<void> _identityQueue = Future<void>.value();
  String? _externalId;
  bool _hasObservedAuthState = false;
  bool _initialized = false;
  bool _pushPermissionRequestClaimed = false;

  bool get _supportsPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> initialize() async {
    if (_initialized) return;
    if (!_supportsPlatform) {
      _initialized = true;
      return;
    }

    if (kDebugMode) {
      await OneSignal.Debug.setLogLevel(OSLogLevel.verbose);
    }
    await OneSignal.initialize(_appId);
    OneSignal.Notifications.addForegroundWillDisplayListener((event) {
      _recordNotification(event.notification);
    });
    OneSignal.Notifications.addClickListener((event) {
      _recordNotification(event.notification);
    });

    FirebaseAuth.instance.authStateChanges().listen(
      (user) => _queueIdentity(user?.uid),
      onError: (Object error, StackTrace stackTrace) {
        _reportError(error, stackTrace);
      },
    );
    _initialized = true;
  }

  void _recordNotification(OSNotification notification) {
    unawaited(
      NotificationService.instance
          .recordPushNotification(
            id: notification.notificationId,
            title: notification.title ?? 'Notification',
            body: notification.body ?? '',
            data: notification.additionalData,
          )
          .catchError(_reportError),
    );
  }

  Future<bool> requestPushPermission() {
    if (!_supportsPlatform) return Future.value(false);
    return OneSignal.Notifications.requestPermission(true);
  }

  bool claimPushPermissionRequest() {
    if (!_supportsPlatform || _pushPermissionRequestClaimed) return false;
    _pushPermissionRequestClaimed = true;
    return true;
  }

  Future<void> addEmail(String email) => OneSignal.User.addEmail(email);

  Future<void> addSmsNumber(String number) => OneSignal.User.addSms(number);

  Future<void> setTag(String key, String value) =>
      OneSignal.User.addTagWithKey(key, value);

  Future<void> setLogLevel(OSLogLevel level) =>
      OneSignal.Debug.setLogLevel(level);

  void _queueIdentity(String? externalId) {
    _identityQueue = _identityQueue.then<void>((_) async {
      if (_hasObservedAuthState && externalId == _externalId) return;

      if (externalId == null) {
        await OneSignal.logout();
      } else {
        await OneSignal.login(externalId);
      }

      _externalId = externalId;
      _hasObservedAuthState = true;
    }).catchError((Object error, StackTrace stackTrace) {
      _reportError(error, stackTrace);
    });
  }

  void _reportError(Object error, StackTrace stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'OneSignal service',
      ),
    );
  }
}
