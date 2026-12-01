//
//  SelectionRow.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 23.09.2026.
//

import SwiftUI

struct SelectionRow: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selectionAtAppearance: Bool?
    
    let title: String
    var icon: String? = nil
    var description: String? = nil
    let isSelected: Bool
    var checkmarkColor: Color = .accent
    let action: () -> Void
    
    var body: some View {
        Button {
            action()
            dismiss()
        } label: {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.trailing, 50)
                .overlay(alignment: .trailing) {
                    if selectionAtAppearance ?? isSelected {
                        Image(systemName: "checkmark")
                            .font(.headline)
                            .foregroundStyle(checkmarkColor)
                            .padding(.trailing, 2)
                    }
                }
        }
        .task {
            selectionAtAppearance = isSelected
        }
    }
    
    @ViewBuilder
    private var content: some View {
        if let icon {
            Label {
                textContent
            } icon: {
                Image(systemName: icon)
                    .foregroundStyle(.customGray)
            }
        } else {
            textContent
        }
    }
    
    @ViewBuilder
    private var textContent: some View {
        VStack(alignment: .leading) {
            Text(title)
                .foregroundStyle(Color.primary)
            
            if let description {
                Text(description)
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
            }
        }
    }
}

#Preview {
    PreviewContentView.contentView
}
