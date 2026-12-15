// TouchModel.swift
// Gaussian touch probability model for geometric key disambiguation.
//
// Instead of binary hit-testing (touch inside rectangle → key, else → nil),
// this models the user's finger as a 2D Gaussian distribution and scores
// each key by the probability that the user intended it. When a touch lands
// on the boundary between two keys, the key with the higher probability wins.
//
// SCALE-AWARE: The vertical spread (σy) scales inversely with the keyboard
// height scale factor. When keys are compressed (0.75×–0.80×), the Gaussian
// widens vertically to compensate — because the user's finger doesn't shrink
// with the keyboard. Horizontal spread (σx) is unaffected because key WIDTH
// is determined by screen width and doesn't change with scale.
//
// CALIBRATION PERSISTENCE: The learned offset survives extension termination.
// It is saved to App Group UserDefaults every `saveInterval` samples and
// loaded once when the render view is created. The EMA converges over ~100
// samples; without persistence the extension is usually killed first.
//

import CoreGraphics
import Foundation

struct TouchModel {

    // ── Gaussian Base Parameters ────────────────────

    /// Base horizontal spread (σx). Thumbs are wider than they are tall,
    /// so horizontal error tolerance is larger. This does NOT scale with
    /// keyboard height because key width is always derived from screen width.
    var baseSigmaX: CGFloat = 9.0

    /// Base vertical spread (σy) at scale 1.0. Adjusted at runtime by
    /// dividing by the current keyboard scale factor — smaller keys get
    /// a proportionally wider Gaussian because the finger stays the same size.
    var baseSigmaY: CGFloat = 7.5

    /// Base vertical bias at scale 1.0: users consistently hit slightly below
    /// key center because the thumb approaches from the bottom of the screen.
    var baseYBias: CGFloat = 2.0

    /// Per-user calibration offset, learned from typing history.
    /// Applied to every touch point before scoring.
    var calibrationOffset: CGPoint = .zero

    // ── Persistence ─────────────────────────────────

    // V2 keys: the V1 offset was learned *including* the y-bias, so it
    // double-counted it. Old values are ignored rather than migrated; the
    // EMA re-converges within ~100 keystrokes.
    private static let calibrationXKey = "touchCalibrationOffsetX.v2"
    private static let calibrationYKey = "touchCalibrationOffsetY.v2"
    private static let legacyKeys = ["touchCalibrationOffsetX", "touchCalibrationOffsetY"]

    /// Save to App Group UserDefaults every N samples. Keeps write volume low
    /// while guaranteeing at most N samples of learning are lost on jetsam.
    private static let saveInterval = 15
    private var samplesSinceSave = 0

    /// Hard cap on offset magnitude. Calibration corrects grip bias, which is
    /// a few points; anything larger is drift or corrupted state and would
    /// misdirect every touch on the keyboard.
    private static let maxOffsetMagnitude: CGFloat = 8.0

    // ── Scoring ─────────────────────────────────────

    /// Returns the log-probability that a touch at `touchPoint` was aimed at `keyCenter`.
    /// Higher (closer to 0) = more likely. All values are ≤ 0.
    ///
    /// `keyWidth` widens σx for wide keys (landscape, iPad, number pads) so
    /// the model stays proportional to the target. On portrait iPhone keys
    /// (~35pt) the floor of `baseSigmaX` applies and behaviour is unchanged.
    func logProbability(touchPoint: CGPoint, keyCenter: CGPoint, keyWidth: CGFloat = 0, scale: CGFloat = 1.0) -> CGFloat {
        let adjustedX = touchPoint.x - calibrationOffset.x
        let adjustedY = touchPoint.y - calibrationOffset.y

        // σx: constant floor, grows with key width
        // σy widens as keys get shorter (divide by scale)
        // yBias shrinks proportionally (multiply by scale)
        let clampedScale = max(scale, 0.5)
        let sx = max(baseSigmaX, keyWidth * Self.sigmaXPerKeyWidth)
        let sy = baseSigmaY / clampedScale
        let yb = Self.yBias(baseYBias, scale: clampedScale)

        let dx = adjustedX - keyCenter.x
        let dy = adjustedY - (keyCenter.y + yb)

        let exponent = -0.5 * ((dx * dx) / (sx * sx)
                              + (dy * dy) / (sy * sy))
        return exponent
    }

    /// σx as a fraction of key width (9pt / ~35pt portrait key).
    private static let sigmaXPerKeyWidth: CGFloat = 0.26

    private static func yBias(_ base: CGFloat, scale: CGFloat) -> CGFloat {
        base * max(scale, 0.5)
    }

    // ── Space / return below the letters ────────
    //
    // When typing fast, a thumb travelling down from the letters to the
    // space bar lands short of it, inside the bottom letter row. The keys
    // below the letters (space, return) therefore expect their touches
    // `undershoot` points higher than a plain tap would land, and compete
    // with the letter above for touches in a band at the bottom of the
    // letter's cell. Only the vertical axis is compared: along a wide bar
    // every x position is an equally good aim.
    //
    // The undershoot values are assumed, not measured. With a 44pt row,
    // a 6pt gap and no language opinion, the space bar's reach into the
    // letter row is undershoot/2 − yBias = 3pt; the language prior moves
    // it by about 1.4pt per unit of log-odds, within [0, reach cap].

    /// Undershoot (pt) for touches aimed at the space bar.
    static let spaceUndershoot: CGFloat = 10.0
    /// Undershoot (pt) for return. Smaller: a wrong return can send a
    /// message, so return reaches only about 1pt into the letters.
    static let returnUndershoot: CGFloat = 6.0
    /// The furthest a key below may reach into a letter's cell, as a share
    /// of the letter key's height (9.7pt on a 44pt key).
    static let maxLowerReachPerKeyHeight: CGFloat = 0.22

    /// Vertical-only log-probability of a touch at `touchY` for a key whose
    /// center is at `keyCenterY`. `undershoot` moves the expected point up.
    func verticalLogProbability(touchY: CGFloat, keyCenterY: CGFloat,
                                scale: CGFloat = 1.0, undershoot: CGFloat = 0) -> CGFloat {
        let clampedScale = max(scale, 0.5)
        let sy = baseSigmaY / clampedScale
        let expected = keyCenterY + Self.yBias(baseYBias, scale: clampedScale) - undershoot
        let dy = (touchY - calibrationOffset.y) - expected
        return -0.5 * (dy * dy) / (sy * sy)
    }

    /// Whether a touch inside a letter's cell, above the top of the cell of
    /// the key below it, goes to that lower key.
    ///
    /// - Parameters:
    ///   - lowerCellTop: top edge of the lower key's hit cell.
    ///   - languageLogOdds: log P(lower key) − log P(letter), already
    ///     multiplied by its influence; 0 for no opinion.
    func lowerKeyWins(touchY: CGFloat,
                      letterCenterY: CGFloat, letterHeight: CGFloat,
                      lowerCenterY: CGFloat, lowerCellTop: CGFloat,
                      undershoot: CGFloat, languageLogOdds: CGFloat,
                      scale: CGFloat = 1.0) -> Bool {
        let depth = lowerCellTop - touchY
        guard depth > 0 else { return true }
        guard depth <= letterHeight * Self.maxLowerReachPerKeyHeight else { return false }
        let letter = verticalLogProbability(touchY: touchY, keyCenterY: letterCenterY, scale: scale)
        let lower = verticalLogProbability(touchY: touchY, keyCenterY: lowerCenterY,
                                           scale: scale, undershoot: undershoot)
        return lower + languageLogOdds > letter
    }

    // ── Calibration ─────────────────────────────────

    /// Exponential moving average weight. Higher = adapts faster but more jittery.
    private static let emaAlpha: CGFloat = 0.025

    /// Updates the calibration offset based on a confirmed keystroke.
    /// `touchPoint` must be the TOUCH-DOWN location (the point that chose
    /// the key), not the lift-off point.
    ///
    /// The offset learns the RESIDUAL after the fixed y-bias, because
    /// `logProbability` applies both: expected = center + yBias + offset.
    /// Learning the raw dy here (the V1 behaviour) counted the bias twice.
    mutating func recordCalibrationSample(touchPoint: CGPoint, keyCenter: CGPoint, scale: CGFloat = 1.0) {
        let dx = touchPoint.x - keyCenter.x
        let dy = touchPoint.y - keyCenter.y - Self.yBias(baseYBias, scale: scale)

        var newX = calibrationOffset.x + Self.emaAlpha * (dx - calibrationOffset.x)
        var newY = calibrationOffset.y + Self.emaAlpha * (dy - calibrationOffset.y)

        newX = min(max(newX, -Self.maxOffsetMagnitude), Self.maxOffsetMagnitude)
        newY = min(max(newY, -Self.maxOffsetMagnitude), Self.maxOffsetMagnitude)
        calibrationOffset = CGPoint(x: newX, y: newY)

        samplesSinceSave += 1
        if samplesSinceSave >= Self.saveInterval {
            samplesSinceSave = 0
            saveCalibration()
        }
    }

    // ── Load / Save ─────────────────────────────────

    /// Loads the persisted offset. Call once when the render view is created.
    mutating func loadCalibration() {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID) else { return }
        for key in Self.legacyKeys where defaults.object(forKey: key) != nil {
            defaults.removeObject(forKey: key)
        }
        guard let x = defaults.object(forKey: Self.calibrationXKey) as? Double,
              let y = defaults.object(forKey: Self.calibrationYKey) as? Double else { return }
        calibrationOffset = CGPoint(
            x: min(max(CGFloat(x), -Self.maxOffsetMagnitude), Self.maxOffsetMagnitude),
            y: min(max(CGFloat(y), -Self.maxOffsetMagnitude), Self.maxOffsetMagnitude)
        )
    }

    func saveCalibration() {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID) else { return }
        defaults.set(Double(calibrationOffset.x), forKey: Self.calibrationXKey)
        defaults.set(Double(calibrationOffset.y), forKey: Self.calibrationYKey)
    }
}
