import Testing
import Foundation
@testable import KlayboardCore

@MainActor
@Suite("Backspace hold")
struct DeleteRepeaterTests {
    /// Deletes made, by kind.
    private final class Log {
        var characters = 0
        var words = 0
    }

    private func repeater(_ log: Log) -> DeleteRepeater {
        DeleteRepeater(delay: 0.04, interval: 0.01,
                       deleteCharacter: { log.characters += 1 },
                       deleteWord: { log.words += 1 })
    }

    @Test func holdingDeletesCharactersThenWords() async throws {
        let log = Log()
        let r = repeater(log)
        r.start()
        #expect(!r.hasFired)
        try await Task.sleep(for: .milliseconds(400))
        #expect(r.hasFired)
        #expect(log.characters == 6)
        #expect(log.words > 0)
        r.stop()
    }

    /// A second press used to orphan the first one's timer, which then
    /// deleted with no finger down and swallowed the next backspace tap.
    @Test func overlappingPressesLeaveNoTimerBehind() async throws {
        let log = Log()
        let r = repeater(log)
        r.start()
        r.start()
        r.stop()
        try await Task.sleep(for: .milliseconds(150))
        #expect(log.characters == 0 && log.words == 0)
        #expect(!r.hasFired)
    }
}
