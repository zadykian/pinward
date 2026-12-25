import Foundation
import Testing

/// The tests that wait in the application's loop, one at a time: a wait inside another's would take
/// the event that ends it.
@Suite(.serialized) enum WaitTests {
    /// What `work` gives, called by a timer of the main loop. A test on the main actor is itself a block
    /// of the main queue, which runs no other block meanwhile, so that a wait inside the test's own block
    /// would never start, nor hear of SIGINT.
    @MainActor static func onMainLoop<Result: Sendable>(_ work: @escaping @MainActor () -> Result) async -> Result {
        await withCheckedContinuation { done in
            let timer = Timer(timeInterval: 0, repeats: false) { _ in
                MainActor.assumeIsolated { done.resume(returning: work()) }
            }
            RunLoop.main.add(timer, forMode: .common)
        }
    }
}
