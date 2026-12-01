//
//  PersonalIntakeSection.swift
//  MealBytes
//

import SwiftUI

struct PersonalIntakeSection: View {
    let personalIntakeViewModel: PersonalIntakeViewModel
    
    var body: some View {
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
        } label: {
            LabeledContent {
                if !personalIntakeViewModel.isValid {
                    NotSetRow(value: "")
                        .lineLimit(1)
                }
            } label: {
                Text("Body Profile")
            }
        }
        .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
    }
}
