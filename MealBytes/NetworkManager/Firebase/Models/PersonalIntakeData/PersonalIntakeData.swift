//
//  PersonalIntakeData.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 24/03/2025.
//

import SwiftUI

struct PersonalIntakeData: Codable {
    let calculatedPersonalIntake: String
    let age: String
    let birthDate: String?
    let selectedSex: String
    let selectedActivity: String
    let weight: String
    let selectedWeightUnit: String
    let height: String
    let selectedHeightUnit: String
    let selectedWeightGoal: String
    let selectedDistribution: String?
    
    init(
        calculatedPersonalIntake: String,
        age: String,
        birthDate: String? = nil,
        selectedSex: String,
        selectedActivity: String,
        weight: String,
        selectedWeightUnit: String,
        height: String,
        selectedHeightUnit: String,
        selectedWeightGoal: String,
        selectedDistribution: String?
    ) {
        self.calculatedPersonalIntake = calculatedPersonalIntake
        self.age = age
        self.birthDate = birthDate
        self.selectedSex = selectedSex
        self.selectedActivity = selectedActivity
        self.weight = weight
        self.selectedWeightUnit = selectedWeightUnit
        self.height = height
        self.selectedHeightUnit = selectedHeightUnit
        self.selectedWeightGoal = selectedWeightGoal
        self.selectedDistribution = selectedDistribution
    }
}
