//
//  GoalsEditingSnapshot.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 23.11.2026.
//

import SwiftUI

struct GoalsEditingSnapshot: Equatable {
    let intakeSource: IntakeSource
    let personal: PersonalIntakeSnapshot
    let macros: MacrosIntakeSnapshot
    let custom: CustomIntakeSnapshot
}
