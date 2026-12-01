//
//  FormatterMealText.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 11/10/2026.
//

import SwiftUI

enum FormatterMealText {
    static func format(
        amountValue: Double,
        measurement: String,
        servingSize: Double,
        unit: String
    ) -> String {
        let formattedAmount = amountValue.asDecimal()
        
        if amountValue == 0 {
            if measurement == "g" {
                return CountedNoun.gram.forms.plural
            }
            return measurement
        }
        
        let displayMeasurement: String
        if measurement == "g" {
            displayMeasurement = "g"
        } else if measurement == "ml" {
            displayMeasurement = "ml"
        } else if measurement.starts(with: "serving") {
            displayMeasurement = CountedNoun.serving.form(for: amountValue)
        } else {
            displayMeasurement = measurement.pluralized(for: amountValue)
        }
        
        let resolvedUnit: String
        if measurement == "g" {
            resolvedUnit = "g"
        } else if measurement == "ml" {
            resolvedUnit = "ml"
        } else {
            resolvedUnit = unit
        }
        
        if servingSize == 0 {
            return "\(formattedAmount) \(displayMeasurement)"
        }
        
        if measurement == "g" || measurement == "ml" {
            return "\(formattedAmount) \(resolvedUnit)"
        }
        
        if measurement == resolvedUnit {
            return "\(formattedAmount) \(displayMeasurement)"
        }
        
        let totalSize = servingSize * amountValue
        return "\(formattedAmount) \(displayMeasurement) (\(totalSize.asDecimal()) \(resolvedUnit))"
    }
}
