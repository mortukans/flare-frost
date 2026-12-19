// HapticsPlayer.swift
// Haptics from the plan: soft tap on landing, click on levers and plates, strong buzz on death,
// double pulse at the door. UIKit feedback generators (Core Haptics patterns can replace these later).

import UIKit

enum HapticsPlayer {
    private static let lightGen = UIImpactFeedbackGenerator(style: .light)
    private static let softGen = UIImpactFeedbackGenerator(style: .soft)
    private static let mediumGen = UIImpactFeedbackGenerator(style: .medium)
    private static let rigidGen = UIImpactFeedbackGenerator(style: .rigid)
    private static let notify = UINotificationFeedbackGenerator()
    private static let select = UISelectionFeedbackGenerator()

    static func light() { lightGen.impactOccurred(intensity: 0.6) }
    static func soft() { softGen.impactOccurred(intensity: 0.5) }
    static func medium() { mediumGen.impactOccurred() }
    static func click() { select.selectionChanged() }
    static func death() { notify.notificationOccurred(.error) }
    static func success() { notify.notificationOccurred(.success) }
    static func door() {
        rigidGen.impactOccurred()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { rigidGen.impactOccurred() }
    }
}
