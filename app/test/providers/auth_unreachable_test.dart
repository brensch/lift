import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:grpc/grpc.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/auth.pbgrpc.dart';
import 'package:schlift/gen/workout/v1/workout.pbgrpc.dart';
import 'package:schlift/providers/auth_provider.dart';
import 'package:schlift/services/auth_service.dart' show AuthService;
import 'package:schlift/services/grpc_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Signs anyone in, or (silent) never answers.
class _Auth extends AuthServiceBase {
  bool silent = false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  Future<AuthResponse> testLogin(ServiceCall call, TestLoginRequest request) =>
      silent
      ? Completer<AuthResponse>().future
      : Future.value(
          AuthResponse(
            sessionToken: 'token',
            userId: 'user-1',
            username: request.username,
          ),
        );
}

/// A profile that never comes.
class _User extends UserServiceBase {
  /// The profile was asked for.
  final asked = Completer<void>();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  Future<GetUserResponse> getUser(ServiceCall call, GetUserRequest request) {
    if (!asked.isCompleted) asked.complete();
    return Completer<GetUserResponse>().future;
  }
}

/// A server that takes calls and doesn't answer: signing in ends, one way
/// or the other.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Server server;
  late _Auth service;
  late _User user;

  Future<AuthProvider> provider({Duration? deadline}) async {
    SharedPreferences.setMockInitialValues({});
    service = _Auth();
    server = Server.create(services: [service, user = _User()]);
    await server.serve(address: 'localhost', port: 0);
    final client = GrpcClient(
      host: 'localhost',
      port: server.port!,
      deadline: deadline ?? DeadlineInterceptor.standard,
    );
    addTearDown(() async {
      await client.channel.terminate();
      await server.shutdown();
    });
    return AuthProvider(
      authService: AuthService(grpcClient: client),
      grpcClient: client,
    );
  }

  test('signed in without waiting for the profile', () async {
    final auth = await provider();
    await auth.testLogin('lifter').timeout(const Duration(seconds: 5));
    expect(auth.isLoggedIn, isTrue);
    expect(auth.isLoading, isFalse);
    await user.asked.future;
  });

  test('a sign-in never answered ends in words, and can be tried '
      'again', () async {
    final auth = await provider(deadline: const Duration(milliseconds: 300));
    service.silent = true;
    await auth.testLogin('lifter').timeout(const Duration(seconds: 5));
    expect(auth.isLoggedIn, isFalse);
    expect(auth.isLoading, isFalse);
    expect(auth.error, copy.errors.offline);

    service.silent = false;
    await auth.testLogin('lifter').timeout(const Duration(seconds: 5));
    expect(auth.isLoggedIn, isTrue);
    expect(auth.error, isNull);
    await user.asked.future;
  });
}
