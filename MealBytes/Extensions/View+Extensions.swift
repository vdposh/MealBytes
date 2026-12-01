//
//  View+Extensions.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 22/03/2025.
//

import SwiftUI

extension View {
    @ViewBuilder
    func contentUnavailableView(
        for error: AppError,
        mealType: MealType,
        query: String = "",
        action: @escaping () -> Void
    ) -> some View {
        ContentUnavailableView {
            switch error {
            case .network, .networkRefresh:
                Label(
                    error.title(for: mealType),
                    systemImage: "wifi.slash"
                )
                .symbolEffect(.pulse)
                
            case .decoding:
                Label(
                    error.title(for: mealType),
                    systemImage: "exclamationmark.triangle"
                )
                .symbolEffect(.rotate, options: .nonRepeating)
                
            case .results:
                ContentUnavailableView.search(text: query)
                
            case .noEntries:
                Label(
                    error.title(for: mealType),
                    systemImage: "fork.knife"
                )
                
            case .noBookmarks:
                Label(
                    error.title(for: mealType),
                    systemImage: "bookmark"
                )
                
            case .noRecent:
                Label(
                    error.title(for: mealType),
                    systemImage: "clock"
                )
                
            case .disconnected:
                Label(
                    error.title(for: mealType),
                    systemImage: "person.fill.questionmark"
                )
                .symbolEffect(.breathe)
            }
        } description: {
            Text(error.message(for: mealType))
        } actions: {
            switch error {
            case .networkRefresh:
                Button {
                    action()
                } label: {
                    Text("Retry")
                        .fontWeight(.medium)
                        .padding(6)
                }
                .buttonStyle(.glassProminent)
            default:
                EmptyView()
            }
        }
        .transaction { $0.animation = nil }
    }
}

#Preview {
    PreviewContentView.contentView
}
