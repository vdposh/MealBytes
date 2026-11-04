//
//  PersonalIntakeView.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 24/03/2025.
//

import SwiftUI

struct PersonalIntakeView: View {
    @ObservedObject var personalIntakeViewModel: PersonalIntakeViewModel
    
    var body: some View {
        OverviewPersonalIntakeSection(
            personalIntakeViewModel: personalIntakeViewModel
        )
        
        Section {
            NavigationLink {
                Form {
                    SexSection(
                        personalIntakeViewModel: personalIntakeViewModel
                    )
                    AgeSection(
                        personalIntakeViewModel: personalIntakeViewModel
                    )
                    WeightSection(
                        personalIntakeViewModel: personalIntakeViewModel
                    )
                    HeightSection(
                        personalIntakeViewModel: personalIntakeViewModel
                    )
                    ActivitySection(
                        personalIntakeViewModel: personalIntakeViewModel
                    )
                }
                .navigationTitle("Body Profile")
                .task {
                    personalIntakeViewModel.collapseAllSections()
                }
                .scrollEdgeEffectStyle(.soft, for: .top)
                .scrollEdgeEffectHidden(for: .bottom)
            } label: {
                Text("Body Profile")
            }
            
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
