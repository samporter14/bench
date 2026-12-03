// SpecimenMomentsTests.swift — the three specimen moments (DESIGN.md,
// "Specimen moments"): the capsid's geometry and assembly order, the phage's
// order of events, the plaque's growth, each schedule ending, and the store's
// gating (the setting, Reduce Motion and holds, played once, the landing window).
import Foundation
import Testing
@testable import Bench

struct CapsidAssemblyTests {
    typealias C = CapsidAssembly

    @Test func theIcosahedronHasTwelveVerticesTwentyFacesThirtyEdges() {
        #expect(C.vertices.count == 12)
        #expect(C.faces.count == 20)
        #expect(C.edges.count == 30)
        // Euler: V − E + F = 2.
        #expect(C.vertices.count - C.edges.count + C.faces.count == 2)
        for v in C.vertices { #expect(abs(length(v) - 1) < 1e-12) }
    }

    @Test func everyFaceIsEquilateralAndWoundOutward() {
        let edge = distance(C.vertices[C.edges[0][0]], C.vertices[C.edges[0][1]])
        for face in C.faces {
            #expect(Set(face).count == 3)
            let (a, b, c) = (C.vertices[face[0]], C.vertices[face[1]], C.vertices[face[2]])
            for (p, q) in [(a, b), (b, c), (c, a)] { #expect(abs(distance(p, q) - edge) < 1e-9) }
            let n = cross(b - a, c - a)
            #expect(dot(n, a + b + c) > 0)
        }
        // Every edge is shared by exactly two faces, and every vertex is five-fold.
        for e in C.edges {
            #expect(C.faces.filter { $0.contains(e[0]) && $0.contains(e[1]) }.count == 2)
        }
        for v in C.vertices.indices { #expect(C.faces.filter { $0.contains(v) }.count == 5) }
    }

    @Test func theOrderPlacesEveryFaceOnceGrowingFromAPentamer() {
        #expect(C.order.count == 20)
        #expect(Set(C.order) == Set(0..<20))
        // The nucleus: the five faces round one vertex.
        for f in C.order.prefix(5) { #expect(C.faces[f].contains(C.nucleusVertex)) }
        // Each later face shares an edge (two vertices) with a face already placed.
        for k in 1..<C.order.count {
            let face = Set(C.faces[C.order[k]])
            let joins = C.order.prefix(k).contains { Set(C.faces[$0]).intersection(face).count == 2 }
            #expect(joins, "face \(C.order[k]) at rank \(k)")
        }
    }

    @Test func theFacesArriveInOrderAndSettleBeforeTheEnd() {
        for k in 1..<20 { #expect(C.arrival(k) >= C.arrival(k - 1)) }
        #expect(C.arrival(19) + C.travel <= C.duration)
        // A short spring: under 3% over, and exactly in place at the end.
        let peak = stride(from: 0.0, through: 1.0, by: 0.001).map(C.spring).max()!
        #expect(peak <= 1.03)
        #expect(C.spring(1) == 1)
        #expect(C.spring(0) == 0)
    }

    private func length(_ v: SIMD3<Double>) -> Double { (v * v).sum().squareRoot() }
    private func distance(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double { length(a - b) }
    private func dot(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double { (a * b).sum() }
    private func cross(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> SIMD3<Double> {
        SIMD3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
    }
}

struct PhageLandingTests {
    typealias P = PhageLanding

    @Test func theEventsComeInTheBiologicalOrder() {
        // Fibre contact < baseplate star < short fibres bind < contraction < tube through < DNA.
        let times = [P.fibresSwing, P.fibreContact, P.settled, P.baseplateStar, P.shortFibresBind,
                     P.contractionStart, P.tubeThrough, P.dnaStart, P.dnaEnd]
        for k in 1..<times.count { #expect(times[k] > times[k - 1] || (k == 3 && times[k] >= times[k - 1]), "step \(k)") }
        #expect(P.fibreContact < P.baseplateStar)
        #expect(P.baseplateStar < P.shortFibresBind)
        #expect(P.shortFibresBind < P.contractionStart)
        #expect(P.contractionStart < P.tubeThrough)
        #expect(P.tubeThrough < P.dnaStart)
        // A short rest before the crossfade.
        #expect(P.dnaEnd <= P.duration - 0.2 + 1e-9)
    }

    @Test func theFibresTouchFirstWhileTheBodyIsStillAbove() {
        #expect(abs(P.fibreTipY(at: P.fibreContact) - P.outerMembrane) < 0.005)
        #expect(P.baseplateY(at: P.fibreContact) < P.outerMembrane - 0.05)
        // The fibre tips come down to the membrane as the swing ends, and never past it.
        for t in stride(from: 0.0, to: P.fibreContact - 0.06, by: 0.01) {
            #expect(P.fibreTipY(at: t) < P.outerMembrane - 0.001, "at \(t)")
        }
        for t in stride(from: 0.0, to: P.fibreContact, by: 0.005) {
            #expect(P.fibreTipY(at: t) <= P.outerMembrane + 1e-9, "at \(t)")
        }
        // Pinned after contact.
        for t in stride(from: P.fibreContact, through: P.duration, by: 0.05) {
            #expect(abs(P.fibreTipY(at: t) - P.outerMembrane) < 0.005, "at \(t)")
        }
    }

    @Test func theBaseplateSettlesBeforeTheSheathContracts() {
        for t in stride(from: P.settled, through: P.duration, by: 0.05) {
            #expect(abs(P.baseplateY(at: t) - P.outerMembrane) < 1e-6, "at \(t)")
        }
        for t in stride(from: 0.0, through: P.contractionStart, by: 0.02) {
            #expect(abs(P.sheathLength(at: t) - P.extendedSheath) < 1e-9, "at \(t)")
        }
    }

    @Test func theSheathContractsToAboutHalfAndDrivesTheTubeToTheInnerMembrane() {
        let ratio = P.contractedSheath / P.extendedSheath
        #expect(ratio > 0.42 && ratio < 0.48)
        #expect(abs(P.sheathLength(at: P.tubeThrough) - P.contractedSheath) < 1e-6)
        #expect(abs(P.sheathLength(at: P.duration) - P.contractedSheath) < 1e-6)
        #expect(P.innerMembrane > P.outerMembrane)
        #expect(P.tubeTipY(at: P.contractionStart) <= P.outerMembrane + 0.01)
        #expect(P.tubeTipY(at: P.tubeThrough) >= P.innerMembrane - 0.01)
        // The tube is rigid: the tip goes down by exactly what the sheath lost.
        let drop = P.tubeTipY(at: P.tubeThrough) - P.tubeTipY(at: P.contractionStart)
        #expect(abs(drop - (P.extendedSheath - P.contractedSheath)) < 1e-6)
        // Never shorter: the tip only moves down.
        var last = -Double.infinity
        for t in stride(from: 0.0, through: P.duration, by: 0.01) {
            let y = P.tubeTipY(at: t)
            #expect(y >= last - 1e-9)
            last = y
        }
    }

    @Test func theHeadEmptiesOnlyOnceTheTubeIsThrough() {
        #expect(P.dnaInHead(at: 0) == 1)
        #expect(P.dnaInHead(at: P.dnaStart - 0.001) == 1)
        #expect(P.dnaInHead(at: P.dnaEnd) == 0)
        #expect(P.dnaInHead(at: P.duration) == 0)
        #expect(P.dnaStart > P.tubeThrough)
    }
}

struct PlaqueClearingTests {
    typealias Q = PlaqueClearing

    @Test func thePlaqueGrowsInRoundsToJustUnderHalfTheLawn() {
        #expect(Q.clearRadius(at: 0) == 0)
        #expect(abs(Q.restRadius - 0.45 * Q.lawnRadius) < 1e-12)
        #expect(abs(Q.clearRadius(at: Q.duration) - Q.restRadius) < 1e-9)
        #expect(abs(Q.clearRadius(at: Q.duration + 5) - Q.restRadius) < 1e-9)
        var last = 0.0
        for t in stride(from: -0.5, through: Q.duration + 0.5, by: 0.005) {
            let r = Q.clearRadius(at: t)
            #expect(r >= last - 1e-12, "at \(t)")
            last = r
        }
        #expect(Q.rounds.count >= 2)
        for k in Q.rounds.indices {
            #expect(Q.rounds[k].end > Q.rounds[k].start)
            if k > 0 {
                #expect(Q.rounds[k].start >= Q.rounds[k - 1].end)
                #expect(Q.rounds[k].radius > Q.rounds[k - 1].radius)
            }
        }
        #expect(abs(Q.rounds.last!.radius - Q.restRadius) < 1e-12)
        #expect(Q.rounds.last!.end <= Q.duration)
    }
}

@MainActor
struct MomentScheduleTests {
    @Test func eachMomentsFramesEndAtItsDuration() {
        for duration in [CapsidAssembly.duration, PhageLanding.duration + SpecimenMoments.crossfade, PlaqueClearing.duration] {
            let began = Date(timeIntervalSinceReferenceDate: 1_000)
            let schedule = FinishingSchedule(began: began, duration: duration)
            let dates = Array(schedule.entries(from: began, mode: .normal))
            #expect(dates.first == began)
            #expect(dates.last == began.addingTimeInterval(duration))
            #expect(dates.allSatisfy { $0 <= began.addingTimeInterval(duration) })
            // Asked after it is over, there are no frames at all.
            #expect(Array(schedule.entries(from: began.addingTimeInterval(duration + 0.01), mode: .normal)).isEmpty)
        }
    }
}

@MainActor
struct SpecimenMomentsStoreTests {
    final class Clock { var now = Date(timeIntervalSinceReferenceDate: 5_000) }

    static func session(_ id: String = "s1", state: SessionState = .finished) -> SessionStatus {
        let now = Date(timeIntervalSinceReferenceDate: 4_000)
        return SessionStatus(id: id, projectID: "p", projectName: "Project", title: "Title", state: state,
                             updatedAt: now, startedAt: now.addingTimeInterval(-600), ending: .completed)
    }

    @Test func theFirstAskDecidesForGood() {
        let clock = Clock()
        let moments = SpecimenMoments(isOn: { true }, now: { clock.now })
        let key = SpecimenMoments.capsidKey(Self.session())
        let run = moments.claim(key, allowed: true)
        #expect(run?.began == clock.now)
        clock.now = clock.now.addingTimeInterval(10)
        // Asked again (a rebuilt view), the same run: it never restarts.
        #expect(moments.claim(key, allowed: true) == run)
        #expect(moments.claim(key, allowed: false) == run)
        #expect(moments.standing(key) == .played)
    }

    @Test func reduceMotionStillsAndHoldsDeclineAndItNeverPlaysLater() {
        for (reduce, still, holds) in [(true, false, false), (false, true, false), (false, false, true)] {
            let moments = SpecimenMoments(isOn: { true })
            let key = SpecimenMoments.plaqueKey(Self.session(state: .error))
            let allowed = SpecimenMoments.motionAllowed(reduceMotion: reduce, still: still, holds: holds)
            #expect(!allowed)
            #expect(moments.claim(key, allowed: allowed) == nil)
            #expect(moments.claim(key, allowed: true) == nil)
            #expect(moments.standing(key) == .declined)
        }
        #expect(SpecimenMoments.motionAllowed(reduceMotion: false, still: false, holds: false))
    }

    @Test func withTheSettingOffNothingPlays() {
        let moments = SpecimenMoments(isOn: { false })
        #expect(moments.claim(SpecimenMoments.capsidKey(Self.session()), allowed: true) == nil)
        moments.sent("s1")
        #expect(moments.claimLanding("s1", allowed: true) == nil)
    }

    @Test func theSettingIsOnByDefaultAndFollowsItsKey() {
        let scratch = ScratchDefaults.make(prefix: "SpecimenMomentsTests")
        defer { scratch.discard() }
        let defaults = scratch.defaults
        #expect(SpecimenMoments.settingIsOn(defaults))
        defaults.set(false, forKey: SettingsKey.specimenMoments)
        #expect(!SpecimenMoments.settingIsOn(defaults))
        defaults.set(true, forKey: SettingsKey.specimenMoments)
        #expect(SpecimenMoments.settingIsOn(defaults))
    }

    @Test func aLandingPlaysOnlyWithinItsWindowAndOnce() {
        let clock = Clock()
        let moments = SpecimenMoments(isOn: { true }, now: { clock.now })
        // Nothing sent: nothing plays.
        #expect(moments.claimLanding("s1", allowed: true) == nil)
        moments.sent("s1")
        clock.now = clock.now.addingTimeInterval(3)
        let run = moments.claimLanding("s1", allowed: true)
        #expect(run != nil)
        // Another session's working face plays nothing.
        #expect(moments.claimLanding("s2", allowed: true) == nil)
        // Rebuilt later, the same run (the well then shows the rotation once it is over).
        clock.now = clock.now.addingTimeInterval(20)
        #expect(moments.claimLanding("s1", allowed: true) == run)
    }

    @Test func aLandingTooLateOrDeclinedPlaysNothing() {
        let clock = Clock()
        let moments = SpecimenMoments(isOn: { true }, now: { clock.now })
        moments.sent("late")
        clock.now = clock.now.addingTimeInterval(SpecimenMoments.landingWindow + 0.5)
        #expect(moments.claimLanding("late", allowed: true) == nil)

        moments.sent("still")
        #expect(moments.claimLanding("still", allowed: false) == nil)
        #expect(moments.claimLanding("still", allowed: true) == nil)

        // A new send to the same session is a new landing.
        clock.now = clock.now.addingTimeInterval(1)
        moments.sent("still")
        #expect(moments.claimLanding("still", allowed: true) != nil)
    }

    @Test func onlyACompletedTurnGetsTheCapsid() {
        let base = Self.session()
        func ending(_ e: SessionEnding?) -> SessionStatus {
            SessionStatus(id: base.id, projectID: base.projectID, projectName: base.projectName, title: base.title,
                          state: .finished, updatedAt: base.updatedAt, startedAt: base.startedAt, ending: e)
        }
        #expect(SpecimenMoments.capsidPlays(for: ending(.completed)))
        #expect(!SpecimenMoments.capsidPlays(for: ending(.cancelled)))
        #expect(!SpecimenMoments.capsidPlays(for: ending(.replaced)))
        #expect(!SpecimenMoments.capsidPlays(for: ending(nil)))
    }

    @Test func aNewTurnIsANewMomentAndTheCapsidAndPlaqueKeysDiffer() {
        let a = Self.session()
        let b = SessionStatus(id: a.id, projectID: a.projectID, projectName: a.projectName, title: a.title, state: .finished,
                              updatedAt: a.updatedAt.addingTimeInterval(900), startedAt: a.startedAt?.addingTimeInterval(900),
                              ending: .completed)
        #expect(SpecimenMoments.capsidKey(a) != SpecimenMoments.plaqueKey(a))
        #expect(SpecimenMoments.capsidKey(a) == SpecimenMoments.capsidKey(a))
        if FinishingGestures.id(of: a) != FinishingGestures.id(of: b) {
            #expect(SpecimenMoments.capsidKey(a) != SpecimenMoments.capsidKey(b))
        }
    }
}
