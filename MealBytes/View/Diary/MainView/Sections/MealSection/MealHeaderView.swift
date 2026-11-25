//
//  MealHeaderView.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 16/03/2025.
//

import SwiftUI

struct MealHeaderView: View {
    @Bindable var mainViewModel: MainViewModel

    let mealType: MealType
    let title: String
    let calories: Double
    let fat: Double
    let protein: Double
    let carbohydrate: Double

    private let formatter = FoodListFormatter()

    private var formattedFoodList: String {
        let items = mainViewModel.filteredItems(for: mealType)
        let uniqueFoodNames = items.map { $0.foodName }.uniqueOrdered()

        return formatter.format(foodNames: uniqueFoodNames)
    }

    var body: some View {
        Section {
            if !mainViewModel.isEditingActive {
                addFood
            }
            foodItemsList
        } header: {
            headerContent
        }
        .transaction { $0.animation = nil }
        .headerProminence(.increased)
        .alert(
            mainViewModel.clearMealTypeAlertTitle,
            isPresented: $mainViewModel.showClearMealTypeAlert
        ) {
            Button("Delete All", role: .destructive) {
                if let mealType = mainViewModel.mealTypeToClear {
                    mainViewModel.clearMealType(mealType)
                    mainViewModel.mealTypeToClear = nil
                }
            }
        } message: {
            Text(mainViewModel.clearMealTypeAlertMessage)
        }
    }

    // MARK: - Add Food
    @ViewBuilder
    private var addFood: some View {
        let isExpanded = mainViewModel.isExpanded(for: mealType)
        let hasItems = mainViewModel.hasItems(for: mealType)

        Button {
            if isExpanded {
                mainViewModel.navigateToSearch(for: mealType)
            } else {
                withAnimation {
                    mainViewModel.expandedSections[mealType]?.toggle()
                }
            }
        } label: {
            if isExpanded || !hasItems {
                addText
            } else {
                collapsedContent
            }
        }
        .listRowInsets(.trailing, 0)
    }

    private var addText: some View {
        Text("Add Food")
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .trailing) {
                if mainViewModel.hasItems(for: mealType) {
                    Menu {
                        Button(
                            mainViewModel.selectButtonTitle,
                            systemImage: "checkmark.circle"
                        ) {
                            mainViewModel.requestEditMode(for: mealType)
                        }
                        
                        Divider()
                        
                        Button(
                            mainViewModel.clearMealTypeAlertTitle,
                            systemImage: "trash",
                            role: .destructive
                        ) {
                            mainViewModel.mealTypeToClear = mealType
                            mainViewModel.showClearMealTypeAlert = true
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.headline)
                            .foregroundStyle(Color.secondary)
                            .padding()
                            .padding(.trailing, 2)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
    }

    private var collapsedContent: some View {
        VStack(alignment: .leading) {
            Text(mainViewModel.entryCountText(for: mealType))
                .fontWeight(.semibold)
                .foregroundStyle(Color.primary)

            Text(formattedFoodList)
                .foregroundStyle(Color.secondary)
        }
        .font(.subheadline)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.trailing)
    }

    // MARK: - Food Items
    @ViewBuilder
    private var foodItemsList: some View {
        if mainViewModel.isExpanded(for: mealType) {
            let items = mainViewModel.filteredItems(for: mealType)

            ForEach(items, id: \.id) { item in
                foodRow(for: item)
            }
        }
    }

    @ViewBuilder
    private func foodRow(for item: MealItem) -> some View {
        FoodItemRow(
            mealItem: item,
            mealType: mealType,
            isEditingActive: mainViewModel.isEditingActive,
            energyUnit: mainViewModel.energyUnit,
            formattedText: mainViewModel.formattedMealText(for: item),
            onSelect: { mainViewModel.selectedFoodItem = item },
            onDate: { mainViewModel.prepareDateMove(for: item) },
            onMove: { mainViewModel.moveMealItem(item, to: $0) },
            onDelete: {
                mainViewModel.deleteMealItemMainView(
                    with: item.id,
                    for: mealType,
                    on: nil
                )
            }
        )
        .swipeActions {
            FoodItemActions(
                mealItem: item,
                onDate: { mainViewModel.prepareDateMove(for: item) },
                onMove: { mainViewModel.moveMealItem(item, to: $0) },
                onDelete: {
                    mainViewModel.deleteMealItemMainView(
                        with: item.id,
                        for: mealType,
                        on: nil
                    )
                }
            )
        }
    }

    // MARK: - Header
    @ViewBuilder
    private var headerContent: some View {
        let hasItems = mainViewModel.hasItems(for: mealType)

        if !mainViewModel.isEditingActive || hasItems {
            HeaderButtonView(
                title: title,
                calories: calories,
                fat: fat,
                carbs: carbohydrate,
                protein: protein,
                hasItems: hasItems && !mainViewModel.isEditingActive,
                isExpanded: mainViewModel.isExpanded(for: mealType),
                showNutrients: true
            ) {
                mainViewModel.expandedSections[mealType]?.toggle()
            }
        }
    }
}

#Preview {
    PreviewContentView.contentView
}
