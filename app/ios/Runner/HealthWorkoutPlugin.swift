import Flutter
import HealthKit

/// A finished workout into Apple Health, the "schlift/health_workout"
/// channel's `write` (`lib/services/health_service.dart`), as Android's
/// `health/HealthWorkout.kt` writes it into Health Connect.
///
/// Built with a workout builder, as HealthKit means a workout to be: the
/// session, the active energy it burned (over resting: what a workout's
/// calories are) and its heart rate, added as samples of the workout so
/// Health shows them with it. The samples go in one call, not one per beat.
/// The sync identifier is the workout's, so writing it again replaces it;
/// and a workout Health already holds isn't written again, so the app's
/// retry of a write it never heard back from (`lib/services/health_saves.dart`)
/// adds no copy, nor a second set of its samples.
/// One finished workout, as the channel sends it.
private struct FinishedWorkout {
    let id: String
    let start: Date
    let end: Date
    let title: String
    let activeKcal: Double
    let heartRateAtMs: [Int64]
    let heartRateBpm: [Int32]
}

public class HealthWorkoutPlugin: NSObject, FlutterPlugin {
    private let store = HKHealthStore()

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "schlift/health_workout",
            binaryMessenger: registrar.messenger()
        )
        registrar.addMethodCallDelegate(HealthWorkoutPlugin(), channel: channel)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        if call.method == "heartRateNeverAsked" {
            heartRateNeverAsked(result)
            return
        }
        guard call.method == "write" else {
            result(FlutterMethodNotImplemented)
            return
        }
        guard HKHealthStore.isHealthDataAvailable() else {
            result(FlutterError(code: "unavailable", message: "Health data is not available", details: nil))
            return
        }
        guard let args = call.arguments as? [String: Any],
              let workoutId = args["workoutId"] as? String,
              let startMs = (args["startMs"] as? NSNumber)?.doubleValue,
              let endMs = (args["endMs"] as? NSNumber)?.doubleValue,
              endMs > startMs
        else {
            result(FlutterError(code: "invalid_args", message: "Missing or bad workout", details: nil))
            return
        }
        let workout = FinishedWorkout(
            id: workoutId,
            start: Date(timeIntervalSince1970: startMs / 1000),
            end: Date(timeIntervalSince1970: endMs / 1000),
            title: args["title"] as? String ?? "",
            activeKcal: (args["activeKcal"] as? NSNumber)?.doubleValue ?? 0,
            heartRateAtMs: HealthWorkoutPlugin.int64s(args["heartRateAtMs"]),
            heartRateBpm: HealthWorkoutPlugin.int32s(args["heartRateBpm"])
        )
        if store.authorizationStatus(for: HKObjectType.workoutType()) != .sharingAuthorized {
            result(FlutterError(code: "denied", message: "Workouts may not be written", details: nil))
            return
        }
        Task {
            do {
                if try await self.holds(workout) {
                    result(true)
                    return
                }
                try await self.write(workout)
                result(true)
            } catch let error as HKError where HealthWorkoutPlugin.isDenied(error) {
                result(FlutterError(code: "denied", message: error.localizedDescription, details: nil))
            } catch {
                result(FlutterError(code: "write_failed", message: error.localizedDescription, details: nil))
            }
        }
    }

    /// Whether iOS would still show its sheet for reading the heart rate, which the
    /// watch app needs for its live one: the watch shares what is allowed here.
    private func heartRateNeverAsked(_ result: @escaping FlutterResult) {
        guard HKHealthStore.isHealthDataAvailable(),
              let heartRate = HKObjectType.quantityType(forIdentifier: .heartRate)
        else {
            result(false)
            return
        }
        store.getRequestStatusForAuthorization(toShare: [], read: [heartRate]) { status, _ in
            DispatchQueue.main.async { result(status == .shouldRequest) }
        }
    }

    /// A write Health refused for want of permission: asking again won't help.
    private static func isDenied(_ error: HKError) -> Bool {
        error.code == .errorAuthorizationDenied || error.code == .errorAuthorizationNotDetermined
    }

    private static func syncIdentifier(_ workout: FinishedWorkout) -> String {
        "schlift_workout_\(workout.id)"
    }

    /// Whether Health already holds this workout, written by an earlier try.
    private func holds(_ workout: FinishedWorkout) async throws -> Bool {
        let predicate = HKQuery.predicateForObjects(
            withMetadataKey: HKMetadataKeySyncIdentifier,
            allowedValues: [HealthWorkoutPlugin.syncIdentifier(workout)]
        )
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: HKObjectType.workoutType(),
                predicate: predicate,
                limit: 1,
                sortDescriptors: nil
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: !(samples ?? []).isEmpty)
                }
            }
            store.execute(query)
        }
    }

    /// A sample's metadata: its own sync identifier under the workout's, so
    /// a retry replaces it rather than adding a copy.
    private static func sampleMetadata(_ workout: FinishedWorkout, _ suffix: String) -> [String: Any] {
        [
            HKMetadataKeySyncIdentifier: "\(syncIdentifier(workout)):\(suffix)",
            HKMetadataKeySyncVersion: 1,
        ]
    }

    private func mayWrite(_ type: HKQuantityType) -> Bool {
        store.authorizationStatus(for: type) == .sharingAuthorized
    }

    private func write(_ workout: FinishedWorkout) async throws {
        let start = workout.start
        let end = workout.end
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .traditionalStrengthTraining
        configuration.locationType = .indoor
        let builder = HKWorkoutBuilder(healthStore: store, configuration: configuration, device: .local())
        try await builder.beginCollection(at: start)

        var samples: [HKSample] = []
        // One of them declined leaves the others: the workout goes without it.
        if workout.activeKcal > 0, mayWrite(HKQuantityType(.activeEnergyBurned)) {
            samples.append(HKQuantitySample(
                type: HKQuantityType(.activeEnergyBurned),
                quantity: HKQuantity(unit: .kilocalorie(), doubleValue: workout.activeKcal),
                start: start,
                end: end,
                metadata: HealthWorkoutPlugin.sampleMetadata(workout, "active")
            ))
        }
        let perMinute = HKUnit.count().unitDivided(by: .minute())
        let heartRate = HKQuantityType(.heartRate)
        let mayWriteHeartRate = mayWrite(heartRate)
        for (index, atMs) in workout.heartRateAtMs.enumerated()
            where index < workout.heartRateBpm.count && mayWriteHeartRate
        {
            let bpm = Double(workout.heartRateBpm[index])
            let sampledAt = Date(timeIntervalSince1970: Double(atMs) / 1000)
            guard bpm > 0, sampledAt >= start, sampledAt < end else { continue }
            samples.append(HKQuantitySample(
                type: heartRate,
                quantity: HKQuantity(unit: perMinute, doubleValue: bpm),
                start: sampledAt,
                end: sampledAt,
                metadata: HealthWorkoutPlugin.sampleMetadata(workout, "hr:\(atMs)")
            ))
        }
        if !samples.isEmpty {
            try await builder.addSamples(samples)
        }

        var metadata: [String: Any] = [
            HKMetadataKeySyncIdentifier: HealthWorkoutPlugin.syncIdentifier(workout),
            HKMetadataKeySyncVersion: 1,
            HKMetadataKeyIndoorWorkout: true,
        ]
        if !workout.title.isEmpty {
            metadata[HKMetadataKeyWorkoutBrandName] = workout.title
        }
        try await builder.addMetadata(metadata)
        try await builder.endCollection(at: end)
        _ = try await builder.finishWorkout()
    }

    private static func int64s(_ value: Any?) -> [Int64] {
        if let typed = value as? FlutterStandardTypedData {
            return typed.data.withUnsafeBytes { Array($0.bindMemory(to: Int64.self)) }
        }
        return (value as? [NSNumber])?.map { $0.int64Value } ?? []
    }

    private static func int32s(_ value: Any?) -> [Int32] {
        if let typed = value as? FlutterStandardTypedData {
            return typed.data.withUnsafeBytes { Array($0.bindMemory(to: Int32.self)) }
        }
        return (value as? [NSNumber])?.map { $0.int32Value } ?? []
    }
}
