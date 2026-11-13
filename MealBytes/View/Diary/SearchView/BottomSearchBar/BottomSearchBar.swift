//
//  BottomSearchBar.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 13.11.2026.
//

import SwiftUI

struct BottomSearchBar: View {
    @Binding var query: String
    @Binding var isSearchActive: Bool
    @FocusState.Binding var isFocused: Bool
    
    let isVisible: Bool
    let showCancelButton: Bool
    let onCancel: () -> Void
    
    private var isSearchBarFocused: Bool {
        isSearchActive && isFocused
    }
    
    var body: some View {
        if isVisible {
            HStack(spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                    
                    TextField(
                        "",
                        text: $query,
                        prompt: Text("Search")
                            .foregroundStyle(Color.secondary)
                    )
                    .focused($isFocused)
                    .submitLabel(.search)
                    
                    if !query.isEmpty {
                        Button {
                            query = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.primary)
                        }
                        .transition(.identity)
                        .padding(.trailing, 2)
                    }
                }
                .fontWeight(.medium)
                .foregroundStyle(.primary)
                .padding(12)
                .glassEffect(.regular.interactive(), in: .capsule)
                .overlay {
                    if !isFocused {
                        Button {
                            isFocused = true
                        } label: {
                            Color.clear
                        }
                        .buttonStyle(.borderless)
                    }
                }
                
                if showCancelButton {
                    Button {
                        withAnimation(.snappy(duration: 0.3)) {
                            onCancel()
                            isFocused = false
                        }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.title2)
                            .foregroundStyle(Color.primary)
                            .padding(12)
                    }
                    .transition(.identity)
                    .glassEffect(.regular.interactive(), in: .circle)
                }
            }
            .padding(.horizontal, isSearchBarFocused ? 8 : 28)
            .padding(.bottom, isSearchBarFocused ? 8 : 0)
            .transition(.identity)
            .animation(.snappy(duration: 0.3), value: isSearchBarFocused)
            .animation(.snappy(duration: 0.3), value: query.isEmpty)
            .onChange(of: isFocused) {
                if isFocused {
                    isSearchActive = true
                }
            }
            .onChange(of: isSearchActive) {
                if !isSearchActive {
                    isFocused = false
                }
            }
        }
    }
}
