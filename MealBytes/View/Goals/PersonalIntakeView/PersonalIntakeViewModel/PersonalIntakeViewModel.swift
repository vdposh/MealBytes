//
//  PersonalIntakeViewModel.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 24/03/2025.
//

import SwiftUI
import OSLog
import Observation

protocol PersonalIntakeViewModelProtocol {
    var isValid: Bool { get }
    var calculatedPersonalIntake: String { get }
    var fatPercentage: Double { get }
    var carbsPercentage: Double { get }
    var proteinPercentage: Double { get }
    
    func loadPersonalIntakeView() async
    func savePersonalIntakeView() async
    func clearPersonalIntake()
    func conditionallyClearPersonalIntake()
    func currentSnapshot() -> PersonalIntakeSnapshot
    func restore(from snapshot: PersonalIntakeSnapshot)
}

@Observable
final class PersonalIntakeViewModel {
    var calculatedPersonalIntake: String = ""
    var weight: String = "" {
        didSet { recalculate() }
    }
    var height: String = "" {
        didSet { recalculate() }
    }
    var selectedSex: Sex = .notSet {
        didSet { recalculate() }
    }
    var selectedActivity: Activity = .notSelected {
        didSet { recalculate() }
    }
    var selectedWeightUnit: WeightUnit = .kg {
        didSet { recalculate() }
    }
    var selectedHeightUnit: HeightUnit = .cm {
        didSet { recalculate() }
    }
    var selectedWeightGoal: WeightGoal = .maintain {
        didSet { recalculate() }
    }
    var selectedDistribution: MacroDistribution = .balanced
    var birthDate: Date? {
        didSet { recalculate() }
    }
    var isValid: Bool = false
    var didSaveSuccessfully: Bool = false
    var didLoadNonEmptyPersonalIntake: Bool = false
    var isExpandedAge: Bool = false
    var isExpandedWeight: Bool = false
    var isExpandedHeight: Bool = false
    
    var proteinPercentage: Double { selectedDistribution.protein }
    var fatPercentage: Double { selectedDistribution.fat }
    var carbsPercentage: Double { selectedDistribution.carbs }
    
    @ObservationIgnored private let firestore:
    FirebaseFirestoreProtocol = FirebaseFirestore()
    @ObservationIgnored private let mainViewModel: MainViewModelProtocol
    
    init(mainViewModel: MainViewModelProtocol) {
        self.mainViewModel = mainViewModel
    }
    
    // MARK: - Load PersonalIntake Data
    func loadPersonalIntakeView() async {
        do {
            let personalIntakeData = try await firestore
                .loadPersonalIntakeFirestore()
            let hasAnyData = !personalIntakeData
                .calculatedPersonalIntake.isEmpty
            || !personalIntakeData.age.isEmpty
            || !personalIntakeData.weight.isEmpty
            || !personalIntakeData.height.isEmpty
            
            await MainActor.run {
                self.calculatedPersonalIntake = personalIntakeData
                    .calculatedPersonalIntake
                
                if let birthDateString = personalIntakeData.birthDate,
                   let date = ISO8601DateFormatter()
                    .date(from: birthDateString) {
                    self.birthDate = date
                } else if let legacyAge = Int(personalIntakeData.age),
                          legacyAge > 0 {
                    self.birthDate = Calendar.current.date(
                        byAdding: .year,
                        value: -legacyAge,
                        to: Date()
                    )
                }
                
                self.selectedSex = Sex(
                    rawValue: personalIntakeData.selectedSex
                ) ?? .notSet
                self.selectedActivity = Activity(
                    rawValue: personalIntakeData.selectedActivity
                ) ?? .notSelected
                self.weight = (Double(personalIntakeData.weight) ?? 0)
                    .asDecimal()
                self.selectedWeightUnit = WeightUnit(
                    rawValue: personalIntakeData.selectedWeightUnit
                ) ?? .kg
                self.height = (Double(personalIntakeData.height) ?? 0)
                    .asDecimal()
                self.selectedHeightUnit = HeightUnit(
                    rawValue: personalIntakeData.selectedHeightUnit
                ) ?? .cm
                self.selectedWeightGoal = WeightGoal(
                    rawValue: personalIntakeData.selectedWeightGoal
                ) ?? .maintain
                self.selectedDistribution = MacroDistribution(
                    rawValue: personalIntakeData.selectedDistribution ?? ""
                ) ?? .balanced
                self.didLoadNonEmptyPersonalIntake = hasAnyData
            }
        } catch {
            Logger.goals.error(
                "loadPersonalIntake failed: \(error.localizedDescription)"
            )
        }
    }
    
    func conditionallyClearPersonalIntake() {
        if !didSaveSuccessfully && !didLoadNonEmptyPersonalIntake {
            clearPersonalIntake()
        }
        
        didSaveSuccessfully = false
        didLoadNonEmptyPersonalIntake = false
    }
    
    func clearPersonalIntake() {
        calculatedPersonalIntake = ""
        weight = ""
        height = ""
        selectedSex = .notSet
        selectedActivity = .notSelected
        selectedWeightUnit = .kg
        selectedHeightUnit = .cm
        selectedWeightGoal = .maintain
        selectedDistribution = .balanced
        birthDate = nil
        isValid = false
    }

    func restore(from snapshot: PersonalIntakeSnapshot) {
        weight = snapshot.weight
        height = snapshot.height
        selectedSex = snapshot.sex
        selectedActivity = snapshot.activity
        selectedWeightUnit = snapshot.weightUnit
        selectedHeightUnit = snapshot.heightUnit
        selectedWeightGoal = snapshot.weightGoal
        selectedDistribution = snapshot.distribution
        birthDate = snapshot.birthDate
        calculatedPersonalIntake = snapshot.calculatedIntake
        isValid = snapshot.isValid
    }

    func currentSnapshot() -> PersonalIntakeSnapshot {
        PersonalIntakeSnapshot(
            calculatedIntake: calculatedPersonalIntake,
            weight: weight,
            height: height,
            sex: selectedSex,
            activity: selectedActivity,
            weightUnit: selectedWeightUnit,
            heightUnit: selectedHeightUnit,
            weightGoal: selectedWeightGoal,
            distribution: selectedDistribution,
            birthDate: birthDate,
            isValid: isValid
        )
    }
    
    // MARK: - Save PersonalIntake Data
    func savePersonalIntakeData() async {
        let personalIntakeData = PersonalIntakeData(
            calculatedPersonalIntake: calculatedPersonalIntake,
            age: age,
            birthDate: birthDate
                .map { ISO8601DateFormatter().string(from: $0) },
            selectedSex: selectedSex.rawValue,
            selectedActivity: selectedActivity.rawValue,
            weight: String(weight.doubleValue ?? 0),
            selectedWeightUnit: selectedWeightUnit.rawValue,
            height: String(height.doubleValue ?? 0),
            selectedHeightUnit: selectedHeightUnit.rawValue,
            selectedWeightGoal: selectedWeightGoal.rawValue,
            selectedDistribution: selectedDistribution.rawValue
        )
        
        do {
            try await firestore.savePersonalIntakeFirestore(
                personalIntakeData
            )
        } catch {
            Logger.goals.error(
                "savePersonalIntakeData failed: \(error.localizedDescription)"
            )
        }
    }
    
    func savePersonalIntakeView() async {
        await savePersonalIntakeData()
        
        await MainActor.run {
            didSaveSuccessfully = true
        }
        
        await mainViewModel
            .saveCurrentIntakeMainView(
                source: IntakeSource.personal.rawValue
            )
    }
    
    // MARK: - Calculation
    private func recalculate() {
        let computedAge: String = {
            guard let birthDate else { return "" }
            return String(
                max(
                    0,
                    Calendar.current.dateComponents(
                        [.year],
                        from: birthDate,
                        to: Date()
                    ).year ?? 0
                )
            )
        }()
        
        recalculatePersonalIntake(
            age: computedAge,
            weight: weight,
            height: height,
            sex: selectedSex,
            activity: selectedActivity,
            weightUnit: selectedWeightUnit,
            heightUnit: selectedHeightUnit,
            weightGoal: selectedWeightGoal
        )
        
        isValid = validate(
            age: computedAge,
            weight: weight,
            height: height,
            activity: selectedActivity,
            weightGoal: selectedWeightGoal
        )
    }
    
    private func validate(
        age: String,
        weight: String,
        height: String,
        activity: Activity,
        weightGoal: WeightGoal
    ) -> Bool {
        !age.isEmpty &&
        weight.isValidNumericInput() &&
        height.isValidNumericInput() &&
        activity != .notSelected
    }
    
    private func recalculatePersonalIntake(
        age: String,
        weight: String,
        height: String,
        sex: Sex,
        activity: Activity,
        weightUnit: WeightUnit,
        heightUnit: HeightUnit,
        weightGoal: WeightGoal
    ) {
        guard !age.isEmpty,
              weight.isValidNumericInput(),
              height.isValidNumericInput(),
              activity != .notSelected else {
            calculatedPersonalIntake = ""
            return
        }
        
        let ageValue = age.doubleValue ?? 0
        let weightValue = weight.doubleValue ?? 0
        let heightValue = height.doubleValue ?? 0
        let weightInKg = weightUnit ==
            .lbs ? weightValue * 0.453592 : weightValue
        let heightInCm = heightUnit ==
            .inches ? heightValue * 2.54 : heightValue
        
        let bmr: Double
        let activityFactor: Double
        
        switch sex {
        case .male:
            bmr = 10 * weightInKg + 6.25 * heightInCm - 5 * ageValue + 5
        case .female:
            bmr = 10 * weightInKg + 6.25 * heightInCm - 5 * ageValue - 161
        case .notSet:
            bmr = 10 * weightInKg + 6.25 * heightInCm - 5 * ageValue - 78
        }
        
        switch activity {
        case .sedentary: activityFactor = 1.2
        case .lightlyActive: activityFactor = 1.375
        case .moderatelyActive: activityFactor = 1.55
        case .veryActive: activityFactor = 1.725
        case .extraActive: activityFactor = 1.9
        case .notSelected: return
        }
        
        let tdee = bmr * activityFactor
        
        let adjustedCalories: Double
        switch weightGoal {
        case .lose:
            adjustedCalories = tdee * 0.85
        case .maintain:
            adjustedCalories = tdee
        case .gain:
            adjustedCalories = tdee * 1.15
        }
        
        calculatedPersonalIntake = max(1, adjustedCalories).asWhole()
    }
    
    // MARK: - UI Helper
    var macroNutrients: (protein: Double, fat: Double, carbs: Double)? {
        guard let calories = calculatedPersonalIntake.doubleValue,
              calories > 0 else {
            return nil
        }
        
        let proteinGrams = (calories * proteinPercentage) / 4
        let fatGrams = (calories * fatPercentage) / 9
        let carbsGrams = (calories * carbsPercentage) / 4
        
        return (proteinGrams, fatGrams, carbsGrams)
    }
    
    private var age: String {
        guard let birthDate else { return "" }
        let years = Calendar.current.dateComponents(
            [.year],
            from: birthDate,
            to: Date()
        ).year ?? 0
        return String(max(0, years))
    }
    
    var formattedBirthDate: String {
        guard let birthDate else { return "" }
        return birthDate.formatted(date: .long, time: .omitted)
    }
    
    func birthDateBinding(defaultDate: Date) -> Binding<Date> {
        Binding(
            get: { self.birthDate ?? defaultDate },
            set: { self.birthDate = $0 }
        )
    }
    
    var macroValues: [NutrientType: String] {
        let caloriesKcal = calculatedPersonalIntake.doubleValue ?? 0
        let caloriesDisplay = energyUnit.fromKcal(kcal: caloriesKcal)
        
        return [
            .calories: caloriesDisplay.asWhole(),
            .fat: (macroNutrients?.fat ?? 0).asWhole(),
            .carbohydrate: (macroNutrients?.carbs ?? 0).asWhole(),
            .protein: (macroNutrients?.protein ?? 0).asWhole()
        ]
    }
    
    var energyUnit: EnergyUnit {
        mainViewModel.energyUnit
    }
    
    var weightText: String {
        guard let value = weight.doubleValue, value > 0 else { return "" }
        return "\(weight) \(selectedWeightUnit.rawValue)"
    }
    
    var heightText: String {
        guard let value = height.doubleValue, value > 0 else { return "" }
        return "\(height) \(selectedHeightUnit.rawValue)"
    }
    
    func collapseAllSections() {
        isExpandedAge = false
        isExpandedWeight = false
        isExpandedHeight = false
    }
    
    func toggleSection(_ section: PersonalSection) {
        let willExpand = !isSectionExpanded(section)
        
        isExpandedAge = false
        isExpandedWeight = false
        isExpandedHeight = false
        
        if willExpand {
            setSection(section, expanded: true)
        }
    }
    
    private func isSectionExpanded(_ section: PersonalSection) -> Bool {
        switch section {
        case .age: return isExpandedAge
        case .weight: return isExpandedWeight
        case .height: return isExpandedHeight
        }
    }
    
    private func setSection(_ section: PersonalSection, expanded: Bool) {
        switch section {
        case .age: isExpandedAge = expanded
        case .weight: isExpandedWeight = expanded
        case .height: isExpandedHeight = expanded
        }
    }
    
    enum PersonalSection {
        case age, weight, height
    }
}

extension PersonalIntakeViewModel: PersonalIntakeViewModelProtocol {}

#Preview {
    PreviewContentView.contentView
}

#Preview {
    PreviewGoalsView.goalsView
}
