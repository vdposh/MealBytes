//
//  AppError.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 04/03/2025.
//

import SwiftUI

enum AppError: Error, Identifiable, LocalizedError, Equatable {
    var id: UUID {
        UUID()
    }
    
    case network
    case networkRefresh
    case decoding
    case results
    case noEntries
    case noBookmarks
    case noRecent
    case disconnected
    
    var errorDescription: String {
        switch self {
        case .network, .networkRefresh:
            """
            Unable to connect to the network.
            Ensure internet access and try again.
            """
        case .decoding:
            "There was a problem reading the data. Ensure your connection is stable and try again later."
        case .results:
            ""
        case .noEntries:
            "No foods yet"
        case .noBookmarks:
            "No bookmarks yet"
        case .noRecent:
            "No recent logs yet"
        case .disconnected:
            "Account disconnected. Log out and log back in to restore data sync."
        }
    }
    
    func title(for mealType: MealType) -> String {
        switch self {
        case .network, .networkRefresh:
            "Network error"
        case .decoding:
            "Data processing issue"
        case .results:
            ""
        case .noEntries:
            "No \(mealType.rawValue) entries yet"
        case .noBookmarks:
            "No \(mealType.rawValue) bookmarks yet"
        case .noRecent:
            "No \(mealType.rawValue) recent logs yet"
        case .disconnected:
            "Disconnected"
        }
    }
    
    func message(for mealType: MealType) -> String {
        switch self {
        case .noEntries:
            "Search for foods and add them to the diary or bookmarks."
        case .noBookmarks:
            "Add favorite foods to bookmarks and they will appear here."
        case .noRecent:
            "Foods added to the diary appear here unless bookmarked."
        case .disconnected:
            "Account disconnected. Log out and log back in to restore data sync."
        default:
            errorDescription
        }
    }
}
