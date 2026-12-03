// SpecimenMomentsSnapshotTests.swift — not a check: when `CAPSID_SNAPSHOT_DIR`
// names a folder, draws the three specimen moments offscreen into it:
//   - for each of the capsid, the phage and the plaque, a strip of frames
//     labelled with their time, in light and dark, and a GIF at twice the real
//     size at 30 frames a second with the rest held (the phage also at four
//     times, and through its crossfade to the rotation; the plaque also at 24 pt);
//   - the cards in place: the Finished card with the capsid assembling and at
//     rest, the working face mid-phage, and the failure card with its plaque.
// Without the folder the tests do nothing. The drawing is the app's own.
import AppKit
import SwiftUI
import Testing
@testable import Bench

@MainActor
struct SpecimenMomentsSnapshotTests {
    typealias Look = FinishingGestureSnapshotTests.Look
    static var directory: URL? { FinishingGestureSnapshotTests.directory }
    static let fps = 30.0

    struct Moment {
        let slug: String
        let title: String
        let duration: Double
        let strip: [Double]
        let draw: @Sendable (inout GraphicsContext, CGSize, Double, Color) -> Void
    }

    static let moments: [Moment] = [
        Moment(slug: "capsid", title: "Capsid assembly (Finished card well)", duration: CapsidAssembly.duration,
               strip: [0, 0.1, 0.2, 0.3, 0.45, 0.6, 0.75, 0.9, 1.1, 1.4]) { c, s, e, tint in
            CapsidAssembly.draw(in: &c, size: s, elapsed: e, tint: tint)
        },
        Moment(slug: "phage", title: "Phage landing (working well, after a reply lands)", duration: PhageLanding.duration,
               strip: [0, PhageLanding.fibresSwing, PhageLanding.fibreContact, PhageLanding.settled, PhageLanding.baseplateStar,
                       PhageLanding.shortFibresBind, PhageLanding.contractionStart, PhageLanding.tubeThrough,
                       (PhageLanding.dnaStart + PhageLanding.dnaEnd) / 2, PhageLanding.duration]) { c, s, e, tint in
            PhageLanding.draw(in: &c, size: s, elapsed: e, tint: tint)
        },
        Moment(slug: "plaque", title: "Plaque (failure card well)", duration: PlaqueClearing.duration,
               strip: [0, 0.2, 0.35, 0.5, 0.7, 0.9, 1.1, 1.3, 1.45, 1.6]) { c, s, e, tint in
            PlaqueClearing.draw(in: &c, size: s, elapsed: e, tint: tint)
        },
    ]

    /// One well: the panel's ground, the well's 6% ink and its rounded square, and the moment.
    static func well(_ m: Moment, at e: Double, side: CGFloat, scale: CGFloat, look: Look) -> CGImage? {
        let canvas = Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(look.ground))
            context.fill(Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: size.width * 0.2),
                         with: .color(look.ink.opacity(0.06)))
            m.draw(&context, size, e, look.ink)
        }
        .frame(width: side, height: side)
        let renderer = ImageRenderer(content: canvas)
        renderer.scale = scale
        return renderer.cgImage
    }

    static func label(_ e: Double, _ m: Moment) -> String {
        e >= m.duration ? "rest \(String(format: "%.2f", m.duration)) s" : "\(String(format: "%.2f", e)) s"
    }

    static func frames(_ m: Moment, side: CGFloat, scale: CGFloat, look: Look) throws -> [CGImage] {
        var frames = try FinishingGesture.frameTimes(duration: m.duration).map { try #require(well(m, at: $0, side: side, scale: scale, look: look)) }
        let rest = try #require(well(m, at: m.duration, side: side, scale: scale, look: look))
        frames += Array(repeating: rest, count: 36)
        return frames
    }

    @Test func theMomentsAreDrawnWhenAsked() throws {
        guard let directory = Self.directory else { return }
        for m in Self.moments {
            for look in FinishingGestureSnapshotTests.looks {
                let sides: [CGFloat] = m.slug == "plaque" ? [88, 24] : [88]
                for side in sides {
                    let cells = try m.strip.map { e in
                        FinishingGestureSnapshotTests.Strip.Cell(picture: try #require(Self.well(m, at: e, side: side, scale: 2, look: look)),
                                                                 caption: side >= 40 ? Self.label(e, m) : String(format: "%.1f", e), rests: e >= m.duration)
                    }
                    let suffix = side == 88 ? "" : "-\(Int(side))pt"
                    try FinishingGestureSnapshotTests.writeStrip("\(m.title), \(Int(side)) pt", cells, look: look,
                                                                 to: directory.appendingPathComponent("\(m.slug)-strip\(suffix)-\(look.name).png"))
                }
                try FinishingGestureSnapshotTests.writeGIF(try Self.frames(m, side: 88, scale: 2, look: look), delay: 1 / Self.fps,
                                                           to: directory.appendingPathComponent("\(m.slug)-2x-\(look.name).gif"))
            }
        }
        // The phage at four times its size, slowed to half speed, so the order of
        // fibres, baseplate and sheath can be followed.
        let phage = Self.moments[1]
        for look in FinishingGestureSnapshotTests.looks {
            let frames = try Self.frames(phage, side: 88, scale: 4, look: look)
            try FinishingGestureSnapshotTests.writeGIF(frames, delay: 1 / Self.fps, to: directory.appendingPathComponent("phage-4x-\(look.name).gif"))
            try FinishingGestureSnapshotTests.writeGIF(frames, delay: 2 / Self.fps, to: directory.appendingPathComponent("phage-4x-half-speed-\(look.name).gif"))
        }
    }

    // MARK: The cards in place

    final class Clock { var now = Date(timeIntervalSinceReferenceDate: 9_000) }

    static func running(_ id: String) -> SessionStatus {
        // The turn clock reads the real time: started 42 minutes before it.
        let now = Date()
        return SessionStatus(id: id, projectID: "demo", projectName: "Screen analysis", title: "CRISPR screen hits", state: .running,
                             updatedAt: now, startedAt: now.addingTimeInterval(-42 * 60))
    }

    static func failed(_ id: String) -> SessionStatus {
        let now = Date(timeIntervalSinceReferenceDate: 8_000)
        return SessionStatus(id: id, projectID: "demo", projectName: "Assay development", title: "Buffer screen", state: .error,
                             updatedAt: now, startedAt: now.addingTimeInterval(-9 * 60))
    }

    /// Captures `model`'s panel at the moments asked (seconds after the well first asks).
    func capture(_ model: LabModel, clock: Clock, at moments: [Double], name: String, dark: Bool,
                 directory: URL, before: () -> Void = {}) async throws -> [(CGImage, String)] {
        let insights = PanelInsights()
        let finished = FinishedResults(dependencies: .init(read: { _ in .unreadable }, isReady: { false }))
        let gestures = FinishingGestures(isOn: { false })
        let start = clock.now
        var shots: [(CGImage, String)] = []
        for e in moments {
            clock.now = start.addingTimeInterval(e)
            let image = try await FinishingCardSnapshotTests.card(model, insights: insights, finished: finished, gestures: gestures,
                                                                  dark: dark, still: false)
            shots.append((image, e < 0 ? "before" : "\(String(format: "%.2f", e)) s"))
        }
        let look = FinishingGestureSnapshotTests.looks[dark ? 1 : 0]
        try FinishingGestureSnapshotTests.writePNG(try FinishingCardSnapshotTests.sheet(shots, look: look),
                                                   to: directory.appendingPathComponent("card-\(name)-\(look.name).png"))
        return shots
    }

    @Test func theCardsAreDrawnInPlaceWhenAsked() async throws {
        guard let directory = Self.directory else { return }
        let saved = SpecimenMoments.shared
        defer { SpecimenMoments.shared = saved }
        for dark in [false, true] {
            // The Finished card: a specimen with no gesture of its own (the flask's rotation), so the capsid.
            do {
                let clock = Clock()
                SpecimenMoments.shared = SpecimenMoments(isOn: { true }, now: { clock.now })
                let model = LabModel()
                model.showDemo(working: [], cards: [.finished(FinishingCardSnapshotTests.done("demo-a", title: "Plate reader QC",
                                                                                             project: "Assay development", minutes: 21))])
                _ = try await capture(model, clock: clock, at: [0, 0.35, 0.7, CapsidAssembly.duration + 2], name: "finished-capsid",
                                      dark: dark, directory: directory)
            }
            // The working face, a reply to its session having just landed: the phage, then the rotation.
            do {
                let clock = Clock()
                SpecimenMoments.shared = SpecimenMoments(isOn: { true }, now: { clock.now })
                let session = Self.running("demo-w")
                SpecimenMoments.shared.sent(session.id)
                clock.now = clock.now.addingTimeInterval(1.5)
                let model = LabModel()
                model.showDemo(working: [session], cards: [])
                _ = try await capture(model, clock: clock,
                                      at: [0, PhageLanding.fibreContact, PhageLanding.baseplateStar, PhageLanding.tubeThrough,
                                           (PhageLanding.dnaStart + PhageLanding.dnaEnd) / 2, PhageLanding.duration],
                                      name: "working-phage", dark: dark, directory: directory)
            }
            // The failure card: the plaque.
            do {
                let clock = Clock()
                SpecimenMoments.shared = SpecimenMoments(isOn: { true }, now: { clock.now })
                let model = LabModel()
                model.showDemo(working: [], cards: [.failed(Self.failed("demo-f"))])
                _ = try await capture(model, clock: clock, at: [0, 0.45, 0.9, PlaqueClearing.duration + 1], name: "failed-plaque",
                                      dark: dark, directory: directory)
            }
            // Setting off: each card as it was.
            do {
                SpecimenMoments.shared = SpecimenMoments(isOn: { false })
                let clock = Clock()
                let model = LabModel()
                model.showDemo(working: [], cards: [.failed(Self.failed("demo-g")),
                                                    .finished(FinishingCardSnapshotTests.done("demo-b", title: "Plate reader QC",
                                                                                              project: "Assay development", minutes: 21))])
                _ = try await capture(model, clock: clock, at: [5], name: "setting-off-failed", dark: dark, directory: directory)
            }
        }
    }
}
