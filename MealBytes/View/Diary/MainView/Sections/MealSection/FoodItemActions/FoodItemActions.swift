//
//  FoodItemActions.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 03.11.2026.
//

import SwiftUI

struct FoodItemActions: View {
    let mealItem: MealItem
    let onDate: () -> Void
    let onMove: (MealType) -> Void
    let onDelete: () -> Void
    var isContextMenu: Bool = false
    
    var body: some View {
        if isContextMenu {
            dateButton
            moveButton
            Divider()
            deleteButton
        } else {
            deleteButton
            moveButton
            dateButton
        }
    }
    
    private var dateButton: some View {
        Button(action: onDate) {
            Label("Date", systemImage: "calendar")
        }
        .tint(isContextMenu ? nil : .indigo)
    }
    
    private var moveButton: some View {
        Menu {
            Picker(
                "Move to...",
                selection: Binding(
                    get: { mealItem.mealType },
                    set: { onMove($0) }
                )
            ) {
                ForEach(MealType.allCases, id: \.self) { meal in
                    Text(meal.rawValue).tag(meal)
                }
            }
            .labelsVisibility(isContextMenu ? .hidden : .visible)
        } label: {
            Label("Meal Type", systemImage: "fork.knife")
        }
        .tint(isContextMenu ? nil : .orange)
    }
    
    private var deleteButton: some View {
        Button(role: .destructive, action: onDelete)
            .labelStyle(.titleAndIcon)
    }
}
