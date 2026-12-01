//
//  PersonalIntakeSnapshot.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 23.11.2026.
//

import SwiftUI

struct PersonalIntakeSnapshot: Equatable {
    let calculatedIntake: String
    let weight: String
    let height: String
    let sex: Sex
    let activity: Activity
    let weightUnit: WeightUnit
    let heightUnit: HeightUnit
    let weightGoal: WeightGoal
    let distribution: MacroDistribution
    let birthDate: Date?
    let isValid: Bool
}
