//
//  DatePickerView.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 21/05/2026.
//

import SwiftUI

struct DatePickerView: View {
    @Binding var selectedDate: Date
    let onDateChange: (Date) -> Void
    
    var body: some View {
        DatePicker(
            "Select Date",
            selection: $selectedDate,
            displayedComponents: .date
        )
        .datePickerStyle(.graphical)
        .frame(width: 340)
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .presentationCompactAdaptation(.popover)
        .onChange(of: selectedDate) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                onDateChange(selectedDate)
            }
        }
    }
}

#Preview {
    PreviewContentView.contentView
}
