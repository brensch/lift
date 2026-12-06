package com.brensch.schlift.wear

import workout.v1.Wearable

/** The app to update before this watch can show a phone's snapshot. */
internal enum class UpdateNeeded {
    PHONE,
    WATCH,
}

/**
 * What a snapshot's fields mean (`WearWorkoutSnapshot.wire_version`). The phone
 * and the watch update apart, for hours or days, so either may be the older.
 * A snapshot of another version is never read as this one: its times could
 * be in another unit (until 1.0 they were seconds, at the numbers 1.0 put
 * milliseconds in). The watch asks for the older app to be updated instead,
 * and sends that phone nothing.
 */
internal object WearProtocol {
    /** The version this watch reads: the phone's `WearableSnapshotBuilder.wireVersion`. */
    const val VERSION = 1

    /** Which app to update before [snapshot] can be shown; null when it can be. */
    fun updateNeeded(snapshot: Wearable.WearWorkoutSnapshot): UpdateNeeded? =
        when {
            snapshot.wireVersion < VERSION -> UpdateNeeded.PHONE
            snapshot.wireVersion > VERSION -> UpdateNeeded.WATCH
            else -> null
        }
}
