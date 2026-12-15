// BigramModel.swift
// English letter-pair frequency model for context-sensitive key targeting.
//
// Contains a 26×26 table of conditional log-probabilities: log(P(next | prev)).
// After the user types a letter, this biases the touch model toward keys that
// commonly follow that letter, and away from keys that rarely do.
//
// CRITICAL: This is NOT autocorrect. No word is ever changed, no suggestion appears.
// It only adjusts which key gets credit for an AMBIGUOUS touch that falls on the
// exact boundary between two keys. If the user clearly hits a key, geometry wins.
//
// Data source: English letter bigram frequencies (Norvig/Mayzner corpus).
// Size: ~5KB compiled. Zero network access. Zero runtime allocation.

import CoreGraphics
import Foundation

/// What precedes the cursor, as far as key targeting is concerned.
enum BigramContext: Equatable {
    /// No usable context (digits, apostrophes, symbols, unknown) → no bias.
    case none
    /// Start of a word: start of field, or after whitespace / newline.
    case wordStart
    /// The previous character was this letter (lowercased).
    case letter(Character)

    /// Classifies the character immediately before the cursor.
    /// Pass nil when nothing precedes the cursor (start of field).
    init(previous: Character?) {
        guard let c = previous else { self = .wordStart; return }
        if c.isWhitespace || c.isNewline { self = .wordStart; return }
        // Avoid Character(String): it traps if lowercasing ever yields more
        // than one grapheme, and a trap here kills the keyboard.
        let lowered = c.lowercased()
        if lowered.count == 1,
           let lower = lowered.first,
           lower.unicodeScalars.count == 1,
           let scalar = lower.unicodeScalars.first,
           scalar.value >= 97, scalar.value <= 122 {
            self = .letter(lower)
        } else {
            self = .none
        }
    }
}

/// What precedes the cursor, as far as ending a word is concerned.
enum WordEndContext: Equatable {
    /// Digits, symbols, apostrophes, unknown: no opinion.
    case unknown
    /// Start of field, or after whitespace. A space here is rare (the
    /// double-space full stop), so it gets a small probability.
    case wordStart
    /// After . , ; : ! ? or ). A space is very likely next.
    case afterPunctuation
    /// Inside a word. `length` is the number of letters typed so far,
    /// capped at 3; `lastTwo` holds the last one or two letters, lowercased.
    case word(lastTwo: String, length: Int)

    /// Classifies the text before the cursor. `text` is a short tail of it;
    /// `reachesFieldStart` says whether `text` is everything before the
    /// cursor, so a word filling `text` is known to start there.
    init(textBefore text: String, reachesFieldStart: Bool) {
        guard let last = text.last else {
            self = reachesFieldStart ? .wordStart : .unknown
            return
        }
        if last.isWhitespace || last.isNewline { self = .wordStart; return }
        if Self.closingPunctuation.contains(last) { self = .afterPunctuation; return }

        var letters: [Character] = []
        var sawBoundary = false
        for c in text.reversed() {
            guard let lower = Self.asciiLetter(c) else {
                // Letters after an apostrophe are a contraction's tail
                // ("n't", "'s"), which the table doesn't model.
                if Self.apostrophes.contains(c) { self = .unknown; return }
                sawBoundary = true
                break
            }
            letters.insert(lower, at: 0)
            if letters.count == 3 { break }
        }
        guard !letters.isEmpty else { self = .unknown; return }
        // Fewer than three letters is a word length only if something
        // (a boundary, or the field start) is known to precede them.
        guard letters.count == 3 || sawBoundary || reachesFieldStart else {
            self = .unknown
            return
        }
        self = .word(lastTwo: String(letters.suffix(2)), length: letters.count)
    }

    private static let closingPunctuation: Set<Character> = [".", ",", ";", ":", "!", "?", ")"]
    private static let apostrophes: Set<Character> = ["'", "\u{2019}"]

    private static func asciiLetter(_ c: Character) -> Character? {
        guard c.unicodeScalars.count == 1, let s = c.unicodeScalars.first else { return nil }
        switch s.value {
        case 97...122: return c
        case 65...90:  return Character(UnicodeScalar(s.value + 32)!)
        default:       return nil
        }
    }
}

/// Everything the language priors read at touch-down.
struct TypingContext: Equatable {
    var previous: BigramContext
    var wordEnd: WordEndContext

    static let none = TypingContext(previous: .none, wordEnd: .unknown)

    init(previous: BigramContext, wordEnd: WordEndContext) {
        self.previous = previous
        self.wordEnd = wordEnd
    }

    init(textBefore text: String, reachesFieldStart: Bool) {
        let previous: BigramContext
        if let last = text.last {
            previous = BigramContext(previous: last)
        } else {
            previous = reachesFieldStart ? .wordStart : .none
        }
        self.init(previous: previous,
                  wordEnd: WordEndContext(textBefore: text, reachesFieldStart: reachesFieldStart))
    }
}

/// How strongly the language priors steer key targeting. Each layout
/// picks a set: identifiers and symbols in code break English statistics,
/// so the coding layout leans on geometry.
struct LanguagePriorWeights: Equatable {
    /// Letter-vs-letter bigram weight.
    var bigram: CGFloat
    /// Word-end weight for the space bar's reach into the letters.
    var wordEnd: CGFloat

    static let prose = LanguagePriorWeights(bigram: 0.25, wordEnd: 0.6)
    static let code = LanguagePriorWeights(bigram: 0.1, wordEnd: 0)

    static func `for`(_ layout: LayoutID) -> LanguagePriorWeights {
        layout == .coding ? .code : .prose
    }
}

struct BigramModel {

    /// Returns the log-probability weight that `next` follows the given context.
    /// Returns 0.0 (neutral / no influence) when there is no usable context
    /// or `next` is not a letter.
    func weight(context: BigramContext, next: Character) -> CGFloat {
        guard let ni = Self.letterIndex(next) else { return 0.0 }
        switch context {
        case .none:
            return 0.0
        case .wordStart:
            return Self.wordStartLogFreqs[ni]
        case .letter(let prev):
            guard let pi = Self.letterIndex(prev) else { return 0.0 }
            return Self.logFreqs[pi][ni]
        }
    }

    /// Returns the log-probability weight that character `next` follows character `prev`.
    /// Returns 0.0 (neutral / no influence) for any non-lowercase-letter character.
    func weight(prev: Character, next: Character) -> CGFloat {
        weight(context: .letter(prev), next: next)
    }

    // ── Word end ─────────────────────────────

    /// P(after a space, the next keystroke is another space). Small, so a
    /// space can't reach into the letters there, but not zero: the
    /// double-space full stop uses it.
    static let spaceAfterSpace: CGFloat = 0.02
    /// P(after closing punctuation, the next keystroke is a space).
    static let spaceAfterPunctuation: CGFloat = 0.9

    /// P(the next keystroke is a space), or nil when the context gives no
    /// opinion.
    static func wordEndProbability(_ context: WordEndContext) -> CGFloat? {
        switch context {
        case .unknown:
            return nil
        case .wordStart:
            return spaceAfterSpace
        case .afterPunctuation:
            return spaceAfterPunctuation
        case .word(let lastTwo, let length):
            let idx = lastTwo.compactMap(letterIndex)
            switch (length, idx.count) {
            case (1, 1):    return WordEndTable.length1[idx[0]]
            case (2, 2):    return WordEndTable.length2[idx[0]][idx[1]]
            case (3..., 2): return WordEndTable.length3Plus[idx[0]][idx[1]]
            default:        return nil
            }
        }
    }

    /// Log-odds that the next keystroke is a space rather than `letter`:
    /// log P(space) − log P(letter), where P(letter) = P(word continues) ×
    /// P(letter | previous letter). 0 when the context gives no opinion.
    func spaceLogOdds(over letter: Character, context: TypingContext) -> CGFloat {
        guard let pEnd = Self.wordEndProbability(context.wordEnd),
              let li = Self.letterIndex(letter) else { return 0 }
        let letterIfContinuing: CGFloat
        switch context.previous {
        case .none:
            letterIfContinuing = -log(26)
        case .wordStart:
            letterIfContinuing = Self.wordStartLogFreqs[li] - Self.wordStartLogSum
        case .letter(let prev):
            guard let pi = Self.letterIndex(prev) else { return 0 }
            letterIfContinuing = Self.logFreqs[pi][li] - Self.rowLogSums[pi]
        }
        return log(pEnd) - (log(1 - pEnd) + letterIfContinuing)
    }

    // The tables are approximate and their rows don't sum to 1; these
    // normalise them when a letter is compared with a space.
    private static let rowLogSums: [CGFloat] = logFreqs.map(logSumExp)
    private static let wordStartLogSum: CGFloat = logSumExp(wordStartLogFreqs)

    private static func logSumExp(_ values: [CGFloat]) -> CGFloat {
        log(values.reduce(0) { $0 + exp($1) })
    }

    /// log(P(first letter of a word = x)), English word-initial letter
    /// frequencies, floored at -6.5 to match the bigram table's range.
    /// Column order a … z.
    static let wordStartLogFreqs: [CGFloat] = [
        -2.15, -3.13, -2.96, -3.44, -3.58, -3.22, -4.14, -3.17, -2.62, -5.28, -4.76, -3.73, -3.27,
        -3.77, -2.58, -3.15, -6.12, -3.58, -2.71, -1.84, -4.43, -4.81, -2.90, -6.50, -4.88, -6.50,
    ]

    /// Maps a character to 0–25 index. Case-insensitive.
    private static func letterIndex(_ c: Character) -> Int? {
        let s = String(c).lowercased()
        guard let scalar = s.unicodeScalars.first,
              scalar.value >= 97, scalar.value <= 122 else { return nil }
        return Int(scalar.value) - 97
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Conditional Log-Probability Table
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    //
    // logFreqs[prev][next] = log(P(next | prev))
    //
    // Row = previous letter (a=0 … z=25)
    // Col = next letter     (a=0 … z=25)
    //
    // Values: closer to 0 = more likely, more negative = less likely.
    // Baseline (uniform): log(1/26) ≈ -3.26
    // Common pairs: -1.5 to -2.5
    // Rare pairs:   -5.0 to -6.5
    //
    // Column order: a     b     c     d     e     f     g     h     i     j     k     l     m     n     o     p     q     r     s     t     u     v     w     x     y     z

    static let logFreqs: [[CGFloat]] = [

        // ── a (prev = 'a') ──────────────────────────────────────────────────────────────────────────────────
        // Common followers: n, l, t, r, s, d, c; rare: q, x, z, j
        [ -4.50, -2.90, -2.60, -2.50, -4.20, -3.50, -3.10, -3.80, -3.20, -4.80, -3.30, -2.10, -2.80, -1.70, -4.30, -2.90, -5.80, -2.20, -2.50, -2.00, -3.60, -2.90, -3.40, -4.80, -3.40, -4.60 ],

        // ── b (prev = 'b') ──────────────────────────────────────────────────────────────────────────────────
        // Common followers: e, l, o, u, a, i, r, y
        [ -2.50, -4.80, -4.50, -4.60, -1.70, -4.80, -4.60, -4.50, -2.60, -4.90, -4.70, -2.30, -4.40, -4.50, -2.30, -4.60, -6.00, -2.80, -3.50, -3.80, -2.40, -4.50, -4.60, -6.00, -3.20, -5.80 ],

        // ── c (prev = 'c') ──────────────────────────────────────────────────────────────────────────────────
        // Common followers: e, o, h, a, k, t, i, r, l, u
        [ -2.30, -5.00, -3.30, -4.30, -2.00, -4.80, -4.80, -1.90, -2.40, -5.50, -2.20, -2.70, -4.50, -4.40, -2.10, -4.50, -5.80, -2.80, -3.80, -2.30, -2.70, -4.60, -4.80, -5.50, -3.80, -5.50 ],

        // ── d (prev = 'd') ──────────────────────────────────────────────────────────────────────────────────
        // Common followers: e, i, o, a, s, u, r
        [ -2.60, -3.80, -3.80, -3.60, -1.60, -3.90, -3.60, -3.90, -2.30, -4.80, -4.50, -3.40, -3.60, -3.60, -2.40, -4.00, -5.80, -2.80, -2.70, -3.50, -2.80, -3.80, -3.60, -5.50, -3.30, -5.50 ],

        // ── e (prev = 'e') ──────────────────────────────────────────────────────────────────────────────────
        // Common followers: r, d, s, n, a, l, t, c, e, x
        [ -2.30, -3.50, -2.50, -1.90, -2.80, -3.00, -3.50, -3.80, -3.40, -4.50, -3.70, -2.30, -2.70, -1.90, -3.60, -2.90, -4.80, -1.70, -2.00, -2.20, -3.80, -2.80, -3.20, -3.00, -3.30, -5.00 ],

        // ── f (prev = 'f') ──────────────────────────────────────────────────────────────────────────────────
        // Common followers: o, i, e, a, u, r, f, t
        [ -2.40, -4.60, -4.50, -4.50, -2.20, -2.80, -4.50, -4.50, -2.20, -5.00, -4.60, -3.30, -4.30, -4.30, -1.70, -4.50, -6.00, -2.50, -3.80, -2.80, -2.50, -4.60, -4.50, -5.50, -3.60, -5.80 ],

        // ── g (prev = 'g') ──────────────────────────────────────────────────────────────────────────────────
        // Common followers: e, h, o, a, i, r, s, l, u
        [ -2.40, -4.50, -4.30, -4.30, -1.80, -4.50, -3.50, -2.10, -2.40, -4.80, -4.50, -2.90, -3.80, -3.10, -2.40, -4.30, -5.80, -2.60, -2.80, -3.30, -2.60, -4.50, -4.30, -5.50, -3.50, -5.50 ],

        // ── h (prev = 'h') ──────────────────────────────────────────────────────────────────────────────────
        // Common followers: e, a, i, o, u (h is almost always followed by a vowel or 'r')
        [ -1.90, -4.50, -4.30, -4.30, -1.50, -4.60, -4.60, -4.50, -2.00, -4.80, -4.50, -4.00, -4.00, -3.80, -2.20, -4.50, -5.80, -3.00, -3.80, -3.00, -2.60, -4.60, -4.00, -5.50, -3.60, -5.50 ],

        // ── i (prev = 'i') ──────────────────────────────────────────────────────────────────────────────────
        // Common followers: n, s, t, o, c, e, d, l, a, g, m
        [ -2.60, -3.40, -2.40, -2.50, -2.40, -2.90, -2.70, -3.80, -4.30, -4.50, -3.40, -2.40, -2.60, -1.60, -2.30, -3.10, -4.80, -2.80, -2.10, -2.00, -4.20, -2.70, -4.00, -4.00, -4.50, -3.40 ],

        // ── j (prev = 'j') ──────────────────────────────────────────────────────────────────────────────────
        // Common followers: u, o, e, a (j almost always followed by a vowel)
        [ -2.30, -5.50, -5.50, -5.50, -2.10, -5.50, -5.50, -5.50, -5.00, -5.50, -5.50, -5.50, -5.50, -5.50, -2.20, -5.50, -6.50, -5.50, -5.50, -5.50, -1.60, -5.50, -5.50, -6.00, -5.50, -6.00 ],

        // ── k (prev = 'k') ──────────────────────────────────────────────────────────────────────────────────
        // Common followers: e, i, n, s, a
        [ -2.60, -4.50, -4.30, -4.30, -1.60, -4.30, -4.50, -3.80, -2.20, -5.00, -4.50, -3.50, -4.30, -2.50, -3.30, -4.30, -6.00, -3.80, -2.60, -3.50, -3.80, -4.50, -3.80, -5.50, -3.00, -5.50 ],

        // ── l (prev = 'l') ──────────────────────────────────────────────────────────────────────────────────
        // Common followers: e, l, i, a, o, y, d, s, t, u
        [ -2.30, -4.00, -3.80, -2.50, -1.60, -3.40, -3.80, -4.00, -2.20, -4.80, -3.80, -2.10, -3.60, -3.80, -2.40, -3.60, -5.80, -3.60, -2.70, -2.80, -2.60, -3.80, -3.80, -5.00, -2.40, -5.00 ],

        // ── m (prev = 'm') ──────────────────────────────────────────────────────────────────────────────────
        // Common followers: e, a, i, o, p, m, u, b
        [ -2.00, -2.80, -4.00, -4.20, -1.60, -4.50, -4.50, -4.20, -2.30, -4.80, -4.50, -4.00, -2.80, -4.00, -2.30, -2.50, -5.80, -3.80, -3.20, -3.60, -2.50, -4.30, -4.30, -5.50, -3.40, -5.50 ],

        // ── n (prev = 'n') ──────────────────────────────────────────────────────────────────────────────────
        // Common followers: e, d, g, t, s, o, i, a, c
        [ -2.60, -3.80, -2.60, -2.10, -1.70, -3.10, -1.90, -3.60, -2.50, -3.80, -3.10, -3.50, -3.60, -3.10, -2.40, -3.80, -4.80, -3.60, -2.40, -2.10, -2.80, -3.50, -3.50, -4.80, -3.00, -4.80 ],

        // ── o (prev = 'o') ──────────────────────────────────────────────────────────────────────────────────
        // Common followers: n, f, r, u, t, m, l, s, d, w, p
        [ -3.60, -3.00, -2.80, -2.70, -3.60, -2.10, -3.20, -3.50, -3.30, -4.50, -3.30, -2.60, -2.30, -1.60, -3.30, -2.60, -5.00, -2.00, -2.70, -2.30, -2.10, -2.60, -2.60, -4.00, -3.50, -4.80 ],

        // ── p (prev = 'p') ──────────────────────────────────────────────────────────────────────────────────
        // Common followers: e, r, a, o, l, i, p, h, u, t
        [ -2.20, -4.30, -4.30, -4.30, -1.70, -4.50, -4.50, -2.80, -2.40, -5.00, -4.50, -2.40, -4.00, -4.30, -2.20, -2.80, -5.80, -2.00, -3.30, -2.80, -2.60, -4.50, -4.30, -5.50, -3.50, -5.50 ],

        // ── q (prev = 'q') ──────────────────────────────────────────────────────────────────────────────────
        // Almost exclusively followed by 'u'
        [ -5.50, -6.00, -6.00, -6.00, -6.00, -6.00, -6.00, -6.00, -5.80, -6.50, -6.00, -6.00, -6.00, -6.00, -6.00, -6.00, -6.50, -6.00, -6.00, -6.00, -0.70, -6.00, -6.00, -6.50, -6.00, -6.50 ],

        // ── r (prev = 'r') ──────────────────────────────────────────────────────────────────────────────────
        // Common followers: e, a, i, o, s, t, n, y
        [ -2.20, -3.80, -3.30, -3.00, -1.50, -3.50, -3.30, -3.60, -2.20, -4.50, -3.30, -3.20, -2.90, -2.80, -2.20, -3.50, -5.00, -3.00, -2.50, -2.50, -2.70, -3.30, -3.50, -4.80, -2.50, -5.00 ],

        // ── s (prev = 's') ──────────────────────────────────────────────────────────────────────────────────
        // Common followers: t, e, s, i, h, o, a, u, p
        [ -2.60, -3.80, -3.00, -3.60, -1.90, -3.80, -3.80, -2.30, -2.30, -4.50, -3.30, -3.50, -3.30, -3.50, -2.60, -2.80, -4.80, -3.60, -2.50, -1.60, -2.70, -4.00, -3.30, -5.00, -3.30, -5.50 ],

        // ── t (prev = 't') ──────────────────────────────────────────────────────────────────────────────────
        // Common followers: h, e, o, i, a, s, r, t
        [ -2.30, -3.80, -3.50, -3.80, -1.90, -3.60, -3.80, -1.40, -2.10, -4.50, -4.00, -3.30, -3.60, -3.50, -2.20, -3.80, -5.50, -2.60, -2.60, -2.80, -2.60, -3.80, -3.30, -4.80, -2.80, -5.50 ],

        // ── u (prev = 'u') ──────────────────────────────────────────────────────────────────────────────────
        // Common followers: r, s, n, t, l, c, a, e, d, m, p
        [ -2.60, -3.20, -2.50, -2.60, -2.50, -3.30, -2.90, -3.80, -3.10, -4.50, -3.30, -2.30, -2.60, -2.00, -3.80, -2.60, -4.80, -1.80, -2.10, -2.10, -4.30, -3.50, -4.00, -3.80, -3.80, -4.80 ],

        // ── v (prev = 'v') ──────────────────────────────────────────────────────────────────────────────────
        // Common followers: e, i, a, o, er
        [ -2.30, -5.00, -4.80, -4.80, -1.40, -5.00, -4.80, -4.80, -2.00, -5.50, -5.00, -4.80, -4.80, -4.80, -2.40, -4.80, -6.00, -4.50, -4.50, -4.80, -3.50, -4.80, -4.80, -5.50, -3.80, -5.80 ],

        // ── w (prev = 'w') ──────────────────────────────────────────────────────────────────────────────────
        // Common followers: a, i, e, o, h, n, s
        [ -1.90, -4.50, -4.30, -4.30, -2.00, -4.50, -4.50, -2.30, -2.00, -4.80, -4.50, -4.00, -4.30, -2.60, -2.20, -4.50, -6.00, -3.80, -3.30, -3.80, -4.00, -4.50, -4.30, -5.50, -4.00, -5.80 ],

        // ── x (prev = 'x') ──────────────────────────────────────────────────────────────────────────────────
        // Common followers: p, t, i, e, a, c (as in "expect", "extra", "exist")
        [ -2.50, -4.80, -2.80, -4.80, -2.20, -4.80, -4.80, -3.80, -2.30, -5.50, -4.80, -4.50, -4.80, -4.80, -3.50, -1.90, -6.00, -4.80, -4.50, -2.10, -3.50, -4.80, -4.80, -5.50, -3.80, -5.80 ],

        // ── y (prev = 'y') ──────────────────────────────────────────────────────────────────────────────────
        // Common followers: s, o, e, a, i, t, l, m
        [ -2.50, -3.60, -3.50, -3.80, -2.20, -3.80, -3.80, -3.80, -2.60, -4.50, -4.00, -3.00, -2.80, -3.50, -2.20, -3.20, -5.80, -3.50, -2.00, -2.60, -3.50, -4.00, -3.60, -5.00, -4.50, -5.50 ],

        // ── z (prev = 'z') ──────────────────────────────────────────────────────────────────────────────────
        // Common followers: e, a, i, o, z
        [ -2.40, -5.00, -5.00, -5.00, -1.50, -5.00, -5.00, -4.80, -2.40, -5.50, -5.00, -4.80, -4.80, -4.80, -2.60, -5.00, -6.50, -4.80, -4.80, -4.80, -3.80, -5.00, -4.80, -6.00, -3.80, -3.80 ],
    ]
}
