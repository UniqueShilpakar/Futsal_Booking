import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

const _configuredApiBaseUrl = String.fromEnvironment('API');

String get _defaultApiBaseUrl =>
    Platform.isAndroid ? 'http://10.0.2.2:8080' : 'http://127.0.0.1:8080';

String get _apiBaseUrl =>
    _configuredApiBaseUrl.isEmpty ? _defaultApiBaseUrl : _configuredApiBaseUrl;

final dio = Dio(
  BaseOptions(
    baseUrl: _apiBaseUrl,
    connectTimeout: const Duration(seconds: 8),
    receiveTimeout: const Duration(seconds: 8),
    headers: const {'Accept': 'application/json'},
  ),
);

String currentRole = 'player';
String currentEmail = '';
String? sessionToken;
const _secureStorage = FlutterSecureStorage();
const _sessionStorageKey = 'futsal_session';

Future<bool> restoreSession() async {
  final storedSession = await _secureStorage.read(key: _sessionStorageKey);
  if (storedSession == null) return false;

  final data = Map<String, dynamic>.from(
    jsonDecode(storedSession) as Map,
  );
  final token = data['token'];
  final role = data['role'];
  final email = data['email'];
  if (token is! String ||
      token.isEmpty ||
      role is! String ||
      !{'player', 'owner'}.contains(role) ||
      email is! String ||
      email.isEmpty) {
    await clearSession();
    return false;
  }

  sessionToken = token;
  currentRole = role;
  currentEmail = email;
  dio.options.headers['Authorization'] = 'Bearer $token';
  return true;
}

Future<void> setSession({
  required String token,
  required String role,
  required String email,
}) async {
  final normalizedEmail = email.trim().toLowerCase();
  await _secureStorage.write(
    key: _sessionStorageKey,
    value: jsonEncode({
      'token': token,
      'role': role,
      'email': normalizedEmail,
    }),
  );
  sessionToken = token;
  currentRole = role;
  currentEmail = normalizedEmail;
  dio.options.headers['Authorization'] = 'Bearer $token';
}

Future<void> clearSession() async {
  await _secureStorage.delete(key: _sessionStorageKey);
  sessionToken = null;
  currentRole = 'player';
  currentEmail = '';
  dio.options.headers.remove('Authorization');
}

String errorText(Object error) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map && data['error'] is String) {
      return data['error'] as String;
    }
    if (error.response == null) {
      return 'Cannot reach the server. Check your connection and try again.';
    }
  }
  return 'Something went wrong. Please try again.';
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

Future<void> runWithError(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
  } catch (error) {
    if (context.mounted) showMessage(context, errorText(error));
  }
}
