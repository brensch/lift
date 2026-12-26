import Foundation

final class WatchSensorBatchOutbox {
    private let defaults: UserDefaults
    private let key = "com.brensch.schlift.watch.sensor_batch_outbox"
    private let queue = DispatchQueue(label: "com.brensch.schlift.watch.sensorbatchoutbox")

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// The last batch, while the phone hasn't been offered it: more of its workout's readings
    /// join it, so an hour out of reach is a few batches and not hundreds. On `queue`.
    private var openBatchID: String?
    /// About 14 KB: a message takes two.
    private static let maxReadings = 1000

    func enqueue(_ batch: Workout_V1_WearSensorBatch) {
        queue.sync {
            var batches = loadBatchesLocked()
            if let last = batches.indices.last, batches[last].batchID == openBatchID,
               batches[last].workoutID == batch.workoutID,
               batches[last].heartRate.count + batch.heartRate.count <= Self.maxReadings
            {
                batches[last].heartRate += batch.heartRate
            } else {
                batches.append(batch)
                openBatchID = batch.batchID
            }
            saveBatchesLocked(batches)
        }
    }

    var isEmpty: Bool {
        queue.sync { (defaults.array(forKey: key) ?? []).isEmpty }
    }

    /// All of it, to offer the phone: nothing joins these any more, as it takes each once.
    func batchesToOffer() -> [Workout_V1_WearSensorBatch] {
        queue.sync {
            openBatchID = nil
            return loadBatchesLocked()
        }
    }

    func remove(batchIDs: Set<String>) {
        guard !batchIDs.isEmpty else { return }
        queue.sync {
            saveBatchesLocked(loadBatchesLocked().filter { !batchIDs.contains($0.batchID) })
        }
    }

    private func loadBatchesLocked() -> [Workout_V1_WearSensorBatch] {
        guard let encoded = defaults.array(forKey: key) as? [String] else { return [] }
        return encoded.compactMap { entry in
            guard let data = Data(base64Encoded: entry) else { return nil }
            return try? Workout_V1_WearSensorBatch(serializedBytes: data)
        }
    }

    private func saveBatchesLocked(_ batches: [Workout_V1_WearSensorBatch]) {
        let encoded = batches.compactMap { batch -> String? in
            guard let data = try? batch.serializedData() else { return nil }
            return data.base64EncodedString()
        }
        defaults.set(encoded, forKey: key)
    }
}
