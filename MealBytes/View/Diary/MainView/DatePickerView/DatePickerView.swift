//
//  DatePickerView.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 21/05/2026.
//

import SwiftUI

struct DatePickerView: View {
    @State private var selectedDate: Date
    var mainViewModel: MainViewModel
    
    init(mainViewModel: MainViewModel) {
        self.mainViewModel = mainViewModel
        self._selectedDate = State(initialValue: mainViewModel.date)
    }
    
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
        .task(id: selectedDate) {
            guard selectedDate != mainViewModel.date else { return }
            
            try? await Task.sleep(for: .seconds(0.1))
            guard !Task.isCancelled else { return }
            
            mainViewModel.setDate(selectedDate)
        }
    }
}

#Preview {
    PreviewContentView.contentView
}
