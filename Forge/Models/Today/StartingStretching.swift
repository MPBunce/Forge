//
//  StartingStretching.swift
//  Forge
//

import Foundation
import SwiftData

/// "Starting Stretching" (phrakture.github.io/starting-stretching.html): nine stretches,
/// 60 seconds each, with a beginner, intermediate and advanced version of every one.
enum StartingStretching {
    enum Level: String, CaseIterable {
        case beginner = "Beginner", intermediate = "Intermediate", advanced = "Advanced"
    }

    /// Where each one should be felt, and whether it's done on both sides.
    private static let extras: [String: (feel: String, sides: Int)] = [
        "Shoulder Extension": ("The chest, the front of the shoulders and the lats.", 1),
        "Underarm Shoulder Stretch": ("The front of the shoulders and the chest.", 1),
        "Rear Hand Clasp": ("The shoulders, especially the arm reaching up from behind.", 2),
        "Full Squat": ("The groin, hips and ankles.", 1),
        "Standing Pike": ("The hamstrings and the backs of the knees.", 1),
        "Kneeling Lunge": ("The front of the hip of the kneeling leg.", 2),
        "Butterfly": ("The inner thighs and groin.", 1),
        "Backbend": ("The front of the hips, the abs and the chest.", 1),
        "Lying Twist": ("The lower back, the outer hip and the chest.", 2),
    ]

    /// (name, beginner, intermediate, advanced)
    private static let stretches: [(String, String, String, String)] = [
        ("Shoulder Extension",
         "Hands on something overhead, arms straight, palms down; push the head and chest through.",
         "Elbows on the object with the hands together as if praying; push the head and chest through.",
         "Palms facing up (a stick helps), or a dead hang from a bar with a chin-up grip."),
        ("Underarm Shoulder Stretch",
         "Seated, hands behind you on the floor about shoulder width, fingers pointing away; slide the hips forward.",
         "Seated, hands behind you held narrower than shoulder width with a stick or band; slide the hips forward.",
         "German hang: hang from a bar with the arms behind you."),
        ("Rear Hand Clasp",
         "One hand overhead, one behind the lower back; use a towel or strap to bring them together. Both sides.",
         "Grab the opposite fingers or hands behind your back. Both sides.",
         "Grab the opposite wrists behind your back. Both sides."),
        ("Full Squat",
         "Heels down, squat as deep as you can with the arms inside the knees pressing out, and hold.",
         "Heels down, squat as deep as you can with the arms pressing the knees out; sit up tall, chest and head high.",
         "Heels down in a deep squat, sitting up vertically with the toes pointing forward."),
        ("Standing Pike",
         "Hinge forward with a flat back, reaching for the floor 1–2 feet in front of your toes. Bend the knees to come up.",
         "Once below parallel with a flat back, grab the calves and pull your chest towards your knees.",
         "Bring your chest to your knees without pulling with the arms."),
        ("Kneeling Lunge",
         "Back knee down, front shin vertical; squeeze the glutes and press the hips forward with hands on the front leg. Both sides.",
         "Back knee down, front shin vertical; squeeze the glutes and press the hips forward with hands at your sides, palms forward, shoulders back. Both sides.",
         "Raise the rear foot up to the glutes and hold it with both arms. Both sides."),
        ("Butterfly",
         "Seated, soles together, hold the feet and press the knees towards the floor using strength alone.",
         "Lean forward slightly with a flat back and press the knees down with your elbows.",
         "Lean forward with a flat back, aiming chest to legs and knees to the floor."),
        ("Backbend",
         "Glute bridge: on your back, feet near the glutes, squeeze the glutes and press the hips up.",
         "Camel: kneeling, toes tucked, hold your heels and push the hips forward, looking up.",
         "Bridge (wheel): hands by your head, press up onto the head, then straighten the arms. Stop if the lower back pinches."),
        ("Lying Twist",
         "On your back, arms out, bring a bent knee across the body with shoulders down; press with the arm. Both sides.",
         "On your back, arms out, bring a straight, locked leg across the body with shoulders down; press with the arm. Both sides.",
         "On your back, arms out, bring a straight leg across the body with shoulders down and hold it with muscle alone, no arm. Both sides.")
    ]

    static let levels: [StretchRoutine] = Level.allCases.map(routine)

    static func isLevel(_ id: String) -> Bool {
        levels.contains { $0.id == id }
    }

    static func routine(_ level: Level) -> StretchRoutine {
        StretchRoutine(
            id: "starting-stretching-\(level.rawValue.lowercased())",
            name: "Starting Stretching: \(level.rawValue)",
            summary: "9 full-body stretches, 60 sec each",
            minutes: 15,
            stretches: stretches.map { name, beginner, intermediate, advanced in
                let detail: String
                switch level {
                case .beginner: detail = beginner
                case .intermediate: detail = intermediate
                case .advanced: detail = advanced
                }
                let extra = extras[name]
                // Each level's text is a few short sentences; show them as steps.
                let steps = detail.split(separator: ";").flatMap { $0.split(separator: ". ") }
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                    .map { $0.hasSuffix(".") ? $0 : $0 + "." }
                    .map { $0.prefix(1).uppercased() + $0.dropFirst() }
                return Stretch(name: name, hold: "60 sec", detail: detail, steps: steps,
                               feel: extra?.feel ?? "",
                               tip: "Hold for 60 seconds in total. If that's too long, rest and finish in shorter holds of at least 20 seconds.",
                               seconds: 60, sides: extra?.sides ?? 1)
            },
            source: "From Starting Stretching. Hold each for 60 seconds in total (split into rests of no less than 20 seconds if needed). Stop if anything hurts."
        )
    }
}
