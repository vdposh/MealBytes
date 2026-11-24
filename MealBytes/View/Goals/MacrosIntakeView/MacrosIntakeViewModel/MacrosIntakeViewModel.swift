//
//  MacrosIntakeViewModel.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 23/03/2025.
//

import SwiftUI
import OSLog
import Observation

protocol MacrosIntakeViewModelProtocol {
    var isValid: Bool { get }
    var calories: String { get }
    var fat: String { get }
    var carbohydrate: String { get }
    var protein: String { get }
    
    func loadMacrosIntakeView() async
    func saveMacrosIntakeView() async
    func conditionallyClearMacrosIntake()
    func clearMacrosIntake()
    func normalizeInputs()
    func currentSnapshot() -> MacrosIntakeSnapshot
    func restore(from snapshot: MacrosIntakeSnapshot)
}

@Observable
final class MacrosIntakeViewModel {
    var calories: String = ""
    var fat: String = "" {
        didSet { recalculate() }
    }
    var carbohydrate: String = "" {
        didSet { recalculate() }
    }
    var protein: String = "" {
        didSet { recalculate() }
    }
    var isValid: Bool = false
    var didSaveSuccessfully: Bool = false
    var didLoadNonEmptyIntake: Bool = false
    
    @ObservationIgnored private let firestore:
    FirebaseFirestoreProtocol = FirebaseFirestore()
    @ObservationIgnored private let mainViewModel: MainViewModelProtocol
    
    init(mainViewModel: MainViewModelProtocol) {
        self.mainViewModel = mainViewModel
    }
    
    // MARK: - Load MacrosIntake Data
    func loadMacrosIntakeView() async {
        do {
            let macrosIntakeData = try await firestore
                .loadMacrosIntakeFirestore()
            
            await MainActor.run {
                calories = macrosIntakeData.calories
                fat = macrosIntakeData.fat
                carbohydrate = macrosIntakeData.carbohydrate
                protein = macrosIntakeData.protein
                didLoadNonEmptyIntake = !macrosIntakeData.calories.isEmpty ||
                !macrosIntakeData.fat.isEmpty ||
                !macrosIntakeData.carbohydrate.isEmpty ||
                !macrosIntakeData.protein.isEmpty
            }
        } catch {
            Logger.goals
                .error("loadMacrosIntake failed: \(error.localizedDescription)")
        }
    }
    
    func conditionallyClearMacrosIntake() {
        if !didSaveSuccessfully && !didLoadNonEmptyIntake {
            clearMacrosIntake()
        }
        
        didSaveSuccessfully = false
        didLoadNonEmptyIntake = false
    }
    
    func clearMacrosIntake() {
        calories = ""
        fat = ""
        carbohydrate = ""
        protein = ""
        isValid = false
    }

    func restore(from snapshot: MacrosIntakeSnapshot) {
        fat = snapshot.fat
        carbohydrate = snapshot.carbohydrate
        protein = snapshot.protein
        calories = snapshot.calories
        isValid = snapshot.isValid
    }

    func currentSnapshot() -> MacrosIntakeSnapshot {
        MacrosIntakeSnapshot(
            calories: calories,
            fat: fat,
            carbohydrate: carbohydrate,
            protein: protein,
            isValid: isValid
        )
    }
    
    // MARK: - Save MacrosIntake Data
    func saveMacrosIntakeData() async {
        let macrosIntakeData = MacrosIntake(
            calories: calories.trimmedLeadingZeros,
            fat: fat.trimmedLeadingZeros,
            carbohydrate: carbohydrate.trimmedLeadingZeros,
            protein: protein.trimmedLeadingZeros
        )
        
        do {
            try await firestore.saveMacrosIntakeFirestore(macrosIntakeData)
        } catch {
            Logger.goals
                .error(
                    "saveMacrosIntakeData failed: \(error.localizedDescription)"
                )
        }
    }
    
    func saveMacrosIntakeView() async {
        await saveMacrosIntakeData()
        
        await MainActor.run {
            didSaveSuccessfully = true
            normalizeInputs()
        }
        
        await mainViewModel.saveCurrentIntakeMainView(
            source: IntakeSource.macros.rawValue
        )
    }
    
    // MARK: - Calculation
    private func recalculate() {
        calculateCalories(
            fat: fat,
            carbohydrate: carbohydrate,
            protein: protein
        )
        
        isValid = validate(
            fat: fat,
            carbohydrate: carbohydrate,
            protein: protein
        )
    }
    
    private func validate(
        fat: String,
        carbohydrate: String,
        protein: String
    ) -> Bool {
        fat.isValidNumericInput() &&
        carbohydrate.isValidNumericInput() &&
        protein.isValidNumericInput()
    }
    
    private func calculateCalories(
        fat: String,
        carbohydrate: String,
        protein: String
    ) {
        let fatValue = fat.doubleValue ?? 0
        let carbValue = carbohydrate.doubleValue ?? 0
        let protValue = protein.doubleValue ?? 0
        
        let totalCalories = (fatValue * 9) + (carbValue * 4) + (protValue * 4)
        
        calories = totalCalories > 0
        ? totalCalories.asWhole()
        : "0"
    }
    
    // MARK: - Keyboard
    func normalizeInputs() {
        calories = calories.trimmedLeadingZeros
        fat = fat.trimmedLeadingZeros
        carbohydrate = carbohydrate.trimmedLeadingZeros
        protein = protein.trimmedLeadingZeros
    }
    
    // MARK: - Focus
    func handleFocusChange(
        focus: MacronutrientsFocus,
        didGainFocus: Bool
    ) {
        normalizeInputs()
        
        switch focus {
        case .fat:
            if didGainFocus {
            } else if fat.isValidNumericInput() {
                fat = fat.trimmedLeadingZeros
            }
            
        case .carbohydrate:
            if didGainFocus {
            } else if carbohydrate.isValidNumericInput() {
                carbohydrate = carbohydrate.trimmedLeadingZeros
            }
            
        case .protein:
            if didGainFocus {
            } else if protein.isValidNumericInput() {
                protein = protein.trimmedLeadingZeros
            }
        }
    }
    
    // MARK: - UI Helper
    var energyUnit: EnergyUnit {
        mainViewModel.energyUnit
    }
    
    var displayCalories: String {
        let kcal = calories.doubleValue ?? 0
        let display = energyUnit.fromKcal(kcal: kcal)
        return display.asWhole()
    }
}

extension MacrosIntakeViewModel: MacrosIntakeViewModelProtocol {}

#Preview {
    PreviewContentView.contentView
}

#Preview {
    PreviewGoalsView.goalsView
}
