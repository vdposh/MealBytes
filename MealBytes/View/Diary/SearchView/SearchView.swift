//
//  SearchView.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 04/03/2025.
//

import SwiftUI

struct SearchView: View {
    @State private var editModeState: EditMode = .inactive
    @FocusState private var isSearchFocused: Bool
    @Environment(\.dismiss) private var dismiss
    
    @Bindable var searchViewModel: SearchViewModel
    
    var body: some View {
        SearchViewContent(
            editModeState: $editModeState,
            searchViewModel: searchViewModel,
            mealType: searchViewModel.selectedMealType
        )
        .environment(\.editMode, $editModeState)
        .navigationTitle(searchViewModel.selectedMealType.rawValue)
        .navigationSubtitle(searchViewModel.navigationSubtitleText)
        .toolbarTitleDisplayMode(.inline)
        .toolbar {
            searchViewToolbar
        }
        .toolbar(
            searchViewModel.shouldHideToolBar ? .hidden : .visible,
            for: .bottomBar
        )
        .safeAreaBar(edge: .top) {
            segmentPickerView
        }
        .safeAreaInset(edge: .bottom) {
            BottomSearchBar(
                query: $searchViewModel.query,
                isSearchActive: $searchViewModel.isSearchActive,
                isFocused: $isSearchFocused,
                isVisible: searchViewModel.shouldShowSearchBar,
                showCancelButton: searchViewModel.shouldShowCancelButton,
                onCancel: {
                    searchViewModel.resetSearchState()
                }
            )
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .scrollEdgeEffectHidden(for: .bottom)
        .onChange(of: editModeState) {
            withAnimation {
                searchViewModel.isEditingActive = editModeState.isEditing
            }
        }
        .onChange(of: searchViewModel.selectedItems) {
            withAnimation {
                searchViewModel.refreshSelectAllState()
            }
        }
        .onChange(of: searchViewModel.selectedFood) {
            if searchViewModel.selectedFood != nil {
                isSearchFocused = false
            }
        }
        .alert(
            searchViewModel.addErrorTitle,
            isPresented: $searchViewModel.showAddErrorAlert
        ) {
        } message: {
            Text(searchViewModel.addErrorMessage)
        }
    }
    
    // MARK: - Toolbar
    @ToolbarContentBuilder
    private var searchViewToolbar: some ToolbarContent {
        if searchViewModel.isEditingActive {
            selectAllButton
            addButton
            cancelEditButton
            bottomBar
        } else {
            selectButton
            closeButton
            
            if !searchViewModel.isAddingLoading {
                ToolbarTitleMenu {
                    mealTypePicker
                }
            }
        }
    }
    
    // MARK: - Editing Buttons
    @ToolbarContentBuilder
    private var addButton: some ToolbarContent {
        ToolbarItem {
            Button(role: .confirm) {
                let foodsToAdd = searchViewModel.selectedFoodsToAdd
                
                exitEditMode(isAdding: true)
                
                searchViewModel.startAddMealItems(
                    for: foodsToAdd,
                    on: searchViewModel.mainViewModel.date,
                    singleAdd: false,
                    onSuccess: {
                        dismiss()
                    }
                )
            } label: {
                Text("Add")
                    .fontWeight(.medium)
            }
            .transaction { $0.animation = nil }
            .badge(searchViewModel.selectedItems.count)
            .disabled(searchViewModel.selectedItems.isEmpty)
        }
    }
    
    @ToolbarContentBuilder
    private var cancelEditButton: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button {
                exitEditMode()
            } label: {
                Text("Cancel")
            }
        }
    }
    
    @ToolbarContentBuilder
    private var selectAllButton: some ToolbarContent {
        ToolbarItem(placement: .bottomBar) {
            if searchViewModel.isAllSelected {
                Button("Deselect All") {
                    searchViewModel.selectedItems.subtract(
                        searchViewModel.currentSegmentFoodIds
                    )
                }
                .fontWeight(.medium)
            } else {
                Button("Select All") {
                    searchViewModel.selectedItems.formUnion(
                        searchViewModel.currentSegmentFoodIds
                    )
                }
                .fontWeight(.medium)
            }
        }
    }
    
    @ToolbarContentBuilder
    private var bottomBar: some ToolbarContent {
        ToolbarSpacer(.flexible, placement: .bottomBar)
        
        ToolbarItemGroup(placement: .bottomBar) {
            if searchViewModel.selectedSegment == .bookmarks {
                bookmarksBottomBar
            } else {
                recentBottomBar
            }
        }
    }
    
    // MARK: - Bookmarks Bottom Bar
    @ViewBuilder
    private var bookmarksBottomBar: some View {
        Menu {
            Picker(
                searchViewModel.moveToMenuTitle,
                selection: Binding(
                    get: { searchViewModel.selectedMealType },
                    set: { newMealType in
                        let ids = searchViewModel.selectedItems
                        let foodsToMove = searchViewModel
                            .favoriteFoods.filter {
                                ids.contains($0.searchFoodId)
                            }
                        
                        exitEditMode()
                        
                        Task {
                            await searchViewModel
                                .transferBookmarks(
                                    for: foodsToMove,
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
            .labelsVisibility(.visible)
        } label: {
            Image(systemName: "fork.knife")
        }
        .menuOrder(.fixed)
        .transaction { $0.animation = nil }
        .disabled(searchViewModel.selectedBookmarksCount == 0)
        
        Button {
            searchViewModel.showRemoveBookmarksDialog = true
        } label: {
            Image(systemName: "bookmark.slash")
        }
        .transaction { $0.animation = nil }
        .disabled(searchViewModel.selectedBookmarksCount == 0)
        .confirmationDialog(
            searchViewModel.removeDialogMessage,
            isPresented: $searchViewModel.showRemoveBookmarksDialog,
            titleVisibility: .visible
        ) {
            Button(role: .destructive) {
                let ids = searchViewModel.selectedItems
                
                exitEditMode()
                
                Task {
                    await searchViewModel
                        .removeSelectedBookmarks(ids: ids)
                }
            } label: {
                Text(searchViewModel.removeDialogTitle)
            }
        }
    }
    
    // MARK: - Recent Bottom Bar
    @ViewBuilder
    private var recentBottomBar: some View {
        Button {
            let foodsToAdd = searchViewModel.selectedHistoryFoods
            
            exitEditMode()
            
            Task {
                await searchViewModel.addBookmarks(for: foodsToAdd)
            }
        } label: {
            Image(systemName: "bookmark")
        }
        .transaction { $0.animation = nil }
        .disabled(searchViewModel.selectedHistoryCount == 0)
        
        Button(role: .destructive) {
            searchViewModel.showRemoveHistoryDialog = true
        }
        .transaction { $0.animation = nil }
        .disabled(searchViewModel.selectedHistoryCount == 0)
        .confirmationDialog(
            searchViewModel.deleteHistoryDialogMessage,
            isPresented: $searchViewModel.showRemoveHistoryDialog,
            titleVisibility: .visible
        ) {
            Button(role: .destructive) {
                let ids = searchViewModel.selectedItems
                
                exitEditMode()
                
                Task {
                    await searchViewModel.deleteHistoryItem(for: ids)
                }
            } label: {
                Text(searchViewModel.deleteHistoryDialogTitle)
            }
        }
    }
    
    // MARK: - Viewing Buttons
    @ToolbarContentBuilder
    private var selectButton: some ToolbarContent {
        if searchViewModel.canEnterEditMode {
            ToolbarItem {
                Button("Select") {
                    enterEditMode()
                }
                .fontWeight(.medium)
            }
        }
    }
    
    @ToolbarContentBuilder
    private var closeButton: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button(role: .close) {
                dismiss()
            } label: {
                Text("Close")
                    .fontWeight(.medium)
            }
        }
    }
    
    private var mealTypePicker: some View {
        Picker(
            "Meal Type",
            selection: Binding(
                get: { searchViewModel.selectedMealType },
                set: { searchViewModel.displaySearchViewData(for: $0) }
            )
        ) {
            ForEach(MealType.allCases, id: \.self) { meal in
                Text(meal.rawValue).tag(meal)
            }
        }
    }
    
    // MARK: - Segment Picker
    @ViewBuilder
    private var segmentPickerView: some View {
        if searchViewModel.shouldShowSegmentPicker {
            Picker(
                "Sections",
                selection: Binding(
                    get: { searchViewModel.selectedSegment },
                    set: { searchViewModel.selectSegment($0) }
                )
            ) {
                ForEach(ListSegment.allCases, id: \.self) { segment in
                    Text(segment.rawValue).tag(segment)
                }
            }
            .pickerStyle(.segmented)
            .transition(.identity)
            .padding(.horizontal)
            .padding(.top, 6)
            .padding(.bottom, 3)
        }
    }
    
    // MARK: - UI Helper
    private func enterEditMode() {
        withAnimation {
            editModeState = .active
        }
    }
    
    private func exitEditMode(isAdding: Bool = false) {
        guard !searchViewModel.isMoving else { return }
        
        if isAdding {
            withAnimation {
                searchViewModel.isAddingLoading = true
            }
            
            Task { @MainActor in
                editModeState = .inactive
            }
        } else {
            withAnimation {
                editModeState = .inactive
            }
        }
        
        searchViewModel.selectedItems.removeAll()
    }
}

#Preview {
    PreviewContentView.contentView
}

#Preview {
    PreviewSearchView.searchView
}
