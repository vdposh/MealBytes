//
//  CountedNoun.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 13/10/2026.
//

import Foundation

enum CountedNoun {
    case bookmark
    case recentEntry
    case result
    case item
    case entry
    case serving
    case gram
    
    var forms: (singular: String, plural: String) {
        switch self {
        case .bookmark: ("Bookmark", "Bookmarks")
        case .recentEntry: ("Recent Entry", "Recent Entries")
        case .result: ("Result", "Results")
        case .item: ("item", "items")
        case .entry: ("entry", "entries")
        case .serving: ("serving", "servings")
        case .gram: ("gram", "grams")
        }
    }
    
    func form(for count: some Numeric) -> String {
        count == 1 ? forms.singular : forms.plural
    }
}
