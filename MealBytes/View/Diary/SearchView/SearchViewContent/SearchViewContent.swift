//
//  SearchViewContent.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 20.08.2026.
//

import SwiftUI

struct SearchViewContent: View {
    @Binding var editModeState: EditMode
    @Bindable var searchViewModel: SearchViewModel
    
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
            contentUnavailableView(for: .noBookmarks, mealType: mealType) {}
            
        case .emptyRecent:
            contentUnavailableView(for: .noRecent, mealType: mealType) {}
            
        case .results:
            resultsList
        }
    }
    
    // MARK: - Results List
    private var resultsList: some View {
        List(selection: searchViewModel.selectedItemsBinding) {
            bookmarksSection
            historySection
            resultsSection
        }
        .animation(.default, value: searchViewModel.selectedMealType)
        .scrollDismissesKeyboard(.immediately)
        .overlay {
            if searchViewModel.isSingleAddingLoading ||
                searchViewModel.isFoodAddedAlertVisible {
                FoodAddedAlertView(
                    isLoading: searchViewModel.isSingleAddingLoading
                )
            }
        }
        .disabled(searchViewModel.isResultsDisabled)
    }
    
    // MARK: - Bookmarks Section
    @ViewBuilder
    private var bookmarksSection: some View {
        if searchViewModel.shouldShowBookmarksSection {
            let items = searchViewModel.filteredBookmarks
            Section {
                if searchViewModel.isUpdatingList && !editModeState.isEditing {
                    ForEach(items.indices, id: \.self) { index in
                        foodRow(for: items[index])
                    }
                } else {
                    ForEach(items, id: \.searchFoodId) { food in
                        foodRow(for: food)
                            .moveDisabled(!editModeState.isEditing)
                    }
                    .onMove(perform: searchViewModel.bookmarksMoveAction)
                }
            } header: {
                Text("Bookmarks")
                
            }
        }
    }
    
    // MARK: - History Section
    @ViewBuilder
    private var historySection: some View {
        if searchViewModel.shouldShowHistorySection {
            let items = searchViewModel.filteredHistory
            Section {
                if searchViewModel.isUpdatingList && !editModeState.isEditing {
                    ForEach(items.indices, id: \.self) { index in
                        foodRow(for: items[index])
                    }
                } else {
                    ForEach(items, id: \.searchFoodId) { food in
                        foodRow(for: food)
                    }
                }
            } header: {
                Text("Recent")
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
                    if searchViewModel.isUpdatingList && !editModeState.isEditing {
                        ForEach(items.indices, id: \.self) { index in
                            foodRow(for: items[index])
                        }
                    } else {
                        ForEach(items, id: \.searchFoodId) { food in
                            foodRow(for: food)
                        }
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
        .transaction { $0.animation = nil }
        .swipeActions {
            FoodSearchActions(
                searchViewModel: searchViewModel,
                food: food
            )
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            FoodSearchActions(
                searchViewModel: searchViewModel,
                food: food,
                isLeading: true
            )
        }
        .contextMenu {
            if !editModeState.isEditing {
                FoodSearchActions(
                    searchViewModel: searchViewModel,
                    food: food,
                    isContextMenu: true
                )
            }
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
