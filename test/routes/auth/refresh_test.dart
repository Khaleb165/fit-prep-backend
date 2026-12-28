import 'dart:convert';
import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:fit_prep_backend/controllers/auth_controller.dart';
import 'package:fit_prep_backend/repositories/user_repository.dart';
import 'package:fit_prep_backend/services/auth_service.dart';
import 'package:fit_prep_backend/utils/hashing.dart';
import 'package:fit_prep_backend/utils/jwt.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../routes/auth/logout.dart' as logout_route;
import '../../../routes/auth/refresh.dart' as refresh_route;

class MockContext extends Mock implements RequestContext {}

void main() {
  test('refresh and logout rotate and revoke the returned token', () async {
    final service = AuthService(
      userRepository: InMemoryUserRepository(),
      passwordHasher: const BCryptPasswordHasher(logRounds: 4),
      jwtService: const JwtService(config: JwtConfig(secret: 'test-secret')),
    );
    final login = await service.register(
      username: 'athlete',
      email: 'a@example.com',
      password: 'secret1',
    );
    final context = MockContext();
    when(
      () => context.read<AuthController>(),
    ).thenReturn(const AuthController());
    when(() => context.read<AuthService>()).thenReturn(service);
    void request(String token) {
      when(() => context.request).thenReturn(
        Request.post(
          Uri.parse('http://localhost/auth/refresh'),
          headers: {'content-type': ContentType.json.value},
          body: jsonEncode({'refresh_token': token}),
        ),
      );
    }

    request(login.refreshToken);
    final response = await refresh_route.onRequest(context);
    final data = jsonDecode(await response.body()) as Map<String, dynamic>;
    expect(response.statusCode, 200);
    expect(data['refresh_token'], isNot(login.refreshToken));
    request(login.refreshToken);
    expect((await refresh_route.onRequest(context)).statusCode, 401);
    request(data['refresh_token'] as String);
    expect((await logout_route.onRequest(context)).statusCode, 200);
    expect((await refresh_route.onRequest(context)).statusCode, 401);
  });
}
