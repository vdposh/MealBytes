//
//  MainView.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 14/03/2025.
//

import SwiftUI

struct MainView: View {
    @State private var editModeState: EditMode = .inactive
    @Bindable var mainViewModel: MainViewModel

    var body: some View {
        mainViewContentBody
            .navigationTitle(mainViewModel.navigationTitle)
            .navigationSubtitle(mainViewModel.date.formattedWeekdayDate())
            .environment(\.editMode, editModeBinding)
            .toolbarTitleDisplayMode(
                editModeState.isEditing ? .inline : .inlineLarge
            )
            .toolbar {
                mainViewToolbar
            }
            .toolbarRole(editModeState.isEditing ? .automatic : .browser)
            .safeAreaPadding(.top)
            .toolbar(
                editModeState.isEditing ? .hidden : .visible,
                for: .tabBar
            )
            .alert(
                mainViewModel.clearDayAlertTitle,
                isPresented: $mainViewModel.showClearDayAlert
            ) {
                Button("Delete All", role: .destructive) {
                    mainViewModel.clearDay()
                }
            } message: {
                Text(mainViewModel.clearDayAlertMessage)
            }
            .onChange(of: mainViewModel.date) {
                mainViewModel.scrollToTop()
            }
            .onChange(of: mainViewModel.selectedItems) {
                withAnimation {
                    mainViewModel.refreshSelectAllState()
                }
            }
            .onChange(of: editModeState) {
                withAnimation {
                    mainViewModel.isEditingActive = editModeState.isEditing
                }
            }
            .task {
                await mainViewModel.loadMainData()
            }
            .task(id: mainViewModel.isActivatingEditMode) {
                await mainViewModel.activateEditMode(using: $editModeState)
            }
    }

    private var mainViewContentBody: some View {
        List(selection: mainViewModel.selectedItemsBinding) {
            goalsSection
            mealSection
            nutrientTotalsButtonView
        }
        .disabled(mainViewModel.showDeleteDialog)
        .sheet(isPresented: $mainViewModel.showGoals, onDismiss: {
            mainViewModel.goalsViewModel.discardUnsavedChanges()
        }) {
            NavigationStack {
                GoalsView(goalsViewModel: mainViewModel.goalsViewModel)
            }
        }
        .sheet(item: $mainViewModel.selectedMealType, onDismiss: {
            mainViewModel.searchViewModel.cancelAddMealItems()
        }) { _ in
            if let searchViewModel = mainViewModel
                .searchViewModel as? SearchViewModel {
                NavigationStack {
                    SearchView(searchViewModel: searchViewModel)
                }
                .interactiveDismissDisabled(searchViewModel.isSearchActive)
            }
        }
        .sheet(item: $mainViewModel.selectedFoodItem) { mealItem in
            NavigationStack {
                FoodView(
                    mealType: mealItem.mealType,
                    food: Food(
                        searchFoodId: mealItem.foodId,
                        searchFoodName: mealItem.foodName,
                        searchFoodDescription: ""
                    ),
                    searchViewModel: mainViewModel.searchViewModel,
                    mainViewModel: mainViewModel,
                    amount: mealItem.amount.asDecimal(grouping: false),
                    measurementDescription: mealItem.measurementDescription,
                    isEditingMealItem: true,
                    originalCreatedAt: mealItem.createdAt,
                    originalMealItemId: mealItem.id,
                    originalDate: mealItem.date
                )
            }
        }
        .sheet(
            isPresented: $mainViewModel.showItemDatePicker,
            onDismiss: {
                mainViewModel.isMovingSelectedItemsByDate = false
            }
        ) {
            DatePickerSheet(
                selectedDate: $mainViewModel.itemMoveDate,
                isPresented: $mainViewModel.showItemDatePicker,
                onConfirm: {
                    if mainViewModel.isMovingSelectedItemsByDate {
                        mainViewModel.moveSelectedItemsToDate(
                            to: mainViewModel.itemMoveDate
                        )
                        withAnimation {
                            editModeBinding.wrappedValue = .inactive
                        }
                    } else if let item = mainViewModel.itemToMove {
                        mainViewModel
                            .moveMealItem(
                                item,
                                date: mainViewModel.itemMoveDate
                            )
                    }
                }
            )
        }
        .sheet(isPresented: $mainViewModel.showNutrientTotals) {
            NutrientTotalsSheet(
                nutrients: mainViewModel.filteredNutrientValues,
                hasMealItems: mainViewModel.hasMealItems
            )
        }
    }

    @ViewBuilder
    private var goalsSection: some View {
        if mainViewModel.displayGoals && !editModeState.isEditing {
            GoalsSection(mainViewModel: mainViewModel)
        }
    }

    private var mealSection: some View {
        ForEach(MealType.allCases, id: \.self) { mealType in
            MealSectionView(
                mainViewModel: mainViewModel,
                mealType: mealType
            )
        }
    }

    @ViewBuilder
    private var nutrientTotalsButtonView: some View {
        if !editModeState.isEditing {
            Section {
                Button {
                    mainViewModel.showNutrientTotals = true
                } label: {
                    Text("Nutrient Totals")
                        .font(.headline)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .overlay(alignment: .leading) {
                            Image(systemName: "text.rectangle.page")
                                .imageScale(.large)
                                .fontWeight(.semibold)
                        }
                }
                .padding(.vertical)
                .padding(.horizontal, UIScreen.horizontalPadding(focused: true))
                .glassEffect(.regular.interactive())
            }
            .listRowInsets(.vertical, 0)
            .listSectionMargins(.horizontal, 0)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
    }

    // MARK: - Toolbar
    @ToolbarContentBuilder
    private var mainViewToolbar: some ToolbarContent {
        if editModeState.isEditing {
            cancelEditButton
            editOverflowMenu
            selectAllButton
            deleteItemsButton
        } else {
            todayButton
            calendarButton
            viewingOverflowMenu
        }
    }

    // MARK: - Viewing Buttons
    @ToolbarContentBuilder
    private var todayButton: some ToolbarContent {
        if !mainViewModel.isTodaySelected {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Today") {
                    mainViewModel.setDate(Date())
                }
                .fontWeight(.medium)
            }
        }
    }

    @ToolbarContentBuilder
    private var calendarButton: some ToolbarContent {
        ToolbarSpacer(.fixed, placement: .topBarTrailing)

        ToolbarItem(placement: .topBarTrailing) {
            Button {
                mainViewModel.showDatePicker.toggle()
            } label: {
                Image(systemName: "calendar")
            }
            .popover(isPresented: $mainViewModel.showDatePicker) {
                DatePickerView(mainViewModel: mainViewModel)
            }
        }
    }

    @ToolbarContentBuilder
    private var viewingOverflowMenu: some ToolbarContent {
        if mainViewModel.hasMealItems {
            ToolbarOverflowMenu {
                Button("Select", systemImage: "checklist") {
                    editModeBinding.wrappedValue = .active
                }

                Divider()

                Button(
                    "Clear Day",
                    systemImage: "trash",
                    role: .destructive
                ) {
                    mainViewModel.showClearDayAlert = true
                }
            }
        }
    }

    // MARK: - Editing Buttons
    @ToolbarContentBuilder
    private var cancelEditButton: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button("Cancel") {
                withAnimation {
                    editModeBinding.wrappedValue = .inactive
                }

                mainViewModel.exitSelectionMode()
            }
        }
    }

    @ToolbarContentBuilder
    private var editOverflowMenu: some ToolbarContent {
        if !mainViewModel.selectedItems.isEmpty {
            ToolbarOverflowMenu {
                Button("Date", systemImage: "calendar") {
                    mainViewModel.prepareDateMoveForSelectedItems()
                }

                Menu {
                    Picker(
                        "Move to...",
                        selection: mainViewModel.mealTypeSelectionBinding {
                            withAnimation {
                                editModeBinding.wrappedValue = .inactive
                            }
                        }
                    ) {
                        ForEach(MealType.allCases, id: \.self) { meal in
                            Text(meal.rawValue).tag(meal as MealType?)
                        }
                    }
                } label: {
                    Label("Meal Type", systemImage: "fork.knife")
                }
            }
        }
    }

    @ToolbarContentBuilder
    private var selectAllButton: some ToolbarContent {
        if mainViewModel.isAllSelected {
            ToolbarItem(placement: .bottomBar) {
                Button("Deselect All") {
                    mainViewModel.selectedItems.subtract(
                        mainViewModel.currentDayItemIDs
                    )
                }
                .fontWeight(.medium)
            }
        } else {
            ToolbarItem(placement: .bottomBar) {
                Button("Select All") {
                    mainViewModel.selectedItems.formUnion(
                        mainViewModel.currentDayItemIDs
                    )
                }
                .fontWeight(.medium)
            }
        }

        ToolbarSpacer(.flexible, placement: .bottomBar)
    }

    @ToolbarContentBuilder
    private var deleteItemsButton: some ToolbarContent {
        ToolbarItem(placement: .bottomBar) {
            Button {
                mainViewModel.showDeleteDialog = true
            } label: {
                Image(systemName: "trash")
            }
            .transaction { $0.animation = nil }
            .disabled(mainViewModel.selectedItems.isEmpty)
            .confirmationDialog(
                "",
                isPresented: $mainViewModel.showDeleteDialog
            ) {
                Button(
                    mainViewModel.selectedItemsDeleteTitle,
                    role: .destructive
                ) {
                    mainViewModel.deleteSelectedItems()

                    withAnimation {
                        editModeBinding.wrappedValue = .inactive
                    }
                }
            } message: {
                Text(mainViewModel.selectedItemsDeleteMessage)
            }
        }
    }
    
    // MARK: - UI Helper
    private var editModeBinding: Binding<EditMode> {
        mainViewModel.editModeBinding(for: $editModeState)
    }
}

#Preview {
    PreviewContentView.contentView
}
