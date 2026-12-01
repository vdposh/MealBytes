//
//  CustomIntakeView.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 12.08.2026.
//

import SwiftUI

struct CustomIntakeView: View {
    @Bindable var customIntakeViewModel: CustomIntakeViewModel
    @FocusState.Binding var focus: CustomIntakeFocus?
    
    private let focusOrder: [CustomIntakeFocus] = [
        .calories,
        .fat,
        .carbohydrate,
        .protein
    ]
    
    var body: some View {
        customIntakeViewContentBody
            .onChange(of: focus) {
                handleFocusLoss(focus)
            }
    }
    
    private var customIntakeViewContentBody: some View {
        Section {
            GoalsNutrientFieldRow(
                type: .calories,
                text: $customIntakeViewModel.calories,
                focus: $focus,
                focusCase: .calories,
                maxIntegerDigits: 5,
                unit: customIntakeViewModel.energyUnit.unitNutrient
            )
            
            GoalsNutrientFieldRow(
                type: .fat,
                text: $customIntakeViewModel.fat,
                focus: $focus,
                focusCase: .fat
            )
            
            GoalsNutrientFieldRow(
                type: .carbohydrate,
                text: $customIntakeViewModel.carbohydrate,
                focus: $focus,
                focusCase: .carbohydrate
            )
            
            GoalsNutrientFieldRow(
                type: .protein,
                text: $customIntakeViewModel.protein,
                focus: $focus,
                focusCase: .protein
            )
        } footer: {
            Text("Enter values directly")
        }
    }
    
    private func handleFocusLoss(_ focus: CustomIntakeFocus?) {
        guard let focus else { return }
        
        customIntakeViewModel.handleFocusChange(
            focus: focus,
            didGainFocus: false
        )
    }
}

enum CustomIntakeFocus: Hashable {
    case calories
    case fat
    case carbohydrate
    case protein
}

#Preview {
    PreviewContentView.contentView
}
