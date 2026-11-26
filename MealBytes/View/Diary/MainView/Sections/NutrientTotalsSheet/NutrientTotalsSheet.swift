//
//  NutrientTotalsSheet.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 24.07.2026.
//

import SwiftUI

struct NutrientTotalsSheet: View {
    @Environment(\.dismiss) private var dismiss
    let nutrients: [NutrientValue]
    let macroGoals: [NutrientType: Double]
    let hasMealItems: Bool
    @Binding var percentageMode: PercentageMode
    
    var body: some View {
        NavigationStack {
            if hasMealItems {
                Form {
                    NutrientValueSection(
                        nutrients: nutrients,
                        macroGoals: macroGoals,
                        percentageMode: $percentageMode
                    )
                }
                .environment(\.defaultMinListRowHeight, 42)
                .navigationTitle("Nutrient Totals")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        closeButton
                    }
                }
            } else {
                ContentUnavailableView {
                    Label(
                        "Nothing logged yet",
                        systemImage: "text.rectangle.page"
                    )
                } description: {
                    Text("Add some food to view nutrient totals.")
                }
                .navigationTitle("Nutrient Totals")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        closeButton
                    }
                }
            }
        }
    }
    
    private var closeButton: some View {
        Button(role: .close) {
            dismiss()
        } label: {
            Text("Close")
                .fontWeight(.medium)
        }
    }
}

#Preview {
    PreviewContentView.contentView
}
