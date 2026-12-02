//
//  SearchView.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 04/03/2025.
//

import SwiftUI

struct SearchView: View {
    @State private var editModeState: EditMode = .inactive
    @Environment(\.dismiss) private var dismiss
    
    @Bindable var searchViewModel: SearchViewModel
    
    var body: some View {
        SearchViewContent(
            editModeState: $editModeState,
            searchViewModel: searchViewModel,
            mealType: searchViewModel.selectedMealType
        )
        .searchable(
            text: searchViewModel.queryBinding,
            isPresented: $searchViewModel.isSearchActive
        )
        .searchPresentationToolbarBehavior(.avoidHidingContent)
        .environment(\.editMode, $editModeState)
        .navigationTitle(searchViewModel.selectedMealType.rawValue)
        .navigationSubtitle(searchViewModel.navigationSubtitleText)
        .toolbarTitleDisplayMode(.inline)
        .toolbar {
            searchViewToolbar
        }
        .toolbar(
            searchViewModel.isAddingLoading ? .hidden : .visible,
            for: .bottomBar
        )
        .scrollEdgeEffectHidden(for: .bottom)
        .interactiveDismissDisabled(searchViewModel.isDismissDisabled)
        .onChange(of: editModeState) {
            searchViewModel.handleEditModeChange(editModeState.isEditing)
        }
        .onChange(of: searchViewModel.selectedItems) {
            withAnimation {
                searchViewModel.refreshSelectAllState()
            }
        }
        .onReceiveSearchBarHitbox {
            searchViewModel.dismissEmptySearch()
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
            cancelEditButton
            overFlowMenu
            addButton
            selectAllButton
            deleteItemsButton
        } else {
            closeButton
            selectButton
            filterButton
            
            DefaultToolbarItem(kind: .search, placement: .bottomBar)
            
            mealTypePicker
        }
    }
    
    // MARK: - Viewing Buttons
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
    
    @ToolbarContentBuilder
    private var selectButton: some ToolbarContent {
        if searchViewModel.shouldShowSelectButton {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Select") {
                    enterEditMode()
                }
                .transaction { $0.animation = nil }
                .disabled(searchViewModel.isSelectButtonDisabled)
            }
        }
    }
    
    @ToolbarContentBuilder
    private var mealTypePicker: some ToolbarContent {
        if !searchViewModel.isAddingLoading {
            ToolbarTitleMenu {
                Picker(
                    "Meal Type",
                    selection: searchViewModel.mealTypeBinding
                ) {
                    ForEach(MealType.allCases, id: \.self) { meal in
                        Text(meal.rawValue).tag(meal)
                    }
                }
            }
        }
    }
    
    // MARK: - Filter
    @ToolbarContentBuilder
    private var filterButton: some ToolbarContent {
        if searchViewModel.shouldShowFilter {
            ToolbarItem(placement: .bottomBar) {
                Menu {
                    Picker(
                        "Filter:",
                        selection: searchViewModel.segmentBinding
                    ) {
                        ForEach(ListSegment.allCases, id: \.self) { segment in
                            Label {
                                Text(segment.rawValue)
                            } icon: {
                                Image(systemName: segment.systemImage)
                            }
                            .tag(segment)
                        }
                    }
                } label: {
                    Image(
                        systemName: searchViewModel.selectedSegment.systemImage
                    )
                }
                .menuOrder(.fixed)
                .transaction { $0.animation = nil }
            }
            
            ToolbarSpacer(.fixed, placement: .bottomBar)
        }
    }
    
    // MARK: - Editing Buttons
    @ToolbarContentBuilder
    private var cancelEditButton: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel") {
                exitEditMode()
            }
        }
    }
    
    @ToolbarContentBuilder
    private var overFlowMenu: some ToolbarContent {
        let hasSelectedBookmarks = searchViewModel.selectedBookmarksCount > 0
        let foodsToBookmark = searchViewModel.selectedFoodsToBookmark
        
        if hasSelectedBookmarks || !foodsToBookmark.isEmpty {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    if hasSelectedBookmarks {
                        Section {
                            bookmarksButtons
                        } header: {
                            Text(
                                searchViewModel
                                    .selectionStatusText(
                                        for: .bookmarks,
                                        edit: true
                                    )
                            )
                        }
                    }
                    
                    if !foodsToBookmark.isEmpty {
                        Section {
                            bookmarkButton(for: foodsToBookmark)
                        } header: {
                            Text(
                                searchViewModel
                                    .selectionStatusText(
                                        for: .recent,
                                        edit: true
                                    )
                            )
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .fontWeight(.medium)
                }
            }
        }
    }
    
    @ToolbarContentBuilder
    private var addButton: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button(role: .confirm) {
                let foodsToAdd = searchViewModel.selectedFoodsToAdd
                
                searchViewModel.addHistoryOptimisticForAdd(for: foodsToAdd)
                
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
                Text("Log")
                    .fontWeight(.medium)
            }
            .transaction { $0.animation = nil }
            .badge(searchViewModel.selectedItems.count)
            .disabled(searchViewModel.selectedItems.isEmpty)
        }
    }
    
    @ToolbarContentBuilder
    private var selectAllButton: some ToolbarContent {
        ToolbarItem(placement: .bottomBar) {
            if searchViewModel.query.isEmpty {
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
        
        ToolbarSpacer(.flexible, placement: .bottomBar)
    }
    
    @ToolbarContentBuilder
    private var deleteItemsButton: some ToolbarContent {
        ToolbarItem(placement: .bottomBar) {
            Button {
                searchViewModel.showDeleteHistoryDialog = true
            } label: {
                Image(systemName: "trash")
            }
            .transaction { $0.animation = nil }
            .disabled(searchViewModel.isDeleteButtonDisabled)
            .confirmationDialog(
                "",
                isPresented: $searchViewModel.showDeleteHistoryDialog
            ) {
                Button(searchViewModel.deleteItemsTitle, role: .destructive) {
                    let ids = searchViewModel.selectedItems
                    
                    exitEditMode()
                    
                    Task {
                        await searchViewModel.deleteSearchViewItems(for: ids)
                    }
                }
            } message: {
                Text(searchViewModel.deleteItemsMessage)
            }
        }
    }
    
    // MARK: - Bookmarks Buttons
    @ViewBuilder
    private var bookmarksButtons: some View {
        Menu {
            Picker(
                "Move to...",
                selection: searchViewModel.moveSelectedBookmarksBinding {
                    exitEditMode()
                }
            ) {
                ForEach(MealType.allCases, id: \.self) { meal in
                    Text(meal.rawValue).tag(meal)
                }
            }
        } label: {
            Label("Meal Type", systemImage: "fork.knife")
        }
        
        Button {
            let ids = searchViewModel.selectedItems
            
            exitEditMode()
            
            Task {
                await searchViewModel.removeSelectedBookmarks(ids: ids)
            }
        } label: {
            Label("Unbookmark", systemImage: "bookmark.slash")
        }
    }
    
    private func bookmarkButton(for foods: [Food]) -> some View {
        Button {
            exitEditMode()
            
            Task {
                await searchViewModel.addBookmarks(for: foods)
            }
        } label: {
            Label("Bookmark", systemImage: "bookmark")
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
