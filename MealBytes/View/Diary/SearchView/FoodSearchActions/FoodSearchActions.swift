//
//  FoodSearchActions.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 11.11.2026.
//

import SwiftUI

struct FoodSearchActions: View {
    @Bindable var searchViewModel: SearchViewModel
    let food: Food
    var isContextMenu: Bool = false
    var isLeading: Bool = false
    var isDestructive: Bool = false
    
    var body: some View {
        if isContextMenu {
            if searchViewModel.selectedSegment == .bookmarks {
                moveToMealTypeButton
                Divider()
                bookmarkButton
            } else {
                bookmarkButton
                Divider()
                deleteHistoryButton
            }
        } else if isLeading {
            addToDiaryButton
        } else {
            bookmarkButton
        }
    }
    
    @ViewBuilder
    private var deleteHistoryButton: some View {
        if searchViewModel.selectedSegment == .recent &&
            searchViewModel.debouncedQuery.isEmpty {
            Button(role: .destructive) {
                Task {
                    await searchViewModel
                        .deleteHistoryItem(for: [food.searchFoodId])
                }
            }
            .labelStyle(.titleAndIcon)
        }
    }
    
    private var addToDiaryButton: some View {
        Button(
            role: searchViewModel.isDestructiveAdd(for: food)
            ? .destructive
            : nil
        ) {
            searchViewModel.startAddMealItems(
                for: [food],
                on: searchViewModel.mainViewModel.date,
                singleAdd: true,
                onSuccess: {}
            )
        } label: {
            Label("Add", systemImage: "plus")
        }
        .tint(.accent)
    }
    
    private var bookmarkButton: some View {
        let isBookmarked = searchViewModel
            .isBookmarkedSearchView(food)
        
        return Button(
            role: isContextMenu ? (
                isBookmarked ? .destructive : nil
            ) : .destructive
        ) {
            Task {
                await searchViewModel.toggleBookmarkSearchView(
                    for: food,
                    mealType: searchViewModel.selectedMealType
                )
            }
        } label: {
            Label(
                isBookmarked ? "Unbookmark" : "Bookmark",
                systemImage: isBookmarked ? "bookmark.slash" : "bookmark"
            )
        }
        .tint(isContextMenu ? nil : (isBookmarked ? nil : .yellow))
    }
    
    @ViewBuilder
    private var moveToMealTypeButton: some View {
        if searchViewModel.selectedSegment == .bookmarks &&
            searchViewModel.debouncedQuery.isEmpty {
            Menu {
                Picker(
                    searchViewModel.moveToMenuTitle,
                    selection: Binding(
                        get: { searchViewModel.selectedMealType },
                        set: { newMealType in
                            Task {
                                await searchViewModel
                                    .transferBookmarks(
                                        for: [food],
                                        to: newMealType
                                    )
                            }
                        }
                    )
                ) {
                    ForEach(MealType.allCases, id: \.self) { meal in
                        Text(meal.rawValue).tag(meal)
                    }
                }
            } label: {
                Label("Meal Type", systemImage: "fork.knife")
            }
        }
    }
}
