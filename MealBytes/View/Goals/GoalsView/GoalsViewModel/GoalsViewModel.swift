//
//  GoalsViewModel.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 05/04/2025.
//

import SwiftUI
import Observation

protocol GoalsViewModelProtocol {
    var hasUnsavedChanges: Bool { get }
    
    func loadGoalsData() async
    func clearGoalsView()
    func discardUnsavedChanges()
}

@Observable
final class GoalsViewModel {
    var selectedIntakeSource: IntakeSource = .personal
    var showIntakeSource: Bool = false
    var showDiscardConfirmation: Bool = false
    
    private(set) var hasUnsavedChanges = false
    
    @ObservationIgnored private let mainViewModel: MainViewModelProtocol
    @ObservationIgnored let macrosIntakeViewModel:
    MacrosIntakeViewModelProtocol
    @ObservationIgnored let personalIntakeViewModel:
    PersonalIntakeViewModelProtocol
    @ObservationIgnored let customIntakeViewModel:
    CustomIntakeViewModelProtocol
    @ObservationIgnored private var initialEditingSnapshot: GoalsEditingSnapshot?
    
    init(
        mainViewModel: MainViewModelProtocol,
        macrosIntakeViewModel: MacrosIntakeViewModelProtocol,
        personalIntakeViewModel: PersonalIntakeViewModelProtocol,
        customIntakeViewModel: CustomIntakeViewModelProtocol
    ) {
        self.mainViewModel = mainViewModel
        self.macrosIntakeViewModel = macrosIntakeViewModel
        self.personalIntakeViewModel = personalIntakeViewModel
        self.customIntakeViewModel = customIntakeViewModel
    }
    
    // MARK: - Load Goals Data
    func loadGoalsData() async {
        async let personalIntakeTask: () = personalIntakeViewModel
            .loadPersonalIntakeView()
        async let macrosIntakeTask: () = macrosIntakeViewModel
            .loadMacrosIntakeView()
        async let customIntakeTask: () = customIntakeViewModel
            .loadCustomIntake()
        
        _ = await (personalIntakeTask, macrosIntakeTask, customIntakeTask)
        
        await MainActor.run {
            selectedIntakeSource = IntakeSource(
                rawValue: mainViewModel.intakeSource
            ) ?? .personal
            
            conditionallyClearGoalsView()
        }
    }
    
    func conditionallyClearGoalsView() {
        macrosIntakeViewModel.conditionallyClearMacrosIntake()
        personalIntakeViewModel.conditionallyClearPersonalIntake()
        customIntakeViewModel.conditionallyClearCustomIntake()
    }
    
    func clearGoalsView() {
        clearEditingSnapshot()
        macrosIntakeViewModel.clearMacrosIntake()
        personalIntakeViewModel.clearPersonalIntake()
        customIntakeViewModel.clearCustomIntake()
    }

    func beginEditing() {
        guard initialEditingSnapshot == nil else { return }
        initialEditingSnapshot = currentEditingSnapshot
        hasUnsavedChanges = false
    }
    
    func discardUnsavedChanges() {
        showIntakeSource = false
        guard let initialEditingSnapshot else { return }

        restoreIntakes(from: initialEditingSnapshot)
        selectedIntakeSource = initialEditingSnapshot.intakeSource
        clearEditingSnapshot()
    }

    private func restoreIntakes(
        from snapshot: GoalsEditingSnapshot,
        except source: IntakeSource? = nil
    ) {
        if source != .personal {
            personalIntakeViewModel.restore(from: snapshot.personal)
        }
        if source != .macros {
            macrosIntakeViewModel.restore(from: snapshot.macros)
        }
        if source != .custom {
            customIntakeViewModel.restore(from: snapshot.custom)
        }
    }

    private func clearEditingSnapshot() {
        initialEditingSnapshot = nil
        hasUnsavedChanges = false
    }

    func refreshHasUnsavedChanges() {
        guard let initialEditingSnapshot else {
            hasUnsavedChanges = false
            return
        }
        hasUnsavedChanges = currentEditingSnapshot != initialEditingSnapshot
    }

    var currentEditingSnapshot: GoalsEditingSnapshot {
        GoalsEditingSnapshot(
            intakeSource: selectedIntakeSource,
            personal: personalIntakeViewModel.currentSnapshot(),
            macros: macrosIntakeViewModel.currentSnapshot(),
            custom: customIntakeViewModel.currentSnapshot()
        )
    }
    
    // MARK: - Current Intake
    func currentIntakeSource(for source: String? = nil) -> String {
        let source = source ?? mainViewModel.intakeSource
        
        switch source {
        case IntakeSource.personal.rawValue:
            return personalIntakeViewModel.calculatedPersonalIntake
        case IntakeSource.macros.rawValue:
            return macrosIntakeViewModel.calories
        case IntakeSource.custom.rawValue:
            return customIntakeViewModel.caloriesKcal
        default:
            return ""
        }
    }
    
    func nutrientTargets(for source: String) -> NutrientTargets {
        let intakeValue = currentIntakeSource(for: source).doubleValue ?? 0
        
        switch source {
        case IntakeSource.personal.rawValue:
            guard intakeValue > 0 else { return NutrientTargets() }
            return NutrientTargets(
                calories: intakeValue,
                fat: (
                    intakeValue * personalIntakeViewModel.fatPercentage
                ) / 9,
                carbs: (
                    intakeValue * personalIntakeViewModel.carbsPercentage
                ) / 4,
                protein: (
                    intakeValue * personalIntakeViewModel.proteinPercentage
                ) / 4
            )
            
        case IntakeSource.macros.rawValue:
            return NutrientTargets(
                calories: intakeValue,
                fat: macrosIntakeViewModel.fat.doubleValue ?? 0,
                carbs: macrosIntakeViewModel.carbohydrate.doubleValue ?? 0,
                protein: macrosIntakeViewModel.protein.doubleValue ?? 0
            )
            
        case IntakeSource.custom.rawValue:
            return NutrientTargets(
                calories: intakeValue,
                fat: customIntakeViewModel.fat.doubleValue ?? 0,
                carbs: customIntakeViewModel.carbohydrate.doubleValue ?? 0,
                protein: customIntakeViewModel.protein.doubleValue ?? 0
            )
            
        default:
            return NutrientTargets()
        }
    }
    
    var isSelectedValid: Bool {
        switch selectedIntakeSource {
        case .personal:
            return personalIntakeViewModel.isValid
        case .macros:
            return macrosIntakeViewModel.isValid
        case .custom:
            return true
        }
    }
    
    // MARK: - Energy Unit Changed (CustomIntakeView)
    func energyUnitChanged(to newUnit: EnergyUnit) {
        customIntakeViewModel.energyUnitChanged(to: newUnit)
    }
    
    // MARK: - UI Helper
    var canSaveSelected: Bool {
        hasUnsavedChanges && isSelectedValid
    }

    func saveSelected() async {
        let source = selectedIntakeSource

        if let initialEditingSnapshot {
            restoreIntakes(from: initialEditingSnapshot, except: source)
        }

        switch source {
        case .personal:
            await personalIntakeViewModel.savePersonalIntakeView()
        case .macros:
            await macrosIntakeViewModel.saveMacrosIntakeView()
        case .custom:
            await customIntakeViewModel.saveCustomIntakeView()
        }

        clearEditingSnapshot()
    }
    
    func normalizeSelected() {
        switch selectedIntakeSource {
        case .personal:
            break
        case .macros:
            macrosIntakeViewModel.normalizeInputs()
        case .custom:
            customIntakeViewModel.normalizeInputs()
        }
    }
}

enum IntakeSource: String, CaseIterable, Equatable {
    case personal = "personalIntakeView"
    case macros = "macrosIntakeView"
    case custom = "customView"
    
    var title: String {
        switch self {
        case .personal: return "Personal"
        case .macros: return "Macros"
        case .custom: return "Custom"
        }
    }
    
    var description: String {
        switch self {
        case .personal:
            return "Based on the Body Profile"
        case .macros:
            return "Calculated from macronutrients"
        case .custom:
            return "Direct entry"
        }
    }
}

extension GoalsViewModel: GoalsViewModelProtocol {}

#Preview {
    PreviewContentView.contentView
}
