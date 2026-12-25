import '../../../core/network/api_client.dart';

class AuthRepository {
  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    final response = await dio.post(
      '/login',
      data: {'email': email, 'password': password},
    );
    _saveSession(response.data, email);
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
    required String role,
  }) async {
    final response = await dio.post(
      '/register',
      data: {
        'name': name,
        'email': email,
        'password': password,
        'role': role,
      },
    );
    _saveSession(response.data, email);
  }

  void _saveSession(dynamic response, String email) {
    final data = Map<String, dynamic>.from(response as Map);
    setSession(
      token: data['token'] as String,
      role: data['role'] as String,
      email: email.trim().toLowerCase(),
    );
  }
}
