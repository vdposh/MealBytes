//
//  SearchViewContent.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 20.08.2026.
//

import SwiftUI

struct SearchViewContent: View {
    @Binding var editModeState: EditMode
    @ObservedObject var searchViewModel: SearchViewModel
    
    let mealType: MealType
    
    var body: some View {
        contentBody
            .transition(.identity)
            .navigationDestination(
                item: $searchViewModel.selectedFood
            ) { food in
                FoodView(
                    mealType: mealType,
                    food: food,
                    searchViewModel: searchViewModel,
                    mainViewModel: searchViewModel.mainViewModel,
                    amount: "",
                    measurementDescription: "",
                    isEditingMealItem: false
                )
            }
    }
    
    // MARK: - Content Body
    @ViewBuilder
    private var contentBody: some View {
        switch searchViewModel.contentState {
        case .loading:
            LoadingView()
            
        case .adding:
            LoadingView()
            
        case .error(let error):
            contentUnavailableView(
                for: error,
                mealType: mealType,
                query: searchViewModel.debouncedQuery
            ) {
                searchViewModel.performSearch(searchViewModel.query)
            }
            
        case .emptyEntries:
            contentUnavailableView(for: .noEntries, mealType: mealType) {}
            
        case .emptyBookmarks:
            contentUnavailableView(for: .noBookmarks, mealType: mealType) {
                searchViewModel.performSearch(searchViewModel.query)
            }
            
        case .emptyRecent:
            contentUnavailableView(for: .noRecent, mealType: mealType) {}
            
        case .results:
            resultsList
        }
    }
    
    // MARK: - Results List
    private var resultsList: some View {
        List(
            selection: editModeState.isEditing
            ? $searchViewModel.selectedItems
            : .constant([])
        ) {
            bookmarksSection
            historySection
            resultsSection
        }
        .animation(nil, value: searchViewModel.selectedSegment)
        .animation(nil, value: searchViewModel.query.isEmpty)
        .scrollDismissesKeyboard(.immediately)
        .overlay {
            FoodAddedAlertView(
                isVisible: $searchViewModel.isFoodAddedAlertVisible
            )
            .animation(
                .bouncy(duration: 0.3),
                value: searchViewModel.isFoodAddedAlertVisible
            )
        }
        .disabled(
            searchViewModel.showRemoveBookmarksDialog ||
            searchViewModel.showRemoveHistoryDialog ||
            searchViewModel.showAddErrorAlert
        )
        .onChange(of: searchViewModel.selectedItems) {
            withAnimation {
                searchViewModel
                    .selectedItems = searchViewModel.selectedItems
            }
        }
    }
    
    // MARK: - Bookmarks Section
    @ViewBuilder
    private var bookmarksSection: some View {
        let showBookmarks = searchViewModel.selectedSegment == .bookmarks ||
        !searchViewModel.debouncedQuery.isEmpty
        let items = searchViewModel.filteredBookmarks
        
        if showBookmarks && !items.isEmpty {
            Section {
                ForEach(items, id: \.searchFoodId) { food in
                    foodRow(for: food)
                        .moveDisabled(!editModeState.isEditing)
                }
                .onMove { indices, newOffset in
                    searchViewModel.moveBookmarks(
                        from: indices,
                        to: newOffset,
                        in: items
                    )
                }
            } header: {
                Text("Bookmarks")
            }
        }
    }
    
    // MARK: - History Section
    @ViewBuilder
    private var historySection: some View {
        let showHistory = searchViewModel.selectedSegment == .recent ||
        !searchViewModel.debouncedQuery.isEmpty
        let items = searchViewModel.filteredHistory
        
        if showHistory && !items.isEmpty {
            Section {
                ForEach(items, id: \.searchFoodId) { food in
                    foodRow(for: food)
                }
            } header: {
                Text("Recent Log")
            }
        }
    }
    
    // MARK: - Results Section
    @ViewBuilder
    private var resultsSection: some View {
        if !searchViewModel.debouncedQuery.isEmpty {
            let items = searchViewModel.filteredResults
            
            if !items.isEmpty {
                Section {
                    ForEach(items, id: \.searchFoodId) { food in
                        foodRow(for: food)
                    }
                } header: {
                    Text("Results")
                }
            }
            
            if searchViewModel.showPagination {
                Section {
                    pageButton(direction: .next)
                    pageButton(direction: .previous)
                }
            }
        }
    }
    
    // MARK: - Food Row
    private func foodRow(for food: Food) -> some View {
        Button {
            searchViewModel.selectedFood = food
        } label: {
            FoodDetailView(
                food: food,
                foodMetadata: searchViewModel
                    .foodMetadataDict[food.searchFoodId],
                energyUnit: searchViewModel.energyUnit,
                showChevron: !editModeState.isEditing
            )
        }
        .swipeActions(allowsFullSwipe: false) {
            historyDeleteAction(for: food)
            bookmarkAction(for: food)
            moveToMealTypeAction(for: food)
        }
        .contextMenu {
            if searchViewModel.selectedSegment == .bookmarks {
                moveToMealTypeAction(for: food, isContextMenu: true)
                Divider()
                bookmarkAction(for: food, isContextMenu: true)
            } else {
                bookmarkAction(for: food, isContextMenu: true)
                Divider()
                historyDeleteAction(for: food, isContextMenu: true)
            }
        }
    }
    
    // MARK: - Swipe Actions and Context Menu
    @ViewBuilder
    private func historyDeleteAction(
        for food: Food,
        isContextMenu: Bool = false
    ) -> some View {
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
    
    private func bookmarkAction(
        for food: Food,
        isContextMenu: Bool = false
    ) -> some View {
        let isBookmarked = searchViewModel.isBookmarkedSearchView(food)
        
        return Button(
            role: isContextMenu ? (
                isBookmarked ? .destructive : nil
            ) : .destructive
        ) {
            Task {
                await searchViewModel
                    .toggleBookmarkSearchView(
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
    private func moveToMealTypeAction(
        for food: Food,
        isContextMenu: Bool = false
    ) -> some View {
        if searchViewModel.selectedSegment == .bookmarks &&
            searchViewModel.debouncedQuery.isEmpty {
            Menu {
                Picker(
                    searchViewModel.moveToMenuTitle,
                    selection: Binding(
                        get: { searchViewModel.selectedMealType },
                        set: { newMealType in
                            Task {
                                await searchViewModel.transferBookmarks(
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
                .labelsVisibility(isContextMenu ? .hidden : .visible)
            } label: {
                Label("Meal Type", systemImage: "fork.knife")
            }
            .tint(isContextMenu ? nil : .orange)
        }
    }
    
    // MARK: - Page Buttons
    @ViewBuilder
    private func pageButton(
        direction: SearchViewModel.PageDirection
    ) -> some View {
        if searchViewModel.canLoadPage(direction: direction) {
            Button {
                searchViewModel.loadPage(direction: direction)
            } label: {
                switch direction {
                case .next:
                    HStack {
                        Image(systemName: "chevron.right")
                            .font(.footnote)
                        
                        Text("Next Page")
                    }
                    
                case .previous:
                    HStack {
                        Image(systemName: "chevron.left")
                            .font(.footnote)
                        
                        Text("Previous Page")
                    }
                }
            }
            .foregroundStyle(.accent)
        }
    }
}

#Preview {
    PreviewContentView.contentView
}
