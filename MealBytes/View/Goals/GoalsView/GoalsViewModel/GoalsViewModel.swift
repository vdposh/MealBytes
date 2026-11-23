//
//  GoalsViewModel.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 05/04/2025.
//

import SwiftUI
import Observation

protocol GoalsViewModelProtocol {
    func loadGoalsData() async
    func clearGoalsView()
    func discardUnsavedChanges()
}

@Observable
final class GoalsViewModel {
    var selectedIntakeSource: IntakeSource = .personal
    var showIntakeSource: Bool = false
    
    @ObservationIgnored private let mainViewModel: MainViewModelProtocol
    @ObservationIgnored let macrosIntakeViewModel:
    MacrosIntakeViewModelProtocol
    @ObservationIgnored let personalIntakeViewModel:
    PersonalIntakeViewModelProtocol
    @ObservationIgnored let customIntakeViewModel:
    CustomIntakeViewModelProtocol
    
    @ObservationIgnored private var personalSnapshot: (() -> Void)?
    @ObservationIgnored private var macrosSnapshot: (() -> Void)?
    @ObservationIgnored private var customSnapshot: (() -> Void)?
    @ObservationIgnored private var selectedIntakeSourceSnapshot: IntakeSource?
    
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
        macrosIntakeViewModel.clearMacrosIntake()
        personalIntakeViewModel.clearPersonalIntake()
        customIntakeViewModel.clearCustomIntake()
    }

    func beginEditing() {
        guard personalSnapshot == nil,
              macrosSnapshot == nil,
              customSnapshot == nil else { return }
        personalSnapshot = personalIntakeViewModel.makeSnapshot()
        macrosSnapshot = macrosIntakeViewModel.makeSnapshot()
        customSnapshot = customIntakeViewModel.makeSnapshot()
        selectedIntakeSourceSnapshot = selectedIntakeSource
    }
    
    func discardUnsavedChanges() {
        showIntakeSource = false
        
        personalSnapshot?()
        macrosSnapshot?()
        customSnapshot?()
        
        if let selectedIntakeSourceSnapshot {
            selectedIntakeSource = selectedIntakeSourceSnapshot
        }
        
        clearEditingSnapshots()
    }
    
    private func clearEditingSnapshots() {
        personalSnapshot = nil
        macrosSnapshot = nil
        customSnapshot = nil
        selectedIntakeSourceSnapshot = nil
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
    func saveSelected() async {
        let source = selectedIntakeSource
        let selectedSnapshot: () -> Void
        switch source {
        case .personal:
            selectedSnapshot = personalIntakeViewModel.makeSnapshot()
        case .macros:
            selectedSnapshot = macrosIntakeViewModel.makeSnapshot()
        case .custom:
            selectedSnapshot = customIntakeViewModel.makeSnapshot()
        }
        
        personalSnapshot?()
        macrosSnapshot?()
        customSnapshot?()
        selectedSnapshot()

        switch source {
        case .personal:
            await personalIntakeViewModel.savePersonalIntakeView()
        case .macros:
            await macrosIntakeViewModel.saveMacrosIntakeView()
        case .custom:
            await customIntakeViewModel.saveCustomIntakeView()
        }

        clearEditingSnapshots()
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

enum IntakeSource: String, CaseIterable {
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
