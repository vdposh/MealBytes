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
    
    private var isBookmarked: Bool {
        searchViewModel.isBookmarkedSearchView(food)
    }
    
    private var isInHistory: Bool {
        searchViewModel.historyFoods.contains {
            $0.searchFoodId == food.searchFoodId
        }
    }
    
    var body: some View {
        if isContextMenu {
            if isBookmarked {
                moveToMealTypeButton
                Divider()
                bookmarkButton
            } else {
                bookmarkButton
                if isInHistory {
                    Divider()
                    deleteHistoryButton
                }
            }
        } else if isLeading {
            addToDiaryButton
        } else {
            bookmarkButton
        }
    }
    
    @ViewBuilder
    private var deleteHistoryButton: some View {
        if isInHistory {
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
        Button(
            role: isContextMenu ? (
                isBookmarked ? .destructive : nil
            ) : .destructive
        ) {
            let snapshot = searchViewModel.toggleBookmarkOptimistic(
                for: food,
                mealType: searchViewModel.selectedMealType
            )
            
            Task {
                await searchViewModel.persistBookmarkToggle(
                    for: searchViewModel.selectedMealType,
                    originalFavorites: snapshot.favorites,
                    originalBookmarked: snapshot.bookmarked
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
        if isBookmarked {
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
