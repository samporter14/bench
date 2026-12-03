// PhageLanding.swift — a T4 phage infecting a Gram-negative cell, once.
//
// The moment shows the order of events, and the order is the point:
//   1. the phage hangs above the cell envelope (outer membrane, thin
//      peptidoglycan, inner membrane), its long tail fibres folded up
//      against the sheath (retracted);
//   2. the fibres swing down and out, and their tips touch the outer
//      membrane first, while the body is still well above it;
//   3. the body lowers with the fibre tips pinned (the knees bend), the
//      baseplate settles on the membrane and opens from hexagon to star,
//      and the short tail fibres unfold from beneath it and bind;
//   4. only then the sheath contracts, from the baseplate up, to 0.45 of
//      its length; the head follows it down while the rigid tube keeps its
//      length, so its tip is driven through the outer membrane and the
//      peptidoglycan to the inner membrane;
//   5. clay DNA runs from the head down the tube into the cytoplasm, where
//      it rests as a short loose strand; the head is left empty.
// Everything is a pure function of the elapsed time `e`.

import SwiftUI

enum PhageLanding {
    static let duration = 2.6

    // MARK: Timeline (seconds), strictly in this order

    /// The long tail fibres start to swing down and out of their folded pose.
    static let fibresSwing = 0.30
    /// The fibre tips touch the outer membrane (reversible binding); the
    /// baseplate is still 0.09 above it.
    static let fibreContact = 0.70
    /// The baseplate is down on the outer membrane.
    static let settled = 1.00
    /// The baseplate has opened, hexagon to six-pointed star.
    static let baseplateStar = 1.14
    /// The short tail fibres have unfolded from beneath the plate and bound.
    static let shortFibresBind = 1.28
    /// The sheath begins to contract (the bottom segment first).
    static let contractionStart = 1.36
    /// Contraction is done: the tube tip is at the inner membrane.
    static let tubeThrough = 1.62
    /// DNA begins to leave the head.
    static let dnaStart = 1.68
    /// The head is empty and the DNA lies in the cytoplasm (then a short rest).
    static let dnaEnd = 2.30

    // MARK: Geometry (unit square, y down)

    /// y of the outer membrane line.
    static let outerMembrane = 0.70
    /// y of the thin peptidoglycan layer between the membranes.
    static let peptidoglycan = 0.755
    /// y of the inner membrane line.
    static let innerMembrane = 0.81
    /// Sheath length when extended (T4: 925 Å).
    static let extendedSheath = 0.19
    /// Sheath length when contracted (T4: about 420 Å, 0.45 of extended).
    static let contractedSheath = 0.45 * extendedSheath
    /// Length of the rigid inner tube; it never changes.
    static let tubeLength = 0.26

    // MARK: Pure model

    /// Y of the baseplate's underside: a slow descent, a pause while the
    /// fibres bind, then the body lowers onto the outer membrane.
    static func baseplateY(at e: Double) -> Double {
        let t = clock(e)
        if t >= settled { return outerMembrane }
        if t <= fibreContact {
            return startBaseplate + (contactBaseplate - startBaseplate) * Ease.inOut(t / fibreContact)
        }
        return contactBaseplate + (outerMembrane - contactBaseplate) * Ease.inOut(progress(t, fibreContact, settled))
    }

    /// Length of the contractile sheath: extended until `contractionStart`,
    /// then each segment shortens in turn from the baseplate up, to
    /// `contractedSheath` at `tubeThrough`.
    static func sheathLength(at e: Double) -> Double {
        let s = progress(clock(e), contractionStart, tubeThrough)
        if s <= 0 { return extendedSheath }
        if s >= 1 { return contractedSheath }
        let mean = (0..<segments).reduce(0.0) { $0 + segmentContraction($1, s) } / Double(segments)
        return extendedSheath * (1 - (1 - contractedSheath / extendedSheath) * mean)
    }

    /// Y of the top of the head (it moves down as the sheath shortens).
    static func headTopY(at e: Double) -> Double {
        sheathTopY(at: e) - neck - headHeight
    }

    /// Y of the lower tip of the inner tube: it travels with the head, so
    /// as the sheath shortens the tube is driven out beneath the baseplate.
    static func tubeTipY(at e: Double) -> Double {
        sheathTopY(at: e) + tubeLength
    }

    /// Y of the tips of the long tail fibres.
    static func fibreTipY(at e: Double) -> Double {
        fibreChain(clock(e)).tip.1
    }

    /// How much DNA is left in the head: 1 full, 0 empty.
    static func dnaInHead(at e: Double) -> Double {
        1 - Ease.inOut(progress(clock(e), dnaStart, dnaEnd))
    }

    // MARK: Private geometry

    private static let startBaseplate = 0.545
    private static let contactBaseplate = 0.61
    private static let headWidth = 0.15
    private static let headHeight = 0.25
    private static let neck = 0.025
    /// Half the baseplate's height (its underside to its centre).
    private static let plateHalf = 0.05
    /// The sheath's foot sits this far above the plate's centre.
    private static let sheathFoot = 0.016
    private static let rimClosed = 0.09
    private static let rimStar = 0.16
    private static let starInner = 0.035
    private static let segments = 7
    private static let stagger = 0.07
    private static let sheathHalfExtended = 0.05
    private static let sheathHalfContracted = 0.072
    private static let fibreLink = 0.13
    private static let fibreSpread = 0.29
    private static let foldedProximal = -(Double.pi / 2 - 0.12)
    private static let foldedDistal = Double.pi / 2 + 0.10

    private static func clock(_ e: Double) -> Double { min(max(e, 0), duration) }
    private static func progress(_ e: Double, _ a: Double, _ b: Double) -> Double { Ease.clamp((e - a) / (b - a)) }

    private static func segmentContraction(_ i: Int, _ s: Double) -> Double {
        Ease.inOut((s - Double(i) * stagger) / (1 - Double(segments - 1) * stagger))
    }

    private static func sheathBottomY(at e: Double) -> Double {
        baseplateY(at: e) - plateHalf - sheathFoot
    }

    private static func sheathTopY(at e: Double) -> Double {
        sheathBottomY(at: e) - sheathLength(at: e)
    }

    private static func openness(_ t: Double) -> Double { Ease.inOut(progress(t, settled, baseplateStar)) }

    /// Half-width of the baseplate across its lateral points.
    private static func rim(_ t: Double) -> Double { rimClosed + (rimStar - rimClosed) * openness(t) }

    /// Two-link chain from A (right side, offsets from the axis) to a fixed
    /// tip T; the knee bends up and outward.
    private static func knee(_ a: (Double, Double), _ tip: (Double, Double)) -> (Double, Double) {
        let dx = tip.0 - a.0, dy = tip.1 - a.1
        let d = max(hypot(dx, dy), 1e-9)
        let half = min(d / 2, fibreLink)
        let h = (fibreLink * fibreLink - half * half).squareRoot()
        return (a.0 + dx / 2 + h * dy / d, a.1 + dy / 2 - h * dx / d)
    }

    /// The link angles of the fully swung chain at the moment of contact.
    private static let contactAngles: (Double, Double) = {
        let a = (rimClosed, contactBaseplate - plateHalf)
        let tip = (fibreSpread, outerMembrane)
        let k = knee(a, tip)
        return (atan2(k.1 - a.1, k.0 - a.0), atan2(tip.1 - k.1, tip.0 - k.0))
    }()

    /// The right-hand long fibre as (attachment, knee, tip), x as an offset
    /// from the axis. Folded, then swinging by link angle until contact,
    /// then the tip stays pinned and the knee solves the two-link chain.
    private static func fibreChain(_ t: Double) -> (a: (Double, Double), k: (Double, Double), tip: (Double, Double)) {
        let a = (rim(t), baseplateY(at: t) - plateHalf)
        if t >= fibreContact {
            let tip = (fibreSpread, outerMembrane)
            return (a, knee(a, tip), tip)
        }
        let s = Ease.inOut(progress(t, fibresSwing, fibreContact))
        let p = foldedProximal + (contactAngles.0 - foldedProximal) * s
        let q = foldedDistal + (contactAngles.1 - foldedDistal) * s
        let k = (a.0 + fibreLink * cos(p), a.1 + fibreLink * sin(p))
        return (a, k, (k.0 + fibreLink * cos(q), k.1 + fibreLink * sin(q)))
    }

    /// The loose strand of DNA in the cytoplasm, from the tube's tip down.
    private static func strand(_ tip: Double) -> [(Double, Double)] {
        (0...28).map { i in
            let s = Double(i) / 28
            return (0.5 + 0.055 * sin(s * 7.5) * (0.25 + 0.75 * s), tip + 0.13 * s)
        }
    }

    private static func trimmed(_ pts: [(Double, Double)], from a: Double, to b: Double) -> [(Double, Double)] {
        var out: [(Double, Double)] = []
        var acc = 0.0
        for i in 0..<(pts.count - 1) {
            let p = pts[i], q = pts[i + 1]
            let l = hypot(q.0 - p.0, q.1 - p.1)
            let lo = max(a, acc), hi = min(b, acc + l)
            if hi > lo && l > 0 {
                let f0 = (lo - acc) / l, f1 = (hi - acc) / l
                if out.isEmpty { out.append((p.0 + (q.0 - p.0) * f0, p.1 + (q.1 - p.1) * f0)) }
                out.append((p.0 + (q.0 - p.0) * f1, p.1 + (q.1 - p.1) * f1))
            }
            acc += l
        }
        return out
    }

    /// Where the tube tip finally rests (read once contraction is done).
    private static var tipAtRest: Double { tubeTipY(at: tubeThrough) }

    // MARK: Drawing

    static func draw(in context: inout GraphicsContext, size: CGSize, elapsed e: Double, tint: Color) {
        let u = UnitSquare(size)
        let t = clock(e)
        let by = baseplateY(at: t)
        let cy = by - plateHalf
        let open = openness(t)

        // The envelope: outer membrane, peptidoglycan (dashed, thin), inner membrane.
        u.stroke(context, u.line((0.07, outerMembrane), (0.93, outerMembrane)), tint, 0.035)
        u.stroke(context, u.line((0.07, innerMembrane), (0.93, innerMembrane)), tint, 0.035)
        context.stroke(u.line((0.07, peptidoglycan), (0.93, peptidoglycan)), with: .color(tint.opacity(0.6)),
                       style: StrokeStyle(lineWidth: max(u.len(0.025), 0.8), lineCap: .round, dash: [u.len(0.012), u.len(0.03)]))

        // Short tail fibres: unfold from beneath the plate, then bind.
        if t >= settled {
            let p = Ease.inOut(progress(t, settled, shortFibresBind))
            let theta = -1.2 + (0.27 + 1.2) * p
            for side in [-1.0, 1.0] {
                let s0 = (0.5 + side * 0.03, cy + 0.012)
                let len = 0.075 * p
                let end = (s0.0 + side * len * cos(theta), s0.1 + len * sin(theta))
                u.stroke(context, u.line(s0, end), tint, 0.03)
                if t >= shortFibresBind {
                    let pop = Ease.out((t - shortFibresBind) / 0.08)
                    context.fill(u.circle(end.0, outerMembrane, 0.014 * pop), with: .color(tint))
                }
            }
        }

        // Long tail fibres: a proximal and a distal link, a knee between.
        let chain = fibreChain(t)
        for side in [-1.0, 1.0] {
            let pts = [chain.a, chain.k, chain.tip].map { (0.5 + side * $0.0, $0.1) }
            u.stroke(context, u.polyline(pts), tint, 0.034)
            if t >= fibreContact {
                let pop = Ease.out((t - fibreContact) / 0.08)
                context.fill(u.circle(pts[2].0, pts[2].1, 0.016 * pop), with: .color(tint))
            }
        }

        // Sheath: stacked segments (rungs) around the tube's channel.
        let sb = sheathBottomY(at: t)
        let s = progress(t, contractionStart, tubeThrough)
        let cs = (0..<segments).map { segmentContraction($0, s) }
        let ratio = contractedSheath / extendedSheath
        var boundary = [sb]
        var halves: [Double] = []
        for i in 0..<segments {
            boundary.append(boundary[i] - extendedSheath / Double(segments) * (1 - (1 - ratio) * cs[i]))
            halves.append(sheathHalfExtended + (sheathHalfContracted - sheathHalfExtended) * cs[i])
        }
        var left: [(Double, Double)] = [(0.5 - halves[0], boundary[0])]
        var right: [(Double, Double)] = [(0.5 + halves[0], boundary[0])]
        for i in 0..<segments {
            let w = i + 1 < segments ? (halves[i] + halves[i + 1]) / 2 : halves[i]
            left.append((0.5 - w, boundary[i + 1]))
            right.append((0.5 + w, boundary[i + 1]))
        }
        u.stroke(context, u.polyline(left), tint, 0.024)
        u.stroke(context, u.polyline(right), tint, 0.024)
        for k in 0...segments {
            let i = min(k, segments - 1)
            let w = k == 0 || k == segments ? halves[i] : (halves[k - 1] + halves[k]) / 2
            let thick = max(0.55 * (extendedSheath / Double(segments)) * (1 - (1 - ratio) * cs[i]), 0.009)
            for side in [-1.0, 1.0] {
                u.stroke(context, u.line((0.5 + side * w, boundary[k]), (0.5 + side * 0.022, boundary[k])), tint.opacity(0.85), thick)
            }
        }

        // Baseplate: twelve vertices that morph hexagon to star, flattened.
        let ra = rim(t)
        let rb = 0.866 * rimClosed + (starInner - 0.866 * rimClosed) * open
        let squash = plateHalf / (0.866 * ra)
        let plate = (0..<12).map { k -> (Double, Double) in
            let a = Double(k) * .pi / 6
            let r = k % 2 == 0 ? ra : rb
            return (0.5 + r * cos(a), cy + r * squash * sin(a))
        }
        var plateShape = u.polyline(plate)
        plateShape.closeSubpath()
        context.fill(plateShape, with: .color(tint.opacity(0.3)))
        u.stroke(context, plateShape, tint, 0.02)

        // Inner tube: two thin lines closing to a point, driven out through the plate.
        let tubeTop = sheathTopY(at: t)
        let tip = tubeTipY(at: t)
        let tube: [(Double, Double)] = [(0.5 - 0.017, tubeTop), (0.5 - 0.017, tip - 0.022), (0.5, tip),
                                        (0.5 + 0.017, tip - 0.022), (0.5 + 0.017, tubeTop)]
        u.stroke(context, u.polyline(tube), tint, 0.013)

        // Neck collar and the head: a prolate hexagon.
        let headBottom = tubeTop - neck
        let hc = headBottom - headHeight / 2
        let hw = headWidth / 2, hh = headHeight / 2
        u.stroke(context, u.ellipse(0.5, headBottom + neck / 2, 0.12, 0.022), tint, 0.02)
        let hexagon = [(0.0, -hh), (hw, -hh / 2), (hw, hh / 2), (0.0, hh), (-hw, hh / 2), (-hw, -hh / 2)]
            .map { (0.5 + $0.0, hc + $0.1) }

        // DNA in the head: an inset clay hexagon whose level drains.
        let inHead = dnaInHead(at: t)
        if inHead > 0 {
            let inset = hexagon.map { (0.5 + ($0.0 - 0.5) * 0.7, hc + ($0.1 - hc) * 0.7) }
            let bottom = hc + hh * 0.7
            let level = bottom - inHead * hh * 1.4
            var fill = u.polyline(inset)
            fill.closeSubpath()
            var clipped = context
            clipped.clip(to: Path(CGRect(x: u.origin.x, y: u.origin.y + u.len(level), width: u.side, height: u.len(bottom - level + 0.01))))
            clipped.fill(fill, with: .color(clay))
        }
        var outline = u.polyline(hexagon)
        outline.closeSubpath()
        u.stroke(context, outline, tint, 0.04)

        // DNA running down the tube and into the cytoplasm.
        if t > dnaStart {
            let q = progress(t, dnaStart, dnaEnd)
            let entry = headBottom - 0.02
            let path = [(0.5, entry), (0.5, tipAtRest)] + strand(tipAtRest)
            var total = 0.0
            for i in 0..<(path.count - 1) { total += hypot(path[i + 1].0 - path[i].0, path[i + 1].1 - path[i].1) }
            let inTube = tipAtRest - entry
            let front = Ease.out(q / 0.55) * total
            let tail = inTube * Ease.inOut((q - 0.2) / 0.8)
            let inside = trimmed(path, from: tail, to: min(front, inTube))
            if inside.count > 1 { u.stroke(context, u.polyline(inside), clay, 0.016) }
            let cell = trimmed(path, from: max(tail, inTube), to: front)
            if cell.count > 1 { u.stroke(context, u.polyline(cell), clay, 0.03) }
        }
    }
}
