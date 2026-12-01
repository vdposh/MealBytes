//
//  FoodAddedAlertView.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 25/08/2025.
//

import SwiftUI

struct FoodAddedAlertView: View {
    var isLoading: Bool = false
    
    var body: some View {
        HStack {
            if isLoading {
                ProgressView()
            } else {
                Image(systemName: "text.badge.plus")
                    .transition(.blurReplace)
                
                Text("Logged in Diary")
                    .fontWeight(.medium)
                    .font(.subheadline)
                    .transition(.blurReplace)
            }
        }
        .foregroundStyle(.secondary)
        .padding(.vertical, 14)
        .padding(.horizontal, 16)
        .background(.regularMaterial)
        .glassEffect(.clear)
        .clipShape(isLoading ? AnyShape(.circle) : AnyShape(.capsule))
        .containerRelativeFrame(.vertical) { height, _ in
            height * 0.3
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
        .allowsHitTesting(false)
    }
}

#Preview {
    PreviewContentView.contentView
}

#Preview {
    PreviewSearchView.searchView
}
