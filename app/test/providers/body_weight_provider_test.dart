import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart' show User;
import 'package:schlift/providers/auth_provider.dart';
import 'package:schlift/providers/body_weight_provider.dart';
import 'package:schlift/services/auth_service.dart';
import 'package:schlift/services/grpc_client.dart';

import '../support/provider_harness.dart';

/// The account keeps every body weight; the profile's, set by an app from
/// before it did, is carried into it once.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderHarness h;
  late AuthProvider auth;
  late BodyWeightProvider bodyWeight;

  setUp(() async {
    h = await ProviderHarness.boot();
    final grpc = GrpcClient(host: '127.0.0.1', port: 1);
    auth = AuthProvider(
      authService: AuthService(grpcClient: grpc),
      grpcClient: grpc,
    );
    bodyWeight = BodyWeightProvider(h.service, auth);
  });

  tearDown(() => h.dispose());

  test("the profile's weight stands in, then is carried over once", () async {
    final setAtMs = DateTime.now().millisecondsSinceEpoch - 86400000;
    auth.setBodyWeightFrom(
      User(bodyWeightKg: 90, bodyWeightSetAtMs: Int64(setAtMs)),
    );
    expect(bodyWeight.kg, 90, reason: 'the profile, before the account');
    expect(bodyWeight.readings, isEmpty);

    // No Health here (a desktop test): only the carry-over happens.
    await bodyWeight.syncFromHealth();
    await bodyWeight.syncFromHealth();

    expect(bodyWeight.readings, hasLength(1));
    expect(bodyWeight.readings.single.measuredAtMs.toInt(), setAtMs);
    expect(bodyWeight.kg, 90);
  });

  test('a weight entered is the latest, and not carried back', () async {
    auth.setBodyWeightFrom(
      User(bodyWeightKg: 90, bodyWeightSetAtMs: Int64(1000)),
    );
    final now = DateTime.now().millisecondsSinceEpoch;
    await bodyWeight.enter(85, atMs: now);
    await bodyWeight.syncFromHealth();

    expect(bodyWeight.kg, 85);
    expect(bodyWeight.readings, hasLength(1), reason: "the profile's is older");
  });
}
