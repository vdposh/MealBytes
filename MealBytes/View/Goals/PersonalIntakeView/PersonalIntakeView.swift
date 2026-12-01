//
//  PersonalIntakeView.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 24/03/2025.
//

import SwiftUI

struct PersonalIntakeView: View {
    var personalIntakeViewModel: PersonalIntakeViewModel
    
    var body: some View {
        OverviewPersonalIntakeSection(
            personalIntakeViewModel: personalIntakeViewModel
        )
        
        Section {
            PersonalIntakeSection(
                personalIntakeViewModel: personalIntakeViewModel
            )
            
            MacroDistributionSelection(
                personalIntakeViewModel: personalIntakeViewModel
            )
            
            WeightGoalSelection(
                personalIntakeViewModel: personalIntakeViewModel
            )
        }
    }
}

#Preview {
    PreviewContentView.contentView
}

#Preview {
    PreviewGoalsView.goalsView
}
