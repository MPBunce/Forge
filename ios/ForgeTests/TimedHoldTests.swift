//
//  TimedHoldTests.swift
//  ForgeTests
//

import Testing
import Foundation
@testable import Forge

struct TimedHoldTests {
    @Test func recognisesHoldsByName() {
        for name in ["Plank", "Side Plank", "Wall Sit", "Dead Hang", "L-Sit", "Hollow Body Hold", "Plank (30–60 sec)"] {
            #expect(TimedHold.looksLikeHold(name), "\(name)")
        }
        for name in ["Bench Press", "Barbell Sit-up", "Shoulder Press", "Pull-ups", "Hanging Leg Raises"] {
            #expect(!TimedHold.looksLikeHold(name), "\(name)")
        }
    }

    @Test func holdsTakeWeightLikeBodyweightLifts() {
        // A name nobody has switched, so the test doesn't depend on choices saved in the app.
        let name = "Test Wall Sit \(UUID().uuidString.prefix(6))"
        #expect(Bodyweight.isBodyweight(name))
        #expect(MovementReps.usualRange(for: name)! == TimedHold.defaultRange)
    }

    @Test func formatsSeconds() {
        #expect(TimedHold.text(45) == "45 sec")
        #expect(TimedHold.text(90) == "1:30")
        #expect(TimedHold.rangeText(30, 60) == "30–60 sec")
        #expect(TimedHold.rangeText(60, 120) == "1:00–2:00")
    }

    @Test func holdSetsAreRanged() {
        let sets = TimedHold.sets(3)
        #expect(sets.count == 3)
        #expect(sets.allSatisfy { $0.isAmrap && $0.amrapTargetReps == 30 && $0.repRangeTop == 60 && $0.reps == 30 })
    }
}
