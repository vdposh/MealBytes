//
//  FoodItemRow.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 14/03/2025.
//

import SwiftUI

struct FoodItemRow: View {
    let mealItem: MealItem
    let mealType: MealType
    let isEditingActive: Bool
    let energyUnit: EnergyUnit
    let formattedText: String
    let onSelect: () -> Void
    let onDate: () -> Void
    let onMove: (MealType) -> Void
    let onDelete: () -> Void
    
    var body: some View {
        Button {
            if !isEditingActive {
                onSelect()
            }
        } label: {
            FoodItemView(
                foodName: mealItem.foodName,
                formattedText: formattedText,
                calories: energyUnit.fromKcal(kcal: mealItem.caloriesValue),
                fat: mealItem.fatValue,
                carbs: mealItem.carbsValue,
                protein: mealItem.proteinValue
            )
        }
        .contextMenu {
            if !isEditingActive {
                FoodItemActions(
                    mealItem: mealItem,
                    onDate: onDate,
                    onMove: onMove,
                    onDelete: onDelete,
                    isContextMenu: true
                )
            }
        }
        .tag(mealItem.id)
    }
}

#Preview {
    PreviewContentView.contentView
}
