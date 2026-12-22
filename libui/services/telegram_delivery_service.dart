import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class TelegramDeliveryException implements Exception {
  const TelegramDeliveryException(this.message);

  final String message;

  @override
  String toString() => message;
}

class TelegramDeliveryResult {
  const TelegramDeliveryResult({required this.chatCount});

  final int chatCount;
}

class TelegramDeliveryService {
  TelegramDeliveryService._();

  static final instance = TelegramDeliveryService._();
  static const _endpoint = String.fromEnvironment(
    'ASSIGNMENT_DELIVERY_ENDPOINT',
  );
  static const _legacyEndpoint = String.fromEnvironment(
    'ONESIGNAL_ASSIGNMENT_NOTIFY_ENDPOINT',
  );
  static final _client = http.Client();

  Future<TelegramDeliveryResult> deliverAssignment(
    String historyId,
  ) async {
    final endpoint = _endpoint.isNotEmpty ? _endpoint : _legacyEndpoint;
    final uri = Uri.tryParse(endpoint);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw const TelegramDeliveryException(
        'មិនទាន់កំណត់ Cloudflare Worker URL ទេ។',
      );
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw const TelegramDeliveryException(
        'សូមចូលគណនី Firebase ឡើងវិញ មុនពេលផ្ញើ Telegram។',
      );
    }

    late final String idToken;
    try {
      final token = await user.getIdToken();
      if (token == null || token.isEmpty) {
        throw const TelegramDeliveryException(
          'មិនអាចទទួល Firebase authentication token បានទេ។',
        );
      }
      idToken = token;
    } on FirebaseAuthException catch (error) {
      throw TelegramDeliveryException(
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
              'provider': 'telegram',
            }),
          )
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const TelegramDeliveryException(
        'Cloudflare Worker មិនបានឆ្លើយតបទាន់ពេលទេ។',
      );
    } on http.ClientException catch (error) {
      throw TelegramDeliveryException(
        'មិនអាចភ្ជាប់ទៅ Cloudflare Worker បានទេ៖ ${error.message}',
      );
    }

    final responseBody = _decodeResponse(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final errorCode = responseBody?['error'];
      final details = switch (errorCode) {
        'worker_not_configured' =>
          'Cloudflare Worker មិនទាន់កំណត់ Telegram បានត្រឹមត្រូវ។',
        'owner_or_admin_required' =>
          'មានតែ Owner/Admin ដែលអាចផ្ញើ Telegram បានទេ។',
        'telegram_rejected_message' => 'សូមពិនិត្យ Bot Token និង Chat ID។',
        _ => errorCode is String ? errorCode : null,
      };
      throw TelegramDeliveryException(
        'Telegram delivery បរាជ័យ '
        '(HTTP ${response.statusCode}${details == null ? '' : ': $details'})។',
      );
    }

    final count = responseBody?['telegramChatCount'];
    if (count is! int || count < 0) {
      throw const TelegramDeliveryException(
        'Cloudflare Worker បានត្រឡប់លទ្ធផល Telegram មិនត្រឹមត្រូវ។',
      );
    }
    return TelegramDeliveryResult(chatCount: count);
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
