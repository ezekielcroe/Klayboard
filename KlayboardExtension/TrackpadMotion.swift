// TrackpadMotion.swift
// Turns finger movement on the space bar trackpad into cursor steps:
// sideways by characters, up and down by lines.

import CoreGraphics
import Foundation

struct TrackpadMotion {
    /// Sideways travel per character.
    static let pointsPerCharacter: CGFloat = 7.5
    /// Vertical travel per line. About a third of a key, so a few lines
    /// need only a short drag.
    static let pointsPerLine: CGFloat = 16

    /// The space bar sits at the bottom of the screen, leaving little room
    /// to drag down. Holding the finger this far below where the trackpad
    /// started keeps moving down a line at a time instead.
    static let downZone: CGFloat = 12
    /// Further down, the repeat gets faster.
    static let fastDownZone: CGFloat = 26
    static let downRepeatInterval: TimeInterval = 0.16
    static let fastDownRepeatInterval: TimeInterval = 0.08

    private let originY: CGFloat
    private var pending = CGPoint.zero

    init(originY: CGFloat) {
        self.originY = originY
    }

    /// Adds one movement and returns the whole steps it completes.
    ///
    /// Both axes collect travel freely, so small jittery movements never
    /// cancel progress. A completed line clears sideways travel, and a
    /// completed character halves vertical travel: a vertical drag doesn't
    /// wander sideways, and a long sideways drag doesn't drift a line.
    mutating func move(dx: CGFloat, dy: CGFloat) -> (characters: Int, lines: Int) {
        pending.x += dx
        pending.y += dy

        let lines = Int(pending.y / Self.pointsPerLine)
        if lines != 0 {
            pending.y -= CGFloat(lines) * Self.pointsPerLine
            pending.x = 0
        }
        let characters = Int(pending.x / Self.pointsPerCharacter)
        if characters != 0 {
            pending.x -= CGFloat(characters) * Self.pointsPerCharacter
            pending.y *= 0.5
        }
        return (characters, lines)
    }

    /// How often to move down a line with the finger held at `y`, or nil
    /// when it isn't in the down zone.
    func downRepeatInterval(atY y: CGFloat) -> TimeInterval? {
        let depth = y - originY
        if depth >= Self.fastDownZone { return Self.fastDownRepeatInterval }
        if depth >= Self.downZone { return Self.downRepeatInterval }
        return nil
    }
}
