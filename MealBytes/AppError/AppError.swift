//
//  AppError.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 04/03/2025.
//

import Foundation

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
    
    static let genericAlertTitle = "Error"

    var alertTitle: String {
        switch self {
        case .network, .networkRefresh: "Network Error"
        case .decoding: "Data Processing Issue"
        default: Self.genericAlertTitle
        }
    }

    var message: String {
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
            "No recently logged foods"
        case .disconnected:
            "Account disconnected. Log out and log back in to restore data sync."
        }
    }

    var errorDescription: String? {
        message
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
            "No foods logged recently for \(mealType.rawValue.lowercased())"
        case .disconnected:
            "Disconnected"
        }
    }
    
    func message(for mealType: MealType) -> String {
        switch self {
        case .noEntries:
            "Search for foods, then log them in the diary or bookmark them."
        case .noBookmarks:
            "Add favorite foods to bookmarks and they will appear here."
        case .noRecent:
            "Foods logged in the diary appear here unless bookmarked."
        default:
            message
        }
    }
}
