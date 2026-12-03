// PlaqueClearing.swift — a phage plaque forming on a bacterial lawn, once.
// One cell near the centre of a turbid lawn turns clay (infected), swells and
// bursts, scattering progeny. The progeny infect their neighbours, which lyse
// in turn: three rounds of infection and lysis each push the clear zone
// further out. It rests on the lawn with its plaque, a few cells at the
// margin still clay (actively infected). Replaces the still contaminated plate.
import SwiftUI

enum PlaqueClearing {
    /// Seconds from the first cell to the last round's lysis; `e` beyond it draws the rest frame.
    static let duration = 1.6

    /// Radius of the lawn, in units of the square.
    static let lawnRadius = 0.365
    /// Radius of the finished plaque.
    static let restRadius = 0.45 * lawnRadius

    /// The successive rounds of infection and lysis. Each grows the clear zone
    /// (eased) from the previous round's radius to its own; the last ends at `restRadius`.
    static let rounds: [(start: Double, end: Double, radius: Double)] = [
        (0.50, 0.82, 0.40 * restRadius),
        (0.88, 1.20, 0.72 * restRadius),
        (1.26, 1.60, restRadius),
    ]

    /// Radius of the clear zone at time `e`: 0 before the first round, stepping up
    /// during each round and holding between them, `restRadius` from the end.
    static func clearRadius(at e: Double) -> Double {
        var previous = 0.0
        for round in rounds {
            if e < round.start { return previous }
            if e < round.end {
                let t = (e - round.start) / (round.end - round.start)
                return previous + (round.radius - previous) * Ease.inOut(t)
            }
            previous = round.radius
        }
        return previous
    }

    // MARK: Geometry

    /// The first infected cell, slightly off the lawn's centre, and the plaque's centre.
    static let seed: (x: Double, y: Double) = (0.52, 0.48)
    /// When the seed cell starts turning clay, is fully clay, and bursts.
    private static let infectStart = 0.15, infectFull = 0.35, burstTime = 0.45
    /// Rod length and line width, in units of the square.
    private static let rodLength = 0.028, rodWidth = 0.015
    /// How far outside a round's edge the cells are the ones it infects.
    private static let reach = 0.012
    /// Width of the band outside the final edge where infected cells stay clay.
    private static let marginBand = 0.022

    private struct Rod { let x, y, angle, dist: Double; let index: Int }

    /// 130 rods scattered over the lawn from a fixed LCG, clear of the seed cell.
    private static let rods: [Rod] = {
        var state: UInt64 = 0x9E3779B97F4A7C15
        func next() -> Double {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Double(state >> 11) / Double(1 << 53)
        }
        var out: [Rod] = []
        let limit = lawnRadius - 0.022
        while out.count < 130 {
            let r = limit * next().squareRoot(), a = 2 * Double.pi * next()
            let x = 0.5 + r * cos(a), y = 0.5 + r * sin(a), ang = Double.pi * next()
            let d = ((x - seed.x) * (x - seed.x) + (y - seed.y) * (y - seed.y)).squareRoot()
            if d < 0.03 { continue }
            out.append(Rod(x: x, y: y, angle: ang, dist: d, index: out.count))
        }
        return out
    }()

    /// Progeny directions, radians.
    private static let progenyAngles: [Double] = [0.3, 1.25, 2.2, 3.1, 4.05, 5.1]

    // MARK: Draw

    static func draw(in context: inout GraphicsContext, size: CGSize, elapsed e: Double, tint: Color) {
        let u = UnitSquare(size)
        let clear = clearRadius(at: e)
        let small = u.side < 40

        // The plate's rim.
        u.stroke(context, u.circle(0.5, 0.5, 0.405), tint.opacity(0.85), 0.035)

        // The lawn: turbid growth with a hole where the clear zone is.
        var lawn = u.circle(0.5, 0.5, lawnRadius)
        if clear > 0 { lawn.addPath(u.circle(seed.x, seed.y, clear)) }
        context.fill(lawn, with: .color(tint.opacity(small ? 0.16 : 0.12)), style: FillStyle(eoFill: true))

        // Rods: ink ones in one stroke, flashing ones in clay.
        var ink = Path(), claySet = Path()
        let half = rodLength / 2
        for (i, rod) in rods.enumerated() {
            if small && i % 2 == 1 { continue }
            if rod.dist <= clear { continue }
            if infected(rod, at: e) {
                add(rod, half, u, to: &claySet)
            } else {
                add(rod, half, u, to: &ink)
            }
        }
        let weight = max(u.len(rodWidth), UnitSquare.hairline)
        context.stroke(ink, with: .color(tint.opacity(small ? 0.38 : 0.32)),
                       style: StrokeStyle(lineWidth: weight, lineCap: .round))
        context.stroke(claySet, with: .color(clay),
                       style: StrokeStyle(lineWidth: weight * 1.25, lineCap: .round))

        // A faint denser rim where the lawn meets the plaque.
        if clear > 0 {
            u.stroke(context, u.circle(seed.x, seed.y, clear + 0.01), tint.opacity(0.2), 0.02)
        }

        // The seed cell: infected, swelling, bursting.
        if e < burstTime {
            let w = Ease.clamp((e - infectStart) / (infectFull - infectStart))
            let swell = 1 + 0.7 * Ease.inOut((e - 0.25) / (burstTime - 0.25))
            let len = rodLength * swell, wd = 0.022 * (1 + 0.5 * (swell - 1))
            let dx = len / 2 * cos(0.6), dy = len / 2 * sin(0.6)
            let cell = u.line((seed.x - dx, seed.y - dy), (seed.x + dx, seed.y + dy))
            let sw = StrokeStyle(lineWidth: max(u.len(wd), UnitSquare.hairline), lineCap: .round)
            context.stroke(cell, with: .color(tint.opacity(0.32 * (1 - w))), style: sw)
            context.stroke(cell, with: .color(clay.opacity(w)), style: sw)
        }

        // Progeny: clay dots flung a short way, covered as the clearing reaches them.
        if e >= burstTime {
            let t = Ease.out((e - burstTime) / 0.35)
            let appear = Ease.clamp((e - burstTime) / 0.06)
            for a in progenyAngles {
                let d = 0.02 + 0.06 * t
                let alpha = appear * Ease.clamp((d - clear) / 0.02)
                if alpha <= 0 { continue }
                context.fill(u.circle(seed.x + d * cos(a), seed.y + d * sin(a), 0.017),
                             with: .color(clay.opacity(alpha)))
            }
        }
    }

    private static func add(_ rod: Rod, _ half: Double, _ u: UnitSquare, to path: inout Path) {
        let dx = half * cos(rod.angle), dy = half * sin(rod.angle)
        path.move(to: u.pt(rod.x - dx, rod.y - dy))
        path.addLine(to: u.pt(rod.x + dx, rod.y + dy))
    }

    /// Whether a rod is flashing clay: newly infected ahead of a round's edge, or
    /// one of the few at the final margin that stay infected.
    private static func infected(_ rod: Rod, at e: Double) -> Bool {
        for (k, round) in rounds.enumerated() {
            let last = k == rounds.count - 1
            let inner = k == 0 ? 0 : rounds[k - 1].radius
            let outer = round.radius + (last ? marginBand : reach)
            guard rod.dist > inner && rod.dist <= outer else { continue }
            if e < round.start - 0.2 { return false }
            if last && rod.dist > restRadius + reach && rod.index % 2 == 0 { return true }
            return rod.dist <= round.radius + reach && e < round.end + 0.12
        }
        return false
    }
}
