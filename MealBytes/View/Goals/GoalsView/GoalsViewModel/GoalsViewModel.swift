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
    
    @ObservationIgnored private var initialEditingSnapshot:
    GoalsEditingSnapshot?
    @ObservationIgnored private var pendingSavedIntakes: (
        personal: Bool, macros: Bool, custom: Bool
    )?
    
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
    
    // MARK: - Save Goals Data
    func saveChanges() {
        guard pendingSavedIntakes == nil,
              let initialEditingSnapshot, isSelectedValid else { return }
        let snapshot = currentEditingSnapshot
        guard snapshot != initialEditingSnapshot else { return }
        
        let personal = snapshot.personal != initialEditingSnapshot.personal
        ? personalIntakeViewModel.intakeData : nil
        let macros = snapshot.macros != initialEditingSnapshot.macros
        ? macrosIntakeViewModel.intakeData : nil
        let custom = snapshot.custom != initialEditingSnapshot.custom
        ? customIntakeViewModel.intakeData : nil
        
        pendingSavedIntakes = (
            personal: personal != nil,
            macros: macros != nil,
            custom: custom != nil
        )
        
        mainViewModel.saveGoalsMainView(
            source: snapshot.intakeSource.rawValue,
            personal: personal,
            macros: macros,
            custom: custom
        )
    }
    
    // MARK: - Clear Goals Data
    func clearGoalsView() {
        pendingSavedIntakes = nil
        clearEditingSnapshot()
        macrosIntakeViewModel.clearMacrosIntake()
        personalIntakeViewModel.clearPersonalIntake()
        customIntakeViewModel.clearCustomIntake()
    }
    
    func conditionallyClearGoalsView() {
        macrosIntakeViewModel.conditionallyClearMacrosIntake()
        personalIntakeViewModel.conditionallyClearPersonalIntake()
        customIntakeViewModel.conditionallyClearCustomIntake()
    }
    
    // MARK: - Editing
    func beginEditing() {
        guard initialEditingSnapshot == nil else { return }
        initialEditingSnapshot = currentEditingSnapshot
        hasUnsavedChanges = false
    }
    
    func finishEditing() {
        guard let saved = pendingSavedIntakes else {
            discardUnsavedChanges()
            return
        }
        
        pendingSavedIntakes = nil
        if saved.personal { personalIntakeViewModel.markIntakeSaved() }
        if saved.macros { macrosIntakeViewModel.markIntakeSaved() }
        if saved.custom { customIntakeViewModel.markIntakeSaved() }
        clearEditingSnapshot()
    }
    
    func discardUnsavedChanges() {
        showIntakeSource = false
        guard let initialEditingSnapshot else { return }
        
        personalIntakeViewModel.restore(from: initialEditingSnapshot.personal)
        macrosIntakeViewModel.restore(from: initialEditingSnapshot.macros)
        customIntakeViewModel.restore(from: initialEditingSnapshot.custom)
        selectedIntakeSource = initialEditingSnapshot.intakeSource
        clearEditingSnapshot()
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
    
    private func clearEditingSnapshot() {
        initialEditingSnapshot = nil
        hasUnsavedChanges = false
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
    
    // MARK: - Energy Unit Changed (CustomIntakeView)
    func energyUnitChanged(to newUnit: EnergyUnit) {
        customIntakeViewModel.energyUnitChanged(to: newUnit)
    }
    
    // MARK: - Keyboard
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
    
    // MARK: - UI Helper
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
}

enum IntakeSource: String, CaseIterable, Equatable {
    case personal = "personalIntakeView"
    case macros = "macrosIntakeView"
    case custom = "customIntakeView"
    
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
