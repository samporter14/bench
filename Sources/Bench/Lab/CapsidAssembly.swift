// CapsidAssembly.swift — a T=1 icosahedral virus capsid assembling round its genome.
//
// When a session finishes, 20 triangular faces (3 identical subunits each, the 60 of a T=1 capsid)
// snap onto a clay genome strand: first the five faces round the vertex nearest the viewer (the
// nucleus), then shell by shell across shared edges. The view is orthographic and a little off a
// 5-fold axis; the capsid turns a few degrees as it closes, then rests exactly on the closed frame.
import SwiftUI

enum CapsidAssembly {
    /// Total length of the moment; at and past this the closed capsid is drawn.
    static let duration = 1.4

    // MARK: - Model (regular icosahedron)

    /// Golden ratio.
    static let phi = (1 + 5.0.squareRoot()) / 2

    /// The 12 vertices of a regular icosahedron, (0, ±1, ±φ) and its cyclic permutations, unit length.
    static let vertices: [SIMD3<Double>] = {
        var raw: [SIMD3<Double>] = []
        for a in [-1.0, 1.0] {
            for b in [-1.0, 1.0] {
                raw.append(SIMD3(0, a, b * phi))
                raw.append(SIMD3(a, b * phi, 0))
                raw.append(SIMD3(a * phi, 0, b))
            }
        }
        return raw.map { $0 / (($0 * $0).sum()).squareRoot() }
    }()

    /// Squared distance between two vertices.
    private static func dist2(_ a: Int, _ b: Int) -> Double {
        let d = vertices[a] - vertices[b]
        return (d * d).sum()
    }

    /// Two vertices are neighbours when they are one edge length apart (the minimum distance).
    private static let adjacent: [[Bool]] = {
        var best = Double.infinity
        for i in 0..<12 { for j in (i + 1)..<12 { best = min(best, dist2(i, j)) } }
        return (0..<12).map { i in (0..<12).map { j in i != j && abs(dist2(i, j) - best) < 1e-9 } }
    }()

    /// The 20 faces: triples of mutually adjacent vertices, wound counter-clockwise seen from outside
    /// (the normal (b−a)×(c−a) points away from the origin).
    static let faces: [[Int]] = {
        var out: [[Int]] = []
        for i in 0..<12 { for j in (i + 1)..<12 where adjacent[i][j] {
            for k in (j + 1)..<12 where adjacent[i][k] && adjacent[j][k] {
                let a = vertices[i], b = vertices[j], c = vertices[k]
                let n = cross(b - a, c - a)
                out.append((n * a).sum() > 0 ? [i, j, k] : [i, k, j])
            }
        } }
        return out
    }()

    /// The 30 edges as index pairs, lower index first.
    static let edges: [[Int]] = {
        var seen = Set<[Int]>()
        for f in faces { for m in 0..<3 { seen.insert([min(f[m], f[(m + 1) % 3]), max(f[m], f[(m + 1) % 3])]) } }
        return seen.sorted { $0[0] != $1[0] ? $0[0] < $1[0] : $0[1] < $1[1] }
    }()

    private static func cross(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> SIMD3<Double> {
        SIMD3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
    }

    /// Centre of a face, on its outward normal.
    private static func centre(_ f: [Int]) -> SIMD3<Double> {
        (vertices[f[0]] + vertices[f[1]] + vertices[f[2]]) / 3
    }

    // MARK: - View

    /// Angle (degrees) the nearest 5-fold axis sits off the viewing direction at rest.
    static let axisOffDegrees = 12.0
    /// Turn about the vertical axis at the start and at the end (degrees); frozen at the end angle after `duration`.
    static let yawStartDegrees = -10.0
    static let yawEndDegrees = 8.0
    /// Pitch (degrees) tipping the nucleus axis towards the top of the well. Chosen so that, with the end yaw,
    /// the axis is exactly `axisOffDegrees` off the view at rest: cos(off) = cos(pitch)·cos(yawEnd).
    static let pitchDegrees = acos(cos(axisOffDegrees * .pi / 180) / cos(yawEndDegrees * .pi / 180)) * 180 / .pi
    /// Roll (degrees) about the view axis, which sets how the pentamer sits.
    static let rollDegrees = 18.0

    /// Rows of the fixed tilt: the nucleus vertex onto +z, then roll, then pitch. x right, y up, z towards the viewer.
    private static let tilt: [SIMD3<Double>] = {
        let e3 = vertices[0]                                   // (0, ±1, ±φ) normalised: perpendicular to x
        let e1 = SIMD3<Double>(1, 0, 0)
        let e2 = cross(e3, e1)
        let r = rollDegrees * .pi / 180, p = pitchDegrees * .pi / 180
        // Compose A (rows e1,e2,e3), Rz(r), Rx(-p) as row vectors.
        let rows = [e1, e2, e3]
        let rz = rows.map { v in SIMD3(v.x * cos(r) - v.y * sin(r), v.x * sin(r) + v.y * cos(r), v.z) }
        return rz.map { v in SIMD3(v.x, v.y * cos(p) + v.z * sin(p), -v.y * sin(p) + v.z * cos(p)) }
    }()

    /// Applies the tilt then a turn of `yaw` radians about the vertical axis.
    private static func rotate(_ v: SIMD3<Double>, yaw: Double) -> SIMD3<Double> {
        // Rows are images of the basis, so the tilted point is the combination of e-rows.
        let t = SIMD3((tilt[0] * v).sum(), (tilt[1] * v).sum(), (tilt[2] * v).sum())
        return SIMD3(t.x * cos(yaw) + t.z * sin(yaw), t.y, -t.x * sin(yaw) + t.z * cos(yaw))
    }

    private static let restYaw = yawEndDegrees * .pi / 180

    /// Rotation about the vertical axis at time `e`, in radians: eased, then frozen at the end angle.
    private static func yaw(at e: Double) -> Double {
        (yawStartDegrees + (yawEndDegrees - yawStartDegrees) * Ease.out(e / duration)) * .pi / 180
    }

    // MARK: - Order and timing

    /// The vertex nearest the viewer at rest: where the nucleus forms.
    static let nucleusVertex: Int = {
        (0..<12).max { rotate(vertices[$0], yaw: restYaw).z < rotate(vertices[$1], yaw: restYaw).z }!
    }()

    /// Face indices in assembly order: the five faces round `nucleusVertex` (nearest first, each next to one
    /// already placed), then shells by shared edges, nearer the viewer first within a shell.
    static let order: [Int] = {
        func z(_ f: Int) -> Double { rotate(centre(faces[f]), yaw: restYaw).z }
        func share(_ a: Int, _ b: Int) -> Bool { Set(faces[a]).intersection(faces[b]).count == 2 }
        var placed: [Int] = []
        var ring = (0..<20).filter { faces[$0].contains(nucleusVertex) }
        placed.append(ring.remove(at: ring.indices.max { z(ring[$0]) < z(ring[$1]) }!))
        while !ring.isEmpty {
            let cands = ring.indices.filter { i in placed.contains { share($0, ring[i]) } }
            placed.append(ring.remove(at: cands.max { z(ring[$0]) < z(ring[$1]) }!))
        }
        while placed.count < 20 {
            let shell = (0..<20).filter { f in !placed.contains(f) && placed.contains { share($0, f) } }
            placed += shell.sorted { z($0) > z($1) }
        }
        return placed
    }()

    /// Where each face sits in `order`.
    private static let rankOf: [Int] = {
        var r = [Int](repeating: 0, count: 20)
        for (k, f) in order.enumerated() { r[f] = k }
        return r
    }()

    /// Gap between one face starting to arrive and the next (s).
    static let spacing = 0.065
    /// The ranks that keep the beat: the faces the viewer sees come first in
    /// `order`, so the last five (on the far side, culled) arrive together
    /// with the fifteenth, and the visible assembly fills the time.
    static let beats = 15
    /// When the rank-th face in `order` starts to arrive (s): 0.00–0.26 for the nucleus, then the same beat.
    static func arrival(_ rank: Int) -> Double { spacing * Double(min(rank, beats - 1)) }
    /// How long each face takes to snap into place (s); the last settles at 0.91 + 0.35 = 1.26 s.
    static let travel = 0.35

    /// Short spring: 0 to 1 with a single overshoot of about 2.7 %, settled (within 0.3 %) by x = 1.
    static func spring(_ x: Double) -> Double {
        let t = Ease.clamp(x)
        if t >= 1 { return 1 }
        // A damped spring released from rest: overshoot exp(−a·π/b) = exp(−3.6),
        // about 2.7 %, at x = 0.6; under 0.3 % left at x = 1.
        let a = 6.0, b = a * Double.pi / 3.6
        return 1 - exp(-a * t) * (cos(b * t) + a / b * sin(b * t))
    }

    // MARK: - Drawing

    /// Capsid circumradius as a fraction of the square.
    private static let radius = 0.38
    /// How far (in radii) and how much larger a face starts.
    private static let startOffset = 0.25, startScale = 1.1

    /// The genome: a closed Lissajous strand, scaled to half the capsid radius.
    private static let genome: [SIMD3<Double>] = {
        let n = 240
        let raw: [SIMD3<Double>] = (0..<n).map { i in
            let t = 2 * Double.pi * Double(i) / Double(n)
            return SIMD3(cos(3 * t + 0.7),
                         cos(2 * t),
                         cos(7 * t))
        }
        let big = raw.map { ($0 * $0).sum().squareRoot() }.max()!
        return raw.map { $0 * (0.5 / big) }
    }()

    static func draw(in context: inout GraphicsContext, size: CGSize, elapsed e: Double, tint: Color) {
        let u = UnitSquare(size)
        let e = min(max(e, 0), duration)
        let yaw = yaw(at: e)
        func screen(_ v: SIMD3<Double>) -> CGPoint { let r = rotate(v, yaw: yaw); return u.pt(0.5 + radius * r.x, 0.5 - radius * r.y) }

        // Faces that have started and face the viewer, back to front.
        struct Item { let pts: [SIMD3<Double>]; let alpha: Double; let depth: Double }
        var items: [Item] = []
        for f in 0..<20 {
            let p = Ease.clamp((e - arrival(rankOf[f])) / travel)
            if e < arrival(rankOf[f]) { continue }
            let s = spring(p)
            let cen = centre(faces[f]), n = cen / (cen * cen).sum().squareRoot()
            let off = startOffset * (1 - s), sc = 1 + (startScale - 1) * (1 - s)
            let pts = faces[f].map { cen + (vertices[$0] - cen) * sc + n * off }
            let nz = rotate(n, yaw: yaw).z
            guard nz > 0 else { continue }
            items.append(Item(pts: pts, alpha: Ease.clamp(p / 0.4), depth: rotate(cen + n * off, yaw: yaw).z))
        }
        // Genome first, under the faces: whole through the gaps, dimming as the
        // front closes over it (about ten faces face the viewer).
        let covered = Ease.clamp(items.reduce(0) { $0 + $1.alpha } / 10)
        var strand = Path()
        strand.addLines(genome.map(screen))
        strand.closeSubpath()
        u.stroke(context, strand, clay.opacity(1 - 0.6 * covered), 0.035)

        for it in items.sorted(by: { $0.depth < $1.depth }) {
            let q = it.pts.map(screen)
            var tri = Path()
            tri.addLines(q); tri.closeSubpath()
            context.fill(tri, with: .color(tint.opacity(0.08 * it.alpha)))
            // The three subunits: centroid to each corner.
            let c = CGPoint(x: (q[0].x + q[1].x + q[2].x) / 3, y: (q[0].y + q[1].y + q[2].y) / 3)
            var spokes = Path()
            for corner in q { spokes.move(to: c); spokes.addLine(to: corner) }
            u.stroke(context, spokes, tint.opacity(0.3 * it.alpha), 0.02)
            u.stroke(context, tri, tint.opacity(it.alpha), 0.03)
        }
    }
}
