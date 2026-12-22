import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class OneSignalDeliveryException implements Exception {
  const OneSignalDeliveryException(this.message);

  final String message;

  @override
  String toString() => message;
}

class OneSignalDeliveryResult {
  const OneSignalDeliveryResult({required this.targetedViewerCount});

  final int targetedViewerCount;
}

class OneSignalDeliveryService {
  OneSignalDeliveryService._();

  static final instance = OneSignalDeliveryService._();
  static const _endpoint = String.fromEnvironment(
    'ASSIGNMENT_DELIVERY_ENDPOINT',
  );
  static const _legacyEndpoint = String.fromEnvironment(
    'ONESIGNAL_ASSIGNMENT_NOTIFY_ENDPOINT',
  );
  static final _client = http.Client();

  Future<OneSignalDeliveryResult> deliverAssignment(
    String historyId,
  ) async {
    final endpoint = _endpoint.isNotEmpty ? _endpoint : _legacyEndpoint;
    final uri = Uri.tryParse(endpoint);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw const OneSignalDeliveryException(
        'មិនទាន់កំណត់ Cloudflare Worker URL ទេ។',
      );
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw const OneSignalDeliveryException(
        'សូមចូលគណនី Firebase ឡើងវិញ មុនពេលផ្ញើ OneSignal។',
      );
    }

    late final String idToken;
    try {
      final token = await user.getIdToken();
      if (token == null || token.isEmpty) {
        throw const OneSignalDeliveryException(
          'មិនអាចទទួល Firebase authentication token បានទេ។',
        );
      }
      idToken = token;
    } on FirebaseAuthException catch (error) {
      throw OneSignalDeliveryException(
        'Firebase authentication បរាជ័យ (${error.code})។',
      );
    }

    late final http.Response response;
    try {
      response = await _client
          .post(
            uri,
            headers: {
              'Authorization': 'Bearer $idToken',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'historyId': historyId,
              'provider': 'onesignal',
            }),
          )
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const OneSignalDeliveryException(
        'Cloudflare Worker មិនបានឆ្លើយតបទាន់ពេលទេ។',
      );
    } on http.ClientException catch (error) {
      throw OneSignalDeliveryException(
        'មិនអាចភ្ជាប់ទៅ Cloudflare Worker បានទេ៖ ${error.message}',
      );
    }

    final responseBody = _decodeResponse(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final errorCode = responseBody?['error'];
      final details = switch (errorCode) {
        'worker_not_configured' =>
          'Cloudflare Worker មិនទាន់កំណត់ OneSignal បានត្រឹមត្រូវ។',
        'owner_or_admin_required' =>
          'មានតែ Owner/Admin ដែលអាចផ្ញើ OneSignal បានទេ។',
        _ => errorCode is String ? errorCode : null,
      };
      throw OneSignalDeliveryException(
        'OneSignal delivery បរាជ័យ '
        '(HTTP ${response.statusCode}${details == null ? '' : ': $details'})។',
      );
    }

    final count = responseBody?['targetedViewerCount'];
    if (count is! int || count < 0) {
      throw const OneSignalDeliveryException(
        'Cloudflare Worker បានត្រឡប់លទ្ធផល OneSignal មិនត្រឹមត្រូវ។',
      );
    }
    return OneSignalDeliveryResult(targetedViewerCount: count);
  }

  static Map<String, dynamic>? _decodeResponse(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }
}
