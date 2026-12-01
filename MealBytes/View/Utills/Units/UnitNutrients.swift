//
//  UnitNutrients.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 04/03/2025.
//

import SwiftUI

enum UnitNutrients: String {
    case empty
    case kcal
    case kj = "kJ"
    case g
    case mg
    case mcg
    case ml
    
    var unitDescription: String {
        self == .empty ? "" : rawValue
    }
}

#Preview {
    PreviewContentView.contentView
}
