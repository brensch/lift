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
/// The sync identifier is the workout's, so writing it again replaces it.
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
        guard call.method == "write" else {
            result(FlutterMethodNotImplemented)
            return
        }
        guard HKHealthStore.isHealthDataAvailable(),
              let args = call.arguments as? [String: Any],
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
        Task {
            do {
                try await self.write(workout)
                result(true)
            } catch {
                result(FlutterError(code: "write_failed", message: error.localizedDescription, details: nil))
            }
        }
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
        if workout.activeKcal > 0 {
            samples.append(HKQuantitySample(
                type: HKQuantityType(.activeEnergyBurned),
                quantity: HKQuantity(unit: .kilocalorie(), doubleValue: workout.activeKcal),
                start: start,
                end: end
            ))
        }
        let perMinute = HKUnit.count().unitDivided(by: .minute())
        let heartRate = HKQuantityType(.heartRate)
        for (index, atMs) in workout.heartRateAtMs.enumerated() where index < workout.heartRateBpm.count {
            let bpm = Double(workout.heartRateBpm[index])
            let sampledAt = Date(timeIntervalSince1970: Double(atMs) / 1000)
            guard bpm > 0, sampledAt >= start, sampledAt <= end else { continue }
            samples.append(HKQuantitySample(
                type: heartRate,
                quantity: HKQuantity(unit: perMinute, doubleValue: bpm),
                start: sampledAt,
                end: sampledAt
            ))
        }
        if !samples.isEmpty {
            try await builder.addSamples(samples)
        }

        var metadata: [String: Any] = [
            HKMetadataKeySyncIdentifier: "schlift_workout_\(workout.id)",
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
