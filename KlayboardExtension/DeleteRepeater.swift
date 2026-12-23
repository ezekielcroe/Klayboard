// DeleteRepeater.swift
// Holding backspace: deletes characters, then whole words.

import Foundation

final class DeleteRepeater {

    /// Characters deleted by the repeat before it moves on to words.
    private static let charactersBeforeWords = 6

    private let delay: TimeInterval
    private let interval: TimeInterval
    private let deleteCharacter: () -> Void
    private let deleteWord: () -> Void
    private var timer: Timer?

    /// Whether this press has already deleted something, so its release
    /// must not delete once more.
    private(set) var hasFired = false

    init(delay: TimeInterval = 0.35, interval: TimeInterval = 0.1,
         deleteCharacter: @escaping () -> Void, deleteWord: @escaping () -> Void) {
        self.delay = delay
        self.interval = interval
        self.deleteCharacter = deleteCharacter
        self.deleteWord = deleteWord
    }

    /// Call when backspace goes down. Replaces a press still in progress,
    /// so there is never more than one timer.
    func start() {
        stop()
        timer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            self?.beginRepeating()
        }
    }

    /// Call when backspace is released, or its touch is lost.
    func stop() {
        timer?.invalidate()
        timer = nil
        hasFired = false
    }

    private func beginRepeating() {
        hasFired = true
        deleteCharacter()
        var characters = 1
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            guard let self else { return }
            if characters < Self.charactersBeforeWords {
                characters += 1
                self.deleteCharacter()
            } else {
                self.deleteWord()
            }
        }
    }
}
