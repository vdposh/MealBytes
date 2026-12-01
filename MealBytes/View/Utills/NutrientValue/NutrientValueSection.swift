//
//  NutrientValueSection.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 24/09/2025.
//

import SwiftUI

struct NutrientValueSection: View {
    let nutrients: [NutrientValue]
    var macroGoals: [NutrientType: Double] = [:]
    var percentageMode: Binding<PercentageMode> = .constant(.dailyValue)
    var isFoodView: Bool = false
    
    var body: some View {
        let showsDailyValueNote = !isFoodView &&
        percentageMode.wrappedValue == .dailyValue
        
        ForEach(
            Array(nutrients.enumerated()),
            id: \.element.id
        ) {
            index,
            nutrient in
            let isNutrientTotals = (
                nutrient.type == .calories || nutrient.type == .protein
            ) && !isFoodView
            let isNutrientTotalsCalories = nutrient.type == .calories &&
            !isFoodView
            let hideLastSeparator = index == nutrients.count - 1 &&
            !showsDailyValueNote
            
            VStack(spacing: 0) {
                nutrientRow(for: nutrient)
                    .padding(.vertical, 10)
                    .padding(.top, isNutrientTotalsCalories ? 6 : 0)
                
                if isNutrientTotals {
                    Rectangle()
                        .frame(height: 4)
                        .foregroundStyle(Color(.separator))
                }
            }
            .listRowSeparator(
                isNutrientTotals || hideLastSeparator ? .hidden : .visible,
                edges: .bottom
            )
            
            if isNutrientTotalsCalories {
                Picker("", selection: percentageMode) {
                    ForEach(
                        PercentageMode.allCases,
                        id: \.self
                    ) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .tint(.accent)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
            }
        }
        .transaction { $0.animation = nil }
        .listRowInsets(.vertical, 0)
        
        if showsDailyValueNote {
            LearnMoreTextView()
        }
    }
    
    @ViewBuilder
    private func nutrientRow(for nutrient: NutrientValue) -> some View {
        let isCalories = nutrient.type == .calories
        let isAddedSugars = nutrient.type == .addedSugars
        let isNutritionFacts = isFoodView || isCalories
        let isEmphasized = !isFoodView && !nutrient.isSubValue
        
        HStack {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                if isAddedSugars {
                    Text("Includes \(nutrient.formattedValue) Added Sugars")
                        .frame(
                            maxWidth: isNutritionFacts ? .infinity : nil,
                            alignment: .leading
                        )
                } else {
                    Text(nutrient.displayTitle)
                        .fontWeight(isEmphasized ? .bold : nil)
                        .frame(
                            maxWidth: isNutritionFacts ? .infinity : nil,
                            alignment: .leading
                        )
                    
                    Text(nutrient.formattedValue)
                        .layoutPriority(1)
                        .fontWeight(
                            isFoodView ? nil : (isCalories ? .bold : nil)
                        )
                }
            }
            .frame(
                maxWidth: !isNutritionFacts ? .infinity : nil,
                alignment: .leading
            )
            
            if !isNutritionFacts, let percentage = percentage(for: nutrient) {
                Text(percentage)
                    .fontWeight(isEmphasized ? .semibold : nil)
            }
        }
        .lineLimit(1)
        .font(isFoodView ? nil : (isCalories ? .title2 : nil))
        .padding(.leading, nutrient.type.leadingPadding)
        .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
    }
    
    private func percentage(for nutrient: NutrientValue) -> String? {
        let target = switch percentageMode.wrappedValue {
        case .dailyValue: nutrient.type.dailyValue
        case .myGoals: nutrient.type.macroGoalType.flatMap { macroGoals[$0] }
        }
        return nutrient.formattedPercentage(of: target)
    }
}

#Preview {
    PreviewContentView.contentView
}

#Preview {
    PreviewFoodView.foodView
}
