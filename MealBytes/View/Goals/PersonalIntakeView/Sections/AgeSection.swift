//
//  AgeSection.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 24.03.2025.
//

import SwiftUI

struct AgeSection: View {
    @ObservedObject var personalIntakeViewModel: PersonalIntakeViewModel
    
    private var defaultDate: Date {
        Calendar.current.date(
            byAdding: .year,
            value: -20,
            to: Date()
        ) ?? Date()
    }
    
    private var dateRange: ClosedRange<Date> {
        let calendar = Calendar.current
        let minDate = calendar.date(
            byAdding: .year,
            value: -120,
            to: Date()
        ) ?? Date()
        let maxDate = Date()
        return minDate...maxDate
    }
    
    var body: some View {
        CollapsibleRow(
            title: "Birthdate",
            value: personalIntakeViewModel.formattedBirthDate,
            isExpanded: personalIntakeViewModel.isExpandedAge,
            onToggle: {
                personalIntakeViewModel.toggleSection(.age)
            }
        ) {
            DatePicker(
                "Birthdate",
                selection: Binding(
                    get: {
                        personalIntakeViewModel.birthDate ?? defaultDate
                    },
                    set: {
                        personalIntakeViewModel.birthDate = $0
                    }
                ),
                in: dateRange,
                displayedComponents: .date
            )
            .datePickerStyle(.wheel)
            .labelsHidden()
        }
    }
}

#Preview {
    PreviewContentView.contentView
}

#Preview {
    PreviewGoalsView.goalsView
}
