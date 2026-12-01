//
//  CustomIntakeViewModel.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 12.08.2026.
//

import SwiftUI
import OSLog
import Observation

protocol CustomIntakeViewModelProtocol {
    var caloriesKcal: String { get }
    var fat: String { get }
    var carbohydrate: String { get }
    var protein: String { get }
    var intakeData: CustomIntake { get }
    
    func loadCustomIntake() async
    func markIntakeSaved()
    func conditionallyClearCustomIntake()
    func clearCustomIntake()
    func normalizeInputs()
    func energyUnitChanged(to newUnit: EnergyUnit)
    func currentSnapshot() -> CustomIntakeSnapshot
    func restore(from snapshot: CustomIntakeSnapshot)
}

@Observable
final class CustomIntakeViewModel {
    var calories: String = ""
    var protein: String = ""
    var fat: String = ""
    var carbohydrate: String = ""
    var didSaveSuccessfully: Bool = false
    var didLoadNonEmptyCustomIntake: Bool = false
    
    @ObservationIgnored private var lastEnergyUnit: EnergyUnit
    
    @ObservationIgnored private let mainViewModel: MainViewModelProtocol
    @ObservationIgnored private let firestore:
    FirebaseFirestoreProtocol = FirebaseFirestore()
    
    init(mainViewModel: MainViewModelProtocol) {
        self.mainViewModel = mainViewModel
        self.lastEnergyUnit = mainViewModel.energyUnit
    }
    
    // MARK: - Load CustomIntake Data
    func loadCustomIntake() async {
        do {
            let data = try await firestore.loadCustomIntakeFirestore()
            
            await MainActor.run {
                let kcal = data.calories.doubleValue ?? 0
                let display = mainViewModel.energyUnit.fromKcal(kcal: kcal)
                calories = display > 0 ? display.asWhole(grouping: false) : ""
                fat = data.fat
                carbohydrate = data.carbohydrate
                protein = data.protein
                lastEnergyUnit = mainViewModel.energyUnit
                didLoadNonEmptyCustomIntake = !data.calories.isEmpty ||
                !data.fat.isEmpty ||
                !data.carbohydrate.isEmpty ||
                !data.protein.isEmpty
            }
        } catch {
            Logger.goals
                .error("loadCustomIntake failed: \(error.localizedDescription)")
        }
    }
    
    // MARK: - Save CustomIntake Data
    var intakeData: CustomIntake {
        CustomIntake(
            calories: caloriesKcal,
            fat: fat.trimmedLeadingZeros,
            carbohydrate: carbohydrate.trimmedLeadingZeros,
            protein: protein.trimmedLeadingZeros
        )
    }
    
    func markIntakeSaved() {
        didSaveSuccessfully = true
        normalizeInputs()
    }
    
    // MARK: - Clear CustomIntake Data
    func clearCustomIntake() {
        calories = ""
        protein = ""
        fat = ""
        carbohydrate = ""
    }
    
    func conditionallyClearCustomIntake() {
        if !didSaveSuccessfully && !didLoadNonEmptyCustomIntake {
            clearCustomIntake()
        }
        
        didSaveSuccessfully = false
        didLoadNonEmptyCustomIntake = false
    }
    
    // MARK: - Editing
    func currentSnapshot() -> CustomIntakeSnapshot {
        CustomIntakeSnapshot(
            calories: calories,
            protein: protein,
            fat: fat,
            carbohydrate: carbohydrate,
            energyUnit: lastEnergyUnit
        )
    }
    
    func restore(from snapshot: CustomIntakeSnapshot) {
        calories = snapshot.calories
        protein = snapshot.protein
        fat = snapshot.fat
        carbohydrate = snapshot.carbohydrate
        lastEnergyUnit = snapshot.energyUnit
    }
    
    // MARK: - Energy Unit
    func energyUnitChanged(to newUnit: EnergyUnit) {
        guard newUnit != lastEnergyUnit else { return }
        
        let currentValue = calories.doubleValue ?? 0
        let kcal = lastEnergyUnit.toKcal(value: currentValue)
        let newValue = newUnit.fromKcal(kcal: kcal)
        
        calories = newValue > 0 ? newValue.asWhole(grouping: false) : ""
        lastEnergyUnit = newUnit
    }
    
    var caloriesKcal: String {
        let kcal = lastEnergyUnit
            .toKcal(value: calories.doubleValue ?? 0)
        return kcal > 0 ? kcal.asWhole(grouping: false) : ""
    }
    
    // MARK: - Keyboard
    func normalizeInputs() {
        calories = calories.trimmedLeadingZeros
        protein = protein.trimmedLeadingZeros
        fat = fat.trimmedLeadingZeros
        carbohydrate = carbohydrate.trimmedLeadingZeros
    }
    
    // MARK: - Focus
    func handleFocusChange(
        focus: CustomIntakeFocus,
        didGainFocus: Bool
    ) {
        normalizeInputs()
        
        switch focus {
        case .calories:
            if didGainFocus {
            } else if calories.isValidNumericInput() {
                calories = calories.trimmedLeadingZeros
            }
            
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
}

extension CustomIntakeViewModel: CustomIntakeViewModelProtocol {}

#Preview {
    PreviewContentView.contentView
}
