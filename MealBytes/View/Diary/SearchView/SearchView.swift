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
            text: Binding(
                get: { searchViewModel.query },
                set: { newValue in
                    withAnimation {
                        searchViewModel.query = newValue
                    }
                }
            ),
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
        .alert(
            searchViewModel.deleteItemsTitle,
            isPresented: $searchViewModel.showDeleteHistoryAlert
        ) {
            Button("Delete", role: .destructive) {
                deleteSelectedHistory()
            }
        } message: {
            Text(searchViewModel.deleteItemsMessage)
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
        } else {
            closeButton
            filterButton
            selectButton
            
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
        if searchViewModel.shouldShowSelect {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    enterEditMode()
                } label: {
                    Image(systemName: "checklist")
                }
            }
        }
    }
    
    @ToolbarContentBuilder
    private var mealTypePicker: some ToolbarContent {
        if !searchViewModel.isAddingLoading {
            ToolbarTitleMenu {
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
        }
    }
    
    // MARK: - Filter
    @ToolbarContentBuilder
    private var filterButton: some ToolbarContent {
        if searchViewModel.shouldShowFilter {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    filterPicker
                } label: {
                    filterLabel
                }
                .transaction { $0.animation = nil }
            }
        }
    }
    
    @ViewBuilder
    private var filterPicker: some View {
        Picker(
            "Filter:",
            selection: Binding(
                get: { searchViewModel.selectedSegment },
                set: { searchViewModel.selectSegment($0) }
            )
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
    }
    
    private var filterLabel: some View {
        Image(systemName: searchViewModel.selectedSegment.toolbarSystemImage)
            .font(
                searchViewModel.selectedSegment == .bookmarks
                ? .subheadline
                : nil
            )
            .foregroundStyle(
                searchViewModel.selectedSegment == .all
                ? Color.primary
                : Color.white
            )
            .background {
                Circle()
                    .fill(
                        searchViewModel.selectedSegment == .all
                        ? .clear
                        : .accent
                    )
                    .frame(width: 36, height: 36)
            }
    }
    
    // MARK: - Editing Buttons
    @ToolbarContentBuilder
    private var addButton: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button(role: .confirm) {
                let foodsToAdd = searchViewModel.selectedFoodsToAdd
                
                let originalHistory = searchViewModel
                    .addHistoryOptimisticForAdd(for: foodsToAdd)
                
                exitEditMode(isAdding: true)
                
                searchViewModel.startAddMealItems(
                    for: foodsToAdd,
                    on: searchViewModel.mainViewModel.date,
                    singleAdd: false,
                    originalHistory: originalHistory,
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
    private var overFlowMenu: some ToolbarContent {
        if searchViewModel.selectedItems.isEmpty {
            filterButton
        } else {
            if searchViewModel.query.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        if searchViewModel.query.isEmpty {
                            filterPicker
                        }
                        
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
                        
                        Section {
                            recentButtons
                        } header: {
                            Text(
                                searchViewModel
                                    .selectionStatusText(for: .recent, edit: true)
                            )
                        }
                        
                        Section {
                            deleteButton
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .fontWeight(.medium)
                    }
                }
            }
        }
    }
    
    // MARK: - Bookmarks Buttons
    @ViewBuilder
    private var bookmarksButtons: some View {
        if searchViewModel.selectedBookmarksCount != 0 {
            Menu {
                Picker(
                    "Move to...",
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
    }
    
    // MARK: - Recent Buttons
    @ViewBuilder
    private var recentButtons: some View {
        if searchViewModel.selectedHistoryCount != 0 {
            Button {
                let foodsToAdd = searchViewModel.selectedHistoryFoods
                
                exitEditMode()
                
                Task {
                    await searchViewModel.addBookmarks(for: foodsToAdd)
                }
            } label: {
                Label("Bookmark", systemImage: "bookmark")
            }
        }
    }
    
    // MARK: - Delete Button
    @ViewBuilder
    private var deleteButton: some View {
        if !searchViewModel.selectedItems.isEmpty {
            Button(role: .destructive) {
                searchViewModel.showDeleteHistoryAlert = true
            } label: {
                Label(
                    "Delete (\(searchViewModel.selectedItems.count))",
                    systemImage: "trash"
                )
            }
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
    
    private func deleteSelectedHistory() {
        let ids = searchViewModel.selectedItems
        
        exitEditMode()
        
        Task {
            await searchViewModel.deleteSearchViewItems(for: ids)
        }
    }
}

#Preview {
    PreviewContentView.contentView
}

#Preview {
    PreviewSearchView.searchView
}
