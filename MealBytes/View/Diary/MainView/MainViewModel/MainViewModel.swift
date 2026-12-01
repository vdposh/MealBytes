//
//  MainViewModel.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 14/03/2025.
//

import SwiftUI
import OSLog
import Observation

protocol MainViewModelProtocol {
    var date: Date { get set }
    var displayGoals: Bool { get }
    var energyUnit: EnergyUnit { get }
    var intakeSource: String { get }
    
    func loadMainData() async
    func saveGoalsMainView(
        source: String,
        personal: PersonalIntakeData?,
        macros: MacrosIntake?,
        custom: CustomIntake?
    )
    func setDisplayGoals(_ display: Bool) async
    func setEnergyUnit(_ unit: EnergyUnit) async
    func filteredMealItems(for mealType: MealType, on date: Date) -> [MealItem]
    func addMealItemMainView(_ item: MealItem, to: MealType, for: Date)
    func updateMealItemMainView(_ item: MealItem, from: MealType, on: Date)
    func deleteMealItemMainView(
        with id: UUID,
        for mealType: MealType,
        on date: Date?,
        animated: Bool
    )
    func setSectionExpanded(for mealType: MealType, to isExpanded: Bool)
    func refreshDay()
    func resetMainState()
}

@Observable
final class MainViewModel {
    var date = Date() {
        didSet {
            handleDateChange(from: oldValue, to: date)
        }
    }
    var mealItemsByDate: [String: [MealType: [MealItem]]] = [:] {
        didSet {
            if !selectedItems.isEmpty {
                selectedItems.formIntersection(selectableItemIDs)
            }
        }
    }
    private(set) var selectedItems = Set<MealItem.ID>()
    private var percentageMode: PercentageMode?
    private var dateMoveTarget: DateMoveTarget?
    private var selectionMealType: MealType?
    
    var nutrientSummaries: [NutrientType: Double]
    var expandedSections: [MealType: Bool] = [:]
    var energyUnit: EnergyUnit = .kcal
    var selectedMealType: MealType?
    var selectedFoodItem: MealItem?
    var mealTypeToClear: MealType?
    var itemMoveDate: Date = Date()
    var intakeSource: String = ""
    var nutrientTargets = NutrientTargets()
    var showDatePicker: Bool = false
    var showItemDatePicker: Bool = false
    var showGoals: Bool = false
    var displayGoals: Bool = true
    var showNutrientTotals: Bool = false
    var showClearDayAlert: Bool = false
    var showDeleteDialog: Bool = false
    var showClearMealTypeAlert: Bool = false
    var isExpanded: Bool = false
    var isTodaySelected: Bool = true
    var isEditingActive: Bool = false
    var isActivatingEditMode: Bool = false
    
    @ObservationIgnored let calendar = Calendar.current
    
    @ObservationIgnored private let firestore:
    FirebaseFirestoreProtocol = FirebaseFirestore()
    @ObservationIgnored lazy var searchViewModel:
    SearchViewModelProtocol = SearchViewModel(
        mainViewModel: self
    )
    @ObservationIgnored lazy var goalsViewModel = GoalsViewModel(
        mainViewModel: self,
        macrosIntakeViewModel: MacrosIntakeViewModel(mainViewModel: self),
        personalIntakeViewModel: PersonalIntakeViewModel(mainViewModel: self),
        customIntakeViewModel: CustomIntakeViewModel(mainViewModel: self)
    )
    
    init() {
        var summaries = [NutrientType: Double]()
        var sections = [MealType: Bool]()
        
        NutrientType.allCases.forEach { summaries[$0] = 0.0 }
        MealType.allCases.forEach { sections[$0] = true }
        
        self.nutrientSummaries = summaries
        self.expandedSections = sections
    }
    
    // MARK: - Load Main Data
    func loadMainData() async {
        async let mealItemsTask: () = loadMealItemsMainView()
        async let displayGoalsTask: () = loadDisplayGoalsMainView()
        async let energyUnitTask: () = loadEnergyUnitMainView()
        async let percentageModeTask: () = loadPercentageMode()
        async let intakeTask: () = loadIntakeMainView()
        async let bookmarksTask: () = searchViewModel.loadSearchViewData()
        
        _ = await (
            mealItemsTask,
            displayGoalsTask,
            intakeTask,
            bookmarksTask,
            energyUnitTask,
            percentageModeTask
        )
        
        await goalsViewModel.loadGoalsData()
        
        await MainActor.run {
            self.nutrientTargets = computeNutrientTargets(for: intakeSource)
        }
    }
    
    // MARK: - Load Meal Item
    private func loadMealItemsMainView() async {
        do {
            let mealItems = try await firestore.loadMealItemsFirestore()
            
            await MainActor.run {
                var grouped: [String: [MealType: [MealItem]]] = [:]
                
                for item in mealItems {
                    let key = dateKey(for: item.date)
                    grouped[key, default: [:]][item.mealType, default: []]
                        .append(item)
                }
                
                self.mealItemsByDate = grouped
                recalculateNutrients(for: date)
            }
        } catch {
            Logger.main
                .error("loadMealItems failed: \(error.localizedDescription)")
        }
    }
    
    func resetMainState() {
        isEditingActive = false
        isActivatingEditMode = false
        selectedMealType = nil
        percentageMode = nil
        
        exitSelectionMode()
        expandAllSections()
        setDate(Date())
        goalsViewModel.clearGoalsView()
    }
    
    // MARK: - Add Meal Item
    func addMealItemMainView(
        _ item: MealItem,
        to mealType: MealType,
        for date: Date
    ) {
        let key = dateKey(for: date)
        mealItemsByDate[key, default: [:]][mealType, default: []].append(item)
        expandedSections[mealType] = true
        
        recalculateNutrients(for: date)
    }
    
    // MARK: - Update Meal Item
    func updateMealItemMainView(
        _ updatedItem: MealItem,
        from originalMealType: MealType,
        on originalDate: Date
    ) {
        let key = dateKey(for: originalDate)
        if key != dateKey(for: updatedItem.date) ||
            originalMealType != updatedItem.mealType {
            moveMealItemInDiary(
                updatedItem,
                from: originalMealType,
                on: originalDate
            )
            expandedSections[originalMealType] = true
        } else if let index = mealItemsByDate[key]?[originalMealType]?
            .firstIndex(where: { $0.id == updatedItem.id }) {
            mealItemsByDate[key]?[originalMealType]?[index] = updatedItem
        }
        
        recalculateNutrients(for: date)
    }
    
    // MARK: - Move Meal Item
    func moveMealItem(
        _ item: MealItem,
        to newMealType: MealType? = nil,
        date newDate: Date? = nil
    ) {
        let targetMealType = newMealType ?? item.mealType
        let targetDate = newDate ?? item.date
        
        guard targetMealType != item.mealType ||
                !calendar.isDate(targetDate, inSameDayAs: item.date) else {
            return
        }
        
        let updatedItem = MealItem(
            id: item.id,
            foodId: item.foodId,
            foodName: item.foodName,
            portionUnit: item.portionUnit,
            nutrients: item.nutrients,
            measurementDescription: item.measurementDescription,
            metricServingUnit: item.metricServingUnit,
            amount: item.amount,
            date: targetDate,
            mealType: targetMealType,
            createdAt: Date()
        )
        
        withAnimation {
            moveMealItemInDiary(updatedItem, from: item.mealType, on: item.date)
        }
        
        if calendar.isDate(targetDate, inSameDayAs: date) ||
            calendar.isDate(item.date, inSameDayAs: date) {
            recalculateNutrients(for: date)
        }
        
        Task {
            do {
                try await firestore.updateMealItemFirestore(updatedItem)
            } catch {
                Logger.main
                    .error("moveMealItem failed: \(error.localizedDescription)")
            }
        }
    }
    
    private func moveMealItemInDiary(
        _ updatedItem: MealItem,
        from originalMealType: MealType,
        on originalDate: Date
    ) {
        let oldKey = dateKey(for: originalDate)
        let newKey = dateKey(for: updatedItem.date)
        let newMealType = updatedItem.mealType
        mealItemsByDate[oldKey]?[originalMealType]?
            .removeAll { $0.id == updatedItem.id }
        mealItemsByDate[newKey, default: [:]][newMealType, default: []]
            .append(updatedItem)
        expandedSections[newMealType] = true
    }
    
    func prepareDateMove(for item: MealItem) {
        dateMoveTarget = .item(item)
        itemMoveDate = item.date
        showItemDatePicker = true
    }
    
    func prepareDateMoveForSelectedItems() {
        dateMoveTarget = .selectedItems(originalDate: date)
        itemMoveDate = date
        showItemDatePicker = true
    }
    
    func confirmDateMove(onExitEditMode: () -> Void) {
        guard let dateMoveTarget else { return }
        
        self.dateMoveTarget = nil
        let targetDate = itemMoveDate
        
        switch dateMoveTarget {
        case .item(let item):
            moveMealItem(item, date: targetDate)
        case .selectedItems(let originalDate):
            guard !calendar
                .isDate(targetDate, inSameDayAs: originalDate) else {
                return
            }
            
            let items = selectedMealItems
            exitSelectionMode()
            items.forEach { moveMealItem($0, date: targetDate) }
            onExitEditMode()
        }
    }
    
    func dismissDateMove() {
        dateMoveTarget = nil
    }
    
    func moveSelectedItems(to mealType: MealType) {
        let items = selectedMealItems
        exitSelectionMode()
        items.forEach { moveMealItem($0, to: mealType) }
    }
    
    // MARK: - Delete Meal Item
    func deleteMealItemMainView(
        with id: UUID,
        for mealType: MealType,
        on date: Date? = nil,
        animated: Bool = true
    ) {
        let targetDate = date ?? self.date
        let key = dateKey(for: targetDate)
        let itemToDelete = mealItemsByDate[key]?[mealType]?
            .first(where: { $0.id == id })
        
        let update = {
            self.mealItemsByDate[key]?[mealType]?.removeAll { $0.id == id }
            if self.calendar.isDate(targetDate, inSameDayAs: self.date) {
                self.recalculateNutrients(for: self.date)
            }
        }
        
        if animated {
            withAnimation {
                update()
            }
        } else {
            update()
        }
        
        Task {
            guard let itemToDelete else { return }
            
            do {
                try await firestore.deleteMealItemFirestore(itemToDelete)
            } catch {
                Logger.main
                    .error(
                        "deleteMealItemMainView failed: \(error.localizedDescription)"
                    )
            }
        }
    }
    
    func deleteSelectedItems() {
        let items = selectedMealItems
        exitSelectionMode()
        items.forEach {
            deleteMealItemMainView(
                with: $0.id,
                for: $0.mealType,
                on: $0.date
            )
        }
    }
    
    // MARK: - Clear Day
    func clearDay() {
        let dateToClear = date
        let key = dateKey(for: dateToClear)
        
        withAnimation {
            for mealType in MealType.allCases {
                mealItemsByDate[key]?[mealType] = []
            }
            recalculateNutrients(for: dateToClear)
        }
        
        Task {
            do {
                try await firestore.deleteMealItemsFirestore(on: dateToClear)
            } catch {
                Logger.main
                    .error("clearDay failed: \(error.localizedDescription)")
            }
        }
    }
    
    // MARK: - Clear Meal Type
    func clearMealType(_ mealType: MealType) {
        let dateToClear = date
        let key = dateKey(for: dateToClear)
        
        let itemsToDelete = filteredMealItems(for: mealType, on: dateToClear)
        
        withAnimation {
            mealItemsByDate[key]?[mealType] = []
            recalculateNutrients(for: date)
        }
        
        Task {
            do {
                for item in itemsToDelete {
                    try await firestore.deleteMealItemFirestore(item)
                }
            } catch {
                Logger.main
                    .error("clearDay failed: \(error.localizedDescription)")
            }
        }
    }
    
    // MARK: - Load Goals Disabled
    private func loadDisplayGoalsMainView() async {
        do {
            let display = try await firestore.loadDisplayGoalsFirestore()
            await MainActor.run {
                displayGoals = display
            }
        } catch {
            Logger.main
                .error(
                    "loadDisplayGoalsMainView failed: \(error.localizedDescription)"
                )
        }
    }
    
    // MARK: - Set Goals Disabled
    func setDisplayGoals(_ display: Bool) async {
        await MainActor.run {
            displayGoals = display
        }
        
        do {
            try await firestore.saveDisplayGoalsFirestore(display)
        } catch {
            Logger.main
                .error("setDisplayGoals failed: \(error.localizedDescription)")
        }
    }
    
    // MARK: - Load Energy Unit
    private func loadEnergyUnitMainView() async {
        do {
            let unit = try await firestore.loadEnergyUnitFirestore()
            await MainActor.run {
                energyUnit = EnergyUnit(rawValue: unit) ?? .kcal
            }
        } catch {
            Logger.main
                .error(
                    "loadEnergyUnitMainView failed: \(error.localizedDescription)"
                )
        }
    }
    
    // MARK: - Set Energy Unit
    func setEnergyUnit(_ unit: EnergyUnit) async {
        await MainActor.run {
            energyUnit = unit
            goalsViewModel.energyUnitChanged(to: unit)
        }
        
        do {
            try await firestore.saveEnergyUnitFirestore(unit.rawValue)
        } catch {
            Logger.main
                .error("setEnergyUnit failed: \(error.localizedDescription)")
        }
    }
    
    // MARK: - Percentage Mode
    private func loadPercentageMode() async {
        let shouldLoad = await MainActor.run {
            percentageMode == nil
        }
        guard shouldLoad else { return }
        
        do {
            let mode = try await firestore.loadPercentageModeFirestore()
            
            await MainActor.run {
                guard percentageMode == nil else { return }
                percentageMode = mode
            }
        } catch {
            Logger.main
                .error(
                    "loadPercentageMode failed: \(error.localizedDescription)"
                )
        }
    }
    
    private func setPercentageMode(_ mode: PercentageMode) {
        guard (percentageMode ?? .dailyValue) != mode else { return }
        
        percentageMode = mode
        
        firestore.savePercentageModeFirestore(mode) { error in
            guard let error else { return }
            Logger.main.error(
                "setPercentageMode failed: \(error.localizedDescription)"
            )
        }
    }
    
    // MARK: - Load Intake
    private func loadIntakeMainView() async {
        do {
            let current = try await firestore.loadCurrentIntakeFirestore()
            
            await MainActor.run {
                self.intakeSource = current.source
            }
        } catch {
            Logger.main
                .error(
                    "loadIntakeMainView failed: \(error.localizedDescription)"
                )
        }
    }
    
    // MARK: - Save Goals
    func saveGoalsMainView(
        source: String,
        personal: PersonalIntakeData?,
        macros: MacrosIntake?,
        custom: CustomIntake?
    ) {
        intakeSource = source
        nutrientTargets = computeNutrientTargets(for: source)
        
        Task {
            do {
                try await firestore.saveGoalsFirestore(
                    current: CurrentIntake(source: source),
                    personal: personal,
                    macros: macros,
                    custom: custom
                )
            } catch {
                Logger.main.error(
                    "saveGoalsMainView failed: \(error.localizedDescription)"
                )
            }
        }
    }
    
    // MARK: - Current Intake
    private func computeNutrientTargets(
        for source: String
    ) -> NutrientTargets {
        goalsViewModel.nutrientTargets(for: source)
    }
    
    // MARK: - Calculation
    func calorieProgress() -> Double? {
        guard nutrientTargets.calories > 0 else { return nil }
        let calories = totalCalories()
        return calories / nutrientTargets.calories
    }
    
    func macroProgress(for type: NutrientType) -> Double? {
        let current = totalNutrients()
        
        switch type {
        case .fat:
            guard nutrientTargets.fat > 0 else { return nil }
            return current.fat / nutrientTargets.fat
        case .carbohydrate:
            guard nutrientTargets.carbs > 0 else { return nil }
            return current.carbs / nutrientTargets.carbs
        case .protein:
            guard nutrientTargets.protein > 0 else { return nil }
            return current.protein / nutrientTargets.protein
        default:
            return nil
        }
    }
    
    func totalCalories(for mealType: MealType? = nil) -> Double {
        let types: [MealType] = mealType.map { [$0] } ?? MealType.allCases
        
        return types.reduce(0) { sum, type in
            let items = filteredMealItems(for: type, on: date)
            let typeTotal = items.reduce(0) {
                $0 + Int($1.nutrients[.calories] ?? 0)
            }
            return sum + Double(typeTotal)
        }
    }
    
    func totalNutrients(for mealType: MealType? = nil) -> (
        fat: Double,
        carbs: Double,
        protein: Double
    ) {
        let types: [MealType] = mealType.map { [$0] } ?? MealType.allCases
        
        return types.reduce((0, 0, 0)) { result, type in
            let items = filteredMealItems(for: type, on: date)
            let typeTotal = items.reduce((0, 0, 0)) { partialResult, item in
                (
                    partialResult.0 + (item.nutrients[.fat] ?? 0),
                    partialResult.1 + (item.nutrients[.carbohydrate] ?? 0),
                    partialResult.2 + (item.nutrients[.protein] ?? 0)
                )
            }
            return (
                result.0 + typeTotal.0,
                result.1 + typeTotal.1,
                result.2 + typeTotal.2
            )
        }
    }
    
    // MARK: - Calculation (Nutrients)
    private func recalculateNutrients(for date: Date) {
        let key = dateKey(for: date)
        let dayItems = mealItemsByDate[key] ?? [:]
        
        nutrientSummaries = dayItems.values.reduce(
            into: [NutrientType: Double]()
        ) { result, mealList in
            mealList.forEach { item in
                item.nutrients.forEach { nutrient, value in
                    result[nutrient, default: 0.0] += value
                }
            }
        }
    }
    
    func macroDistribution(
        from summary: [NutrientType: Double]
    ) -> [NutrientType: Int] {
        let values: [(NutrientType, Double)] = [
            (.fat, summary[.fat] ?? 0),
            (.carbohydrate, summary[.carbohydrate] ?? 0),
            (.protein, summary[.protein] ?? 0)
        ]
        let total = values.reduce(0) { $0 + $1.1 }
        
        guard total > 0 else { return [:] }
        
        let sorted = values.sorted { $0.1 > $1.1 }
        let first = sorted[0]
        let second = sorted[1]
        let third = sorted[2]
        let firstPercent = Int(round((first.1 / total) * 100))
        let secondPercent = Int(round((second.1 / total) * 100))
        let thirdPercent = max(0, 100 - firstPercent - secondPercent)
        let result: [NutrientType: Int] = [
            first.0: firstPercent,
            second.0: secondPercent,
            third.0: thirdPercent
        ]
        
        return result
    }
    
    // MARK: - Filter Meal Items
    func filteredMealItems(
        for mealType: MealType,
        on date: Date
    ) -> [MealItem] {
        let key = dateKey(for: date)
        return mealItemsByDate[key]?[mealType] ?? []
    }
    
    var hasMealItems: Bool {
        let key = dateKey(for: date)
        return !(mealItemsByDate[key]?.values.allSatisfy(\.isEmpty) ?? true)
    }
    
    func hasMealItemsForMealType(
        for mealType: MealType,
        on date: Date
    ) -> Bool {
        !filteredMealItems(for: mealType, on: date).isEmpty
    }
    
    // MARK: - Filtered Nutrients
    var macroGoals: [NutrientType: Double] {
        [
            .fat: nutrientTargets.fat,
            .carbohydrate: nutrientTargets.carbs,
            .protein: nutrientTargets.protein
        ]
    }
    
    var filteredNutrientValues: [NutrientValue] {
        NutrientValueProvider().fromSummary(
            nutrientSummaries,
            energyUnit: energyUnit
        )
    }
    
    func formattedMealText(for mealItem: MealItem) -> String {
        let formattedAmount = mealItem.amount.asDecimal()
        let measurement = mealItem.measurementDescription
        let servingSize = mealItem.nutrients[.servingSize] ?? 0
        let amountValue = mealItem.amount
        
        if formattedAmount.isEmpty || amountValue == 0 {
            if measurement == "g" {
                return CountedNoun.gram.forms.plural
            }
            return measurement
        }
        
        let displayMeasurement: String
        if measurement == "g" {
            displayMeasurement = "g"
        } else if measurement == "ml" {
            displayMeasurement = "ml"
        } else if measurement.starts(with: "serving") {
            displayMeasurement = CountedNoun.serving.form(for: amountValue)
        } else {
            displayMeasurement = measurement.pluralized(for: amountValue)
        }
        
        let unit = mealItem.metricServingUnit.isEmpty
        ? mealItem.portionUnit
        : mealItem.metricServingUnit
        
        if servingSize == 0 {
            return "\(formattedAmount) \(displayMeasurement)"
        }
        
        if measurement == "g" || measurement == "ml" {
            return "\(formattedAmount) \(measurement)"
        }
        
        if measurement == unit {
            return "\(formattedAmount) \(displayMeasurement)"
        }
        
        let totalSize = servingSize * amountValue
        return "\(formattedAmount) \(displayMeasurement) (\(totalSize.asDecimal()) \(unit))"
    }
    
    // MARK: - Date
    private func dateKey(for date: Date) -> String {
        date.formatted(.iso8601.year().month().day())
    }
    
    private func handleDateChange(from oldDate: Date, to newDate: Date) {
        guard !calendar.isDate(oldDate, inSameDayAs: newDate) else { return }
        
        selectedItems.removeAll()
        recalculateNutrients(for: newDate)
        expandAllSections()
        isExpanded = false
    }
    
    func setDate(_ newDate: Date) {
        guard !calendar.isDate(date, inSameDayAs: newDate) else { return }
        
        withAnimation {
            date = newDate
        }
        
        refreshDay()
    }
    
    func refreshDay() {
        isTodaySelected = calendar.isDateInToday(date)
    }
    
    // MARK: - Expand and Close sections
    func expandAllSections() {
        expandedSections.keys.forEach { key in
            expandedSections[key] = true
        }
    }
    
    // MARK: - Edit Mode
    var selectButtonTitle: String {
        "Select"
    }
    
    func editModeBinding(
        for editModeState: Binding<EditMode>
    ) -> Binding<EditMode> {
        Binding(
            get: { editModeState.wrappedValue },
            set: { newValue in
                if newValue.isEditing &&
                    !editModeState.wrappedValue.isEditing {
                    self.requestEditMode()
                } else {
                    self.isActivatingEditMode = false
                    editModeState.wrappedValue = newValue
                    if !newValue.isEditing {
                        self.exitSelectionMode()
                    }
                }
            }
        )
    }
    
    func requestEditMode(for mealType: MealType? = nil) {
        guard !isActivatingEditMode else { return }
        
        selectionMealType = mealType
        selectedItems.formIntersection(selectableItemIDs)
        isActivatingEditMode = true
    }
    
    @MainActor
    func activateEditMode(using editModeState: Binding<EditMode>) async {
        guard isActivatingEditMode else { return }
        
        await Task.yield()
        guard !Task.isCancelled, isActivatingEditMode else { return }
        
        withAnimation {
            editModeState.wrappedValue = .active
        }
        
        if let selectionMealType {
            setSectionExpanded(for: selectionMealType, to: true)
        } else {
            expandAllSections()
        }
        isActivatingEditMode = false
    }
    
    func mealTypeSelectionBinding(
        onExitEditMode: @escaping () -> Void
    ) -> Binding<MealType?> {
        Binding(
            get: {
                let selectedMealTypes = Set(
                    self.selectedMealItems.map(\.mealType)
                )
                guard selectedMealTypes.count == 1 else { return nil }
                return selectedMealTypes.first
            },
            set: { newMealType in
                guard let newMealType else { return }
                self.moveSelectedItems(to: newMealType)
                onExitEditMode()
            }
        )
    }
    
    var selectedItemsBinding: Binding<Set<MealItem.ID>> {
        Binding(
            get: { self.selectedItems },
            set: { newValue in
                withAnimation {
                    self.selectedItems = newValue.intersection(
                        self.selectableItemIDs
                    )
                }
            }
        )
    }
    
    var navigationTitle: String {
        guard isEditingActive else { return "Diary" }
        
        let count = selectedItems.count
        guard count > 0 else { return "Select" }
        return "\(count) \(CountedNoun.entry.form(for: count))"
    }
    
    var selectedItemsDeleteTitle: String {
        let count = selectedItems.count
        return "Delete \(count) \(CountedNoun.entry.form(for: count))"
    }
    
    var selectedItemsDeleteMessage: String {
        let noun = CountedNoun.entry.form(for: selectedItems.count)
        return "The selected food \(noun) will be deleted"
    }
    
    func visibleMealTypes(isEditing: Bool) -> [MealType] {
        isEditing ? selectionMealTypes : MealType.allCases
    }
    
    private var selectionMealTypes: [MealType] {
        if let selectionMealType {
            return [selectionMealType]
        }
        return MealType.allCases
    }
    
    private var selectableMealItems: [MealItem] {
        selectionMealTypes.flatMap { filteredItems(for: $0) }
    }
    
    private var selectableItemIDs: Set<MealItem.ID> {
        Set(selectableMealItems.map(\.id))
    }
    
    var isAllSelected: Bool {
        hasSelectedItems && selectedItems == selectableItemIDs
    }
    
    var hasSelectedItems: Bool {
        !selectedItems.isEmpty
    }
    
    func selectAllItems() {
        withAnimation {
            selectedItems.formUnion(selectableItemIDs)
        }
    }
    
    func deselectAllItems() {
        withAnimation {
            selectedItems.subtract(selectableItemIDs)
        }
    }
    
    var selectedMealItems: [MealItem] {
        selectableMealItems.filter { selectedItems.contains($0.id) }
    }
    
    private func exitSelectionMode() {
        selectionMealType = nil
        selectedItems.removeAll()
        showDeleteDialog = false
    }
    
    // MARK: - Alert
    var clearDayAlertTitle: String {
        "Clear Day"
    }
    
    var clearDayAlertMessage: String {
        "Delete all food logs for \(formattedDateForAlert())?"
    }
    
    var deleteAllAlertTitle: String {
        "Delete All"
    }
    
    func formattedDateForAlert() -> String {
        switch date.relativeDay {
        case .none:
            date.formatted(date: .long, time: .omitted)
        default:
            date.relativeDay.rawValue
        }
    }
    
    var clearMealTypeAlertTitle: String {
        "Clear Meal Type"
    }
    
    var clearMealTypeAlertMessage: String {
        guard let mealTypeToClear else { return "" }
        return "Delete all entries in \(mealTypeToClear.rawValue)"
    }
    
    // MARK: - UI Helper
    var percentageModeBinding: Binding<PercentageMode> {
        Binding(
            get: { self.percentageMode ?? .dailyValue },
            set: { self.setPercentageMode($0) }
        )
    }
    
    var navigationSubtitle: String {
        date.formattedWeekdayDate()
    }
    
    func foodEditingValues(
        for item: MealItem
    ) -> (food: Food, amount: String) {
        let food = Food(
            searchFoodId: item.foodId,
            searchFoodName: item.foodName,
            searchFoodDescription: ""
        )
        return (food, item.amount.asDecimal(grouping: false))
    }
    
    func navigateToSearch(for mealType: MealType) {
        searchViewModel.resetSearchView()
        selectedMealType = mealType
        searchViewModel.displaySearchViewData(for: mealType, animated: false)
    }
    
    func filteredItems(for mealType: MealType) -> [MealItem] {
        filteredMealItems(for: mealType, on: date)
    }
    
    func hasItems(for mealType: MealType) -> Bool {
        !filteredItems(for: mealType).isEmpty
    }
    
    func isExpanded(for mealType: MealType) -> Bool {
        expandedSections[mealType] == true
    }
    
    func entryCountText(for mealType: MealType) -> String {
        let count = filteredItems(for: mealType).count
        return "\(count) \(CountedNoun.entry.form(for: count))"
    }
    
    private enum DateMoveTarget {
        case item(MealItem)
        case selectedItems(originalDate: Date)
    }
}

extension MainViewModel: MainViewModelProtocol {
    func setSectionExpanded(for mealType: MealType, to isExpanded: Bool) {
        expandedSections[mealType] = isExpanded
    }
}

#Preview {
    PreviewContentView.contentView
}
