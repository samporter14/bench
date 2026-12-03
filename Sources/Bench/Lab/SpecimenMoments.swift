// SpecimenMoments.swift — the three specimen moments (DESIGN.md, "Specimen
// moments", since 1.1.8): a capsid assembles in the Finished card's well, a
// phage lands in the working well when something you sent lands, and a plaque
// clears in the failure card's well. Each answers one event, plays once,
// never loops and rests on its last frame, drawn once.
//
// Settings → Specimens → "Answer with a specimen moment" (`specimenMoments`,
// on by default). Off, every well is exactly what it was: the plate that
// fills, the rotation, the contaminated plate.
//
// Like `FinishingGestures`, the first ask decides for good: a well asks
// (`claim`) when it is built; under Reduce Motion, in a still picture
// (`stillSpecimens`) and while the specimen holds a still (`SpecimenHold`),
// the answer is no, and the moment never plays later. A rebuilt view carries
// on from where the moment is, and a card that comes back finds it over.
// In memory only. Nothing here runs a timer or a task.
import SwiftUI

@MainActor
final class SpecimenMoments: ObservableObject {
    /// The app's; a capture swaps in one on its own clock.
    static var shared = SpecimenMoments()

    /// How long after a send lands its session may become the working face's
    /// head and still be answered with the phage. Later, nothing plays.
    static let landingWindow: TimeInterval = 5
    /// The phage's crossfade to the rotation, after it rests.
    static let crossfade: TimeInterval = 0.3
    /// How many moments are remembered; the oldest go first.
    static let kept = 32

    /// A moment that has begun.
    struct Run: Equatable {
        let began: Date
    }

    private enum Fate: Equatable {
        case played(Date)
        /// Asked when it could not play (Reduce Motion, a still, a hold, the
        /// setting off): the well's other picture, now and for good.
        case declined
    }

    private var fates: [String: Fate] = [:]
    private var order: [String] = []
    /// Sends that landed, by session id: when. Published, so a working well
    /// already showing that session answers too.
    @Published private(set) var landings: [String: Date] = [:]

    let isOn: () -> Bool
    let now: () -> Date

    init(isOn: @escaping () -> Bool = { SpecimenMoments.settingIsOn() }, now: @escaping () -> Date = { Date() }) {
        self.isOn = isOn
        self.now = now
    }

    /// Settings → Specimens → "Answer with a specimen moment"; on unless switched off.
    nonisolated static func settingIsOn(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: SettingsKey.specimenMoments) as? Bool ?? true
    }

    /// Whether motion may play in a well now: not under Reduce Motion, not in
    /// a still picture, not while nobody is at the Mac.
    nonisolated static func motionAllowed(reduceMotion: Bool, still: Bool, holds: Bool) -> Bool {
        !(reduceMotion || still || holds)
    }

    // MARK: Keys

    /// Whether a Finished card gets the capsid: only a turn Claude Science
    /// reported as completed. A cancelled or replaced turn, or one with no
    /// ending reported, keeps the plate that fills.
    static func capsidPlays(for session: SessionStatus) -> Bool {
        session.ending == .completed
    }

    /// A Finished card's capsid: the finish's own identity (session and turn).
    static func capsidKey(_ session: SessionStatus) -> String {
        "capsid-" + FinishingGestures.id(of: session)
    }

    /// A failure card's plaque: the failure's own identity (session and turn).
    static func plaqueKey(_ session: SessionStatus) -> String {
        "plaque-" + LabEvent(.failed, session: session).id
    }

    static func landingKey(_ sessionID: String, at landed: Date) -> String {
        "landing-\(sessionID)-\(landed.timeIntervalSinceReferenceDate)"
    }

    // MARK: Asking

    /// A well asks whether to play the moment under `key`. The first ask
    /// decides; asked again, it answers as it did.
    func claim(_ key: String, allowed: Bool) -> Run? {
        if let fate = fates[key] {
            if case .played(let began) = fate { return Run(began: began) }
            return nil
        }
        guard isOn(), allowed else {
            remember(key, .declined)
            return nil
        }
        let began = now()
        remember(key, .played(began))
        return Run(began: began)
    }

    /// Something sent from Capsid for `sessionID` landed (an Approve, or a
    /// reply from a card or the reply window).
    func sent(_ sessionID: String) {
        let at = now()
        landings = landings.filter { at.timeIntervalSince($0.value) <= Self.landingWindow }
        landings[sessionID] = at
    }

    /// The working well asks while `sessionID` is its head: the phage plays
    /// when a send for it landed within the window and has not been answered.
    func claimLanding(_ sessionID: String, allowed: Bool) -> Run? {
        guard let landed = landings[sessionID] else { return nil }
        let key = Self.landingKey(sessionID, at: landed)
        if fates[key] != nil { return claim(key, allowed: allowed) }
        guard now().timeIntervalSince(landed) <= Self.landingWindow else { return nil }
        return claim(key, allowed: allowed)
    }

    /// Whether the moment under `key` played, was declined or was never asked, for tests.
    enum Standing: Equatable { case none, played, declined }

    func standing(_ key: String) -> Standing {
        switch fates[key] {
        case nil: .none
        case .played?: .played
        case .declined?: .declined
        }
    }

    private func remember(_ key: String, _ fate: Fate) {
        if fates[key] == nil { order.append(key) }
        fates[key] = fate
        while order.count > Self.kept { fates.removeValue(forKey: order.removeFirst()) }
    }
}

// MARK: - The wells

/// One moment in a well: its frames, every 1/30 s and the last exactly at its
/// end (`FinishingSchedule`), and then none; a view built after it is over
/// draws the rest frame once.
struct MomentWell: View {
    let run: SpecimenMoments.Run?
    let duration: Double
    var now: () -> Date = { Date() }
    let draw: (inout GraphicsContext, CGSize, Double) -> Void

    var body: some View {
        Group {
            if let run, now().timeIntervalSince(run.began) < duration {
                TimelineView(FinishingSchedule(began: run.began, duration: duration)) { _ in
                    canvas(min(duration, max(0, now().timeIntervalSince(run.began))))
                }
            } else {
                canvas(duration)
            }
        }
        .accessibilityHidden(true)
    }

    private func canvas(_ elapsed: Double) -> some View {
        Canvas { context, size in draw(&context, size, elapsed) }
    }
}

/// The Finished card's well for a specimen with no closing gesture of its
/// own: the capsid assembles, or, under Reduce Motion, a still picture or a
/// hold, is there closed. With the setting off, the plate that fills.
struct CapsidOrPlateWell: View {
    let session: SessionStatus
    let tint: Color
    var moments: SpecimenMoments = .shared
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.stillSpecimens) private var stillSpecimens
    @ObservedObject private var hold = SpecimenHold.shared
    @AppStorage(SettingsKey.specimenMoments) private var setting = true

    var body: some View {
        if moments.isOn(), SpecimenMoments.capsidPlays(for: session) {
            let allowed = SpecimenMoments.motionAllowed(reduceMotion: systemReduceMotion, still: stillSpecimens, holds: hold.holds)
            MomentWell(run: moments.claim(SpecimenMoments.capsidKey(session), allowed: allowed),
                       duration: CapsidAssembly.duration, now: moments.now) { context, size, elapsed in
                CapsidAssembly.draw(in: &context, size: size, elapsed: elapsed, tint: tint)
            }
            .id(SpecimenMoments.capsidKey(session))
        } else {
            FinishedPlateWell(tint: tint)
        }
    }
}

/// The failure card's well: a plaque clears in the lawn, once. Under Reduce
/// Motion, a still picture, a hold, or with the setting off, the contaminated
/// plate, as it always was.
struct PlaqueOrPlateWell: View {
    let session: SessionStatus
    let tint: Color
    var moments: SpecimenMoments = .shared
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.stillSpecimens) private var stillSpecimens
    @ObservedObject private var hold = SpecimenHold.shared
    @AppStorage(SettingsKey.specimenMoments) private var setting = true

    var body: some View {
        let allowed = SpecimenMoments.motionAllowed(reduceMotion: systemReduceMotion, still: stillSpecimens, holds: hold.holds)
        if let run = moments.claim(SpecimenMoments.plaqueKey(session), allowed: allowed) {
            MomentWell(run: run, duration: PlaqueClearing.duration, now: moments.now) { context, size, elapsed in
                PlaqueClearing.draw(in: &context, size: size, elapsed: elapsed, tint: tint)
            }
            .id(SpecimenMoments.plaqueKey(session))
        } else {
            ContaminatedPlateWell(tint: tint)
        }
    }
}

/// The working well: the rotation, or, when something sent for this session
/// landed moments ago, the phage landing once (`PhageLanding`, 2.6 s), then a
/// 0.3 s crossfade to the rotation. Under Reduce Motion, a still picture, a
/// hold or with the setting off, the rotation (or its still) as always.
struct LandingWell: View {
    let sessionID: String
    let tint: Color
    let rotation: Rotation
    @ObservedObject var moments: SpecimenMoments = .shared
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.stillSpecimens) private var stillSpecimens
    @ObservedObject private var hold = SpecimenHold.shared

    static var total: Double { PhageLanding.duration + SpecimenMoments.crossfade }

    var body: some View {
        let allowed = SpecimenMoments.motionAllowed(reduceMotion: systemReduceMotion, still: stillSpecimens, holds: hold.holds)
        if let run = moments.claimLanding(sessionID, allowed: allowed),
           moments.now().timeIntervalSince(run.began) < Self.total {
            TimelineView(FinishingSchedule(began: run.began, duration: Self.total)) { _ in
                let elapsed = moments.now().timeIntervalSince(run.began)
                let mix = Ease.inOut((elapsed - PhageLanding.duration) / SpecimenMoments.crossfade)
                ZStack {
                    if elapsed >= PhageLanding.duration {
                        WorkingGlyph(tint: tint, rotation: rotation).opacity(mix)
                    }
                    if mix < 1 {
                        Canvas { context, size in
                            PhageLanding.draw(in: &context, size: size, elapsed: elapsed, tint: tint)
                        }
                        .opacity(1 - mix)
                    }
                }
            }
            .id(run.began)
            .accessibilityHidden(true)
        } else {
            WorkingGlyph(tint: tint, rotation: rotation)
        }
    }
}
