import Foundation

/// The phone's clock, as this watch estimates it. Each snapshot says when the phone
/// sent it (`emittedAtMs`, its clock); it arrives here some delivery time later, so
/// `emitted − arrived` is the phone's lead on this watch less that delivery: never more
/// than the true lead. The largest of the last ten minutes' is taken (the quickest
/// delivery). Only one sent just now counts, live or in reply: the application context may
/// have waited. A snapshot seen before says nothing new. With no
/// reading yet, the watch's own clock stands for the phone's.
final class PhoneClock {
    private static let windowMs: Int64 = 10 * 60000
    private static let putBackMs: Int64 = 60000

    private let lock = NSLock()
    private var readings: [(arrivedMs: Int64, aheadMs: Int64)] = []
    private var latestEmittedMs: Int64 = 0
    private var aheadMs: Int64 = 0

    /// A snapshot sent at `emittedAtMs` (the phone's clock) arrived at `arrivedMs`
    /// (this watch's).
    func observe(emittedAtMs: Int64, arrivedMs: Int64) {
        guard emittedAtMs > 0 else { return }
        lock.lock()
        defer { lock.unlock() }
        // Far behind the last: the phone's clock was put back, and what was read before is off.
        if emittedAtMs < latestEmittedMs - PhoneClock.putBackMs {
            latestEmittedMs = 0
            readings = []
        }
        guard emittedAtMs > latestEmittedMs else { return }
        latestEmittedMs = emittedAtMs
        readings.append((arrivedMs: arrivedMs, aheadMs: emittedAtMs - arrivedMs))
        readings.removeAll { abs(arrivedMs - $0.arrivedMs) > PhoneClock.windowMs }
        aheadMs = readings.map { $0.aheadMs }.max() ?? aheadMs
    }

    private var ahead: Int64 {
        lock.lock()
        defer { lock.unlock() }
        return aheadMs
    }

    /// Now on the phone's clock, unix ms.
    func nowMs() -> Int64 {
        phoneMs(of: Date())
    }

    /// `date` (this watch's clock) on the phone's clock, unix ms.
    func phoneMs(of date: Date) -> Int64 {
        PhoneClock.watchMs(date) + ahead
    }

    /// A time on the phone's clock as a moment on this watch's.
    func watchDate(ofPhoneMs phoneMs: Int64) -> Date {
        Date(timeIntervalSince1970: TimeInterval(phoneMs - ahead) / 1000)
    }

    /// `date` in unix ms on this watch's own clock.
    static func watchMs(_ date: Date = Date()) -> Int64 {
        Int64((date.timeIntervalSince1970 * 1000).rounded())
    }
}
