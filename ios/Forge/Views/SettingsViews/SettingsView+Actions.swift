//
//  SettingsView+Actions.swift
//  Forge
//

import SwiftUI
import SwiftData

extension SettingsView {
    /// Training maxes are stored in lbs; show them in the chosen unit, to the nearest 0.1.
    func displayValue(_ lbs: Double) -> Double {
        guard userSettings.usesKilograms else { return lbs }
        return (WeightConverter.lbsToKg(lbs) * 10).rounded() / 10
    }
    // MARK: - Settings Management
    func initializeDefaultSettingsIfNeeded() {
        // Only initialize if no settings exist
        if settings.isEmpty {
            let defaultSettings = Settings.defaultSettings
            context.insert(defaultSettings)
            
            do {
                try context.save()
            } catch {
                print("Failed to save default settings: \(error)")
            }
        }
    }
    func updateSetting(_ update: () -> Void) {
        // Ensure we have settings in the context
        if settings.isEmpty {
            initializeDefaultSettingsIfNeeded()
        }
        
        update()
        
        do {
            try context.save()
        } catch {
            print("Failed to save settings: \(error)")
        }
    }
    private func resetToDefaults() {
        let defaultSettings = Settings.defaultSettings
        userSettings.usesKilograms = defaultSettings.usesKilograms
        userSettings.enableNotifications = defaultSettings.enableNotifications
        userSettings.enableRestTimerSound = defaultSettings.enableRestTimerSound
        userSettings.defaultRestTime = defaultSettings.defaultRestTime
        userSettings.enableProgressPhotos = defaultSettings.enableProgressPhotos
        userSettings.enableCloudSync = defaultSettings.enableCloudSync
        userSettings.showTutorial = defaultSettings.showTutorial
        userSettings.benchPressMax = defaultSettings.benchPressMax
        userSettings.squatMax = defaultSettings.squatMax
        userSettings.deadliftMax = defaultSettings.deadliftMax
        userSettings.overheadPressMax = defaultSettings.overheadPressMax
        
        do {
            try context.save()
        } catch {
            print("Failed to reset settings: \(error)")
        }
    }
}
