//
//  EnergyUnit.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 06.10.2026.
//

import SwiftUI

enum EnergyUnit: String, CaseIterable, Equatable {
    case kcal = "kcal"
    case kj = "kJ"
    
    var title: String {
        switch self {
        case .kcal: return "Kilocalories (kcal)"
        case .kj: return "Kilojoules (kJ)"
        }
    }
    
    func fromKcal(kcal: Double) -> Double {
        switch self {
        case .kcal: return kcal
        case .kj: return kcal * 4.184
        }
    }
    
    func toKcal(value: Double) -> Double {
        switch self {
        case .kcal: return value
        case .kj: return value / 4.184
        }
    }
}

extension EnergyUnit {
    var unitNutrient: UnitNutrients {
        switch self {
        case .kcal: return .kcal
        case .kj: return .kj
        }
    }
}
