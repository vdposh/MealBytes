//
//  SexSection.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 27/03/2025.
//

import SwiftUI

struct SexSection: View {
    @Bindable var personalIntakeViewModel: PersonalIntakeViewModel
    
    var body: some View {
        Picker("Sex", selection: $personalIntakeViewModel.selectedSex) {
            ForEach(Sex.allCases, id: \.self) { sex in
                Text(sex.rawValue).tag(sex)
            }
        }
    }
}

enum Sex: String, CaseIterable, Equatable {
    case notSet = "Not Set"
    case male = "Male"
    case female = "Female"
}

#Preview {
    PreviewContentView.contentView
}

#Preview {
    PreviewGoalsView.goalsView
}
