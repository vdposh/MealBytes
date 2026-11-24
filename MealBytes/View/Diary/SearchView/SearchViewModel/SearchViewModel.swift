//
//  SearchViewModel.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 04/03/2025.
//

import SwiftUI
import OSLog
import Observation

protocol SearchViewModelProtocol {
    var foodMetadataDict: [Int: FoodMetadata] { get set }
    
    func toggleBookmarkSearchView(
        for food: Food,
        mealType:MealType,
        animated: Bool
    ) async
    func loadBookmarksSearchView(for mealType: MealType) async
    func loadSearchViewData() async
    func updateMetadata(
        _ metadata: FoodMetadata,
        for mealType: MealType
    )
    func displaySearchViewData(for mealType: MealType, animated: Bool)
    func addToHistory(_ food: Food, for mealType: MealType) async
    func isBookmarkedSearchView(_ food: Food) -> Bool
    func isBookmarked(_ food: Food, for mealType: MealType) -> Bool
    func triggerFoodAlert(delay: Bool)
    func cancelAddMealItems()
    func resetSearchView()
}

@Observable
final class SearchViewModel {
    var foods: [Food] = []
    var pendingMealItems: [MealItem] = []
    var favoriteFoods: [Food] = []
    var historyFoods: [Food] = []
    var bookmarkedFoods: Set<Int> = []
    var foodMetadataDict: [Int: FoodMetadata] = [:]
    var selectedItems = Set<Food.ID>()
    var appError: AppError?
    var addError: AppError?
    var selectedFood: Food?
    var selectedMealType: MealType = .breakfast
    var selectedSegment: ListSegment = .bookmarks
    var addErrorMessage: String = ""
    var debouncedQuery: String = ""
    var query: String = "" {
        didSet {
            handleQueryChange()
        }
    }
    var isSearchActive: Bool = false
    var isLoading: Bool = false
    var isAddingLoading: Bool = false
    var isSingleAddingLoading: Bool = false
    var showMealType: Bool = false
    var showRemoveBookmarksAlert: Bool = false
    var showDeleteHistoryDialog: Bool = false
    var isEditingActive: Bool = false
    var isActivatingEditMode: Bool = false
    var isAllSelected: Bool = false
    var isMoving: Bool = false
    var showAddErrorAlert = false
    var isFoodAddedAlertVisible: Bool = false
    var isAlertInProgress: Bool = false
    var isUpdatingList: Bool = false
    
    @ObservationIgnored private var bookmarksByType: [MealType: [Food]] = [:]
    @ObservationIgnored private var bookmarkedIdsByType:
    [MealType: Set<Int>] = [:]
    @ObservationIgnored private var metadataByType:
    [MealType: [Int: FoodMetadata]] = [:]
    
    @ObservationIgnored private var historyByType: [MealType: [Food]] = [:]
    @ObservationIgnored private let maxHistoryCount = 12
    
    @ObservationIgnored private var maxResultsPerPage: Int = 20
    @ObservationIgnored private var currentPage: Int = 0
    @ObservationIgnored private var isLastPage = false
    
    @ObservationIgnored private let fatSecretManager:
    FatSecretManagerProtocol = FatSecretManager()
    @ObservationIgnored private let firestore:
    FirebaseFirestoreProtocol = FirebaseFirestore()
    @ObservationIgnored private let firebaseAuth:
    FirebaseAuthProtocol = FirebaseAuth()
    @ObservationIgnored let mainViewModel: MainViewModelProtocol
    
    @ObservationIgnored private var currentSearchTask: Task<Void, Never>?
    @ObservationIgnored private var debounceSearchTask: Task<Void, Never>?
    @ObservationIgnored private var addMealItemsTask: Task<Void, Never>?
    @ObservationIgnored private var foodAlertTask: Task<Void, Never>?
    @ObservationIgnored private var listUpdateTask: Task<Void, Never>?
    
    init(mainViewModel: MainViewModelProtocol) {
        self.mainViewModel = mainViewModel
    }
    
    // MARK: - Search
    func performSearch(_ query: String) {
        if query.isEmpty {
            foods = favoriteFoods
            appError = nil
            isLoading = false
            return
        }
        
        currentSearchTask?.cancel()
        
        isLoading = true
        let searchQuery = query
        
        currentSearchTask = Task {
            do {
                let foods = try await fatSecretManager.fetchFoods(
                    query: searchQuery,
                    page: currentPage
                )
                
                guard !Task.isCancelled, self.query == searchQuery else {
                    return
                }
                
                await MainActor.run {
                    guard !Task.isCancelled, self.query == searchQuery else {
                        return
                    }
                    
                    self.foods = foods
                    self.appError = nil
                    self.isLoading = false
                    self.isLastPage = foods.count < self.maxResultsPerPage
                }
            } catch AppError.results {
                guard !Task.isCancelled, self.query == searchQuery else {
                    return
                }
                
                await MainActor.run {
                    guard !Task.isCancelled, self.query == searchQuery else {
                        return
                    }
                    
                    if self.currentPage > 0 {
                        self.appError = nil
                        self.isLastPage = true
                    } else {
                        self.appError = .results
                    }
                    self.isLoading = false
                }
            } catch {
                guard !Task.isCancelled, self.query == searchQuery else {
                    return
                }
                
                await MainActor.run {
                    switch error {
                    case let appError as AppError:
                        self.appError = appError
                    default: self.appError = .networkRefresh
                    }
                    
                    self.isLoading = false
                }
            }
        }
    }
    
    private func handleQueryChange() {
        if query.isEmpty {
            resetSearch()
            return
        }
        
        if debouncedQuery.isEmpty {
            debouncedQuery = query
            currentPage = 0
            performSearch(query)
            return
        }
        
        debounceSearchTask?.cancel()
        debounceSearchTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(0.3))
            guard !Task.isCancelled, let self,
                  !self.query.isEmpty,
                  self.debouncedQuery != self.query else { return }
            self.debouncedQuery = self.query
            self.currentPage = 0
            self.performSearch(self.query)
        }
    }
    
    private func resetSearch() {
        debounceSearchTask?.cancel()
        debounceSearchTask = nil
        currentPage = 0
        isLastPage = false
        foods = favoriteFoods
        appError = nil
        isLoading = false
        debouncedQuery = ""
    }
    
    func resetSearchView() {
        selectedItems.removeAll()
        foodAlertTask?.cancel()
        query = ""
        addErrorMessage = ""
        selectedFood = nil
        isSearchActive = false
        isActivatingEditMode = false
        isEditingActive = false
        isFoodAddedAlertVisible = false
        isAlertInProgress = false
        showAddErrorAlert = false
        isAlertInProgress = false
        isFoodAddedAlertVisible = false
        isSingleAddingLoading = false
        addError = nil
        foodAlertTask = nil
    }
    
    func cancelAddMealItems() {
        addMealItemsTask?.cancel()
        addMealItemsTask = nil
        isSingleAddingLoading = false
        isAddingLoading = false
        pendingMealItems.removeAll()
    }
    
    // MARK: - Load SearchView Data
    func loadSearchViewData() async {
        async let segmentTask: () = loadSelectedSegment()
        
        await withTaskGroup(of: Void.self) { group in
            await loadMetadataSearchView()
            
            for mealType in MealType.allCases {
                group.addTask {
                    await self.loadBookmarksSearchView(for: mealType)
                    await self.loadHistorySearchView(for: mealType)
                }
            }
        }
        
        await segmentTask
    }
    
    // MARK: - Load Bookmarks Data
    func loadBookmarksSearchView(for mealType: MealType) async {
        guard firebaseAuth.currentUserExists() else { return }
        
        do {
            let favorites = try await firestore.loadBookmarksFirestore(
                for: mealType
            )
            
            await MainActor.run {
                applyBookmarks(favorites, for: mealType)
            }
        } catch {
            await MainActor.run {
                appError = .network
            }
        }
    }
    
    // MARK: - Load History Data
    func loadHistorySearchView(for mealType: MealType) async {
        guard firebaseAuth.currentUserExists() else { return }
        
        do {
            let history = try await firestore.loadHistoryFirestore(
                for: mealType
            )
            
            await MainActor.run {
                historyByType[mealType] = history
            }
        } catch {
            await MainActor.run {
                appError = .network
            }
        }
    }
    
    // MARK: - Load Selected Segment
    private func loadSelectedSegment() async {
        do {
            let raw = try await firestore.loadSelectedSegmentFirestore()
            await MainActor.run {
                selectedSegment = ListSegment(rawValue: raw) ?? .bookmarks
            }
        } catch {
            Logger.search
                .error(
                    "loadSelectedSegment failed: \(error.localizedDescription)"
                )
        }
    }
    
    // MARK: - Load Metadata
    func loadMetadataSearchView() async {
        guard firebaseAuth.currentUserExists() else { return }
        
        do {
            for mealType in MealType.allCases {
                let metadataDict = try await firestore.loadFoodMetadata(
                    for: mealType
                )
                await MainActor.run {
                    var updatedMetadata = metadataByType[mealType] ?? [:]
                    for (key, value) in metadataDict {
                        updatedMetadata[key] = value
                    }
                    metadataByType[mealType] = updatedMetadata
                }
            }
            
            await MainActor.run {
                foodMetadataDict = metadataByType[selectedMealType] ?? [:]
            }
        } catch {
            await MainActor.run {
                appError = .network
            }
        }
    }
    
    // MARK: - Display SearchView Data
    func displaySearchViewData(
        for mealType: MealType,
        animated: Bool = false
    ) {
        let update = {
            self.favoriteFoods = self.bookmarksByType[mealType] ?? []
            self.bookmarkedFoods = self.bookmarkedIdsByType[mealType] ?? []
            self.foodMetadataDict = self.metadataByType[mealType] ?? [:]
            
            self.historyFoods = self.visibleHistory(for: mealType)
            self.selectedMealType = mealType
            self.isLoading = false
            
            if self.query.isEmpty {
                self.foods = self.favoriteFoods
            }
        }
        
        if animated {
            withAnimation {
                update()
            }
        } else {
            update()
        }
    }
    
    // MARK: - Private State Helpers
    /// Applies bookmarks: updates dictionaries and current display if needed.
    private func applyBookmarks(_ favorites: [Food], for mealType: MealType) {
        let bookmarked = Set(favorites.map { $0.searchFoodId })
        
        bookmarksByType[mealType] = favorites
        bookmarkedIdsByType[mealType] = bookmarked
        
        if selectedMealType == mealType {
            applyCurrentBookmarks(
                favorites: favorites,
                bookmarked: bookmarked
            )
        }
    }
    
    /// Syncs displayed bookmark state for the current mealType.
    private func applyCurrentBookmarks(
        favorites: [Food],
        bookmarked: Set<Int>
    ) {
        favoriteFoods = favorites
        bookmarkedFoods = bookmarked
        
        let allHistory = historyByType[selectedMealType] ?? []
        historyFoods = allHistory.filter {
            !bookmarked.contains($0.searchFoodId)
        }
        
        if query.isEmpty {
            foods = favorites
        }
    }
    
    /// Returns history for mealType excluding items already bookmarked.
    private func visibleHistory(for mealType: MealType) -> [Food] {
        let bookmarked = bookmarkedIdsByType[mealType] ?? []
        let allHistory = historyByType[mealType] ?? []
        return allHistory.filter { !bookmarked.contains($0.searchFoodId) }
    }
    
    /// Persists bookmarks for the given mealType.
    private func persistBookmarks(
        _ favorites: [Food],
        for mealType: MealType
    ) async {
        do {
            try await firestore.addBookmarkFirestore(
                favorites,
                for: mealType
            )
        } catch {
            Logger.search
                .error("saveBookmarks failed: \(error.localizedDescription)")
        }
    }
    
    /// Rolls back bookmark state to the given snapshot.
    private func rollbackBookmarks(
        favorites: [Food],
        bookmarked: Set<Int>,
        for mealType: MealType
    ) {
        bookmarksByType[mealType] = favorites
        bookmarkedIdsByType[mealType] = bookmarked
        
        if selectedMealType == mealType {
            applyCurrentBookmarks(
                favorites: favorites,
                bookmarked: bookmarked
            )
        }
    }
    
    /// Deletes metadata for food if it is not in history for the given mealType.
    private func removeMetadataIfNotInHistory(
        for food: Food,
        mealType: MealType
    ) {
        let history = historyByType[mealType] ?? []
        let isInHistory = history.contains {
            $0.searchFoodId == food.searchFoodId
        }
        
        guard !isInHistory else { return }
        
        foodMetadataDict.removeValue(forKey: food.searchFoodId)
        metadataByType[mealType]?.removeValue(forKey: food.searchFoodId)
        
        Task {
            do {
                try await firestore.deleteFoodMetadata(
                    for: food.searchFoodId,
                    foodName: food.searchFoodName,
                    mealType: mealType
                )
            } catch {
                Logger.search
                    .error(
                        "deleteFoodMetadata failed: \(error.localizedDescription)"
                    )
            }
        }
    }
    
    /// Removes metadata from memory for foods not in history and returns their ids.
    private func orphanedMetadataIds(
        for foods: [Food],
        mealType: MealType
    ) -> [Int] {
        let history = historyByType[mealType] ?? []
        
        return foods.compactMap { food in
            let isInHistory = history.contains {
                $0.searchFoodId == food.searchFoodId
            }
            guard !isInHistory else { return nil }
            
            foodMetadataDict.removeValue(forKey: food.searchFoodId)
            metadataByType[mealType]?.removeValue(forKey: food.searchFoodId)
            return food.searchFoodId
        }
    }
    
    // MARK: - Remove Bookmarks
    func removeBookmarks(for ids: Set<Food.ID>) async {
        let originalFavoriteFoods = favoriteFoods
        let originalBookmarkedFoods = bookmarkedFoods
        
        let foodsToRemove = favoriteFoods.filter {
            ids.contains($0.searchFoodId)
        }
        
        let orphanedIds = await MainActor.run { () -> [Int] in
            withAnimation {
                favoriteFoods.removeAll { ids.contains($0.searchFoodId) }
                bookmarkedFoods.subtract(ids)
                bookmarksByType[selectedMealType] = favoriteFoods
                bookmarkedIdsByType[selectedMealType] = bookmarkedFoods
                
                historyFoods = visibleHistory(for: selectedMealType)
                
                if query.isEmpty {
                    foods = favoriteFoods
                }
            }
            
            return orphanedMetadataIds(
                for: foodsToRemove,
                mealType: selectedMealType
            )
        }
        
        if !orphanedIds.isEmpty {
            do {
                try await firestore.deleteFoodMetadataBatch(
                    for: orphanedIds,
                    mealType: selectedMealType
                )
            } catch {
                Logger.search
                    .error(
                        "deleteFoodMetadataBatch failed: \(error.localizedDescription)"
                    )
            }
        }
        
        do {
            try await firestore.addBookmarkFirestore(
                favoriteFoods,
                for: selectedMealType
            )
        } catch {
            Logger.search
                .error("removeBookmarks failed: \(error.localizedDescription)")
            
            await MainActor.run {
                rollbackBookmarks(
                    favorites: originalFavoriteFoods,
                    bookmarked: originalBookmarkedFoods,
                    for: selectedMealType
                )
            }
        }
    }
    
    func removeSelectedBookmarks(ids: Set<Food.ID>) async {
        let filtered = favoriteFoods
            .filter { ids.contains($0.searchFoodId) }
            .map { $0.searchFoodId }
        
        await removeBookmarks(for: Set(filtered))
    }
    
    // MARK: - Toggle Bookmark
    @MainActor
    func toggleBookmarkOptimistic(
        for food: Food,
        mealType: MealType,
        animated: Bool = true
    ) -> (favorites: [Food], bookmarked: Set<Int>) {
        let isAdding = !(
            bookmarkedIdsByType[mealType]?.contains(food.searchFoodId) ?? false
        )
        
        let originalFavorites = bookmarksByType[mealType] ?? []
        let originalBookmarked = bookmarkedIdsByType[mealType] ?? []
        
        let update = {
            var updatedFavorites = originalFavorites
            var updatedBookmarked = originalBookmarked
            
            if isAdding {
                if !updatedBookmarked.contains(food.searchFoodId) {
                    updatedFavorites.append(food)
                    updatedBookmarked.insert(food.searchFoodId)
                }
            } else {
                updatedFavorites
                    .removeAll { $0.searchFoodId == food.searchFoodId }
                updatedBookmarked.remove(food.searchFoodId)
                self.removeMetadataIfNotInHistory(
                    for: food,
                    mealType: mealType
                )
            }
            
            self.bookmarksByType[mealType] = updatedFavorites
            self.bookmarkedIdsByType[mealType] = updatedBookmarked
            
            if self.selectedMealType == mealType {
                self.favoriteFoods = updatedFavorites
                self.bookmarkedFoods = updatedBookmarked
                self.historyFoods = self.visibleHistory(for: mealType)
                if self.query.isEmpty {
                    self.foods = updatedFavorites
                }
            }
        }
        
        if animated {
            withAnimation {
                update()
            }
        } else {
            update()
        }
        
        return (originalFavorites, originalBookmarked)
    }
    
    func persistBookmarkToggle(
        for mealType: MealType,
        originalFavorites: [Food],
        originalBookmarked: Set<Int>
    ) async {
        do {
            let finalFavorites = bookmarksByType[mealType] ?? []
            try await firestore
                .addBookmarkFirestore(finalFavorites, for: mealType)
        } catch {
            Logger.search
                .error("toggleBookmark failed: \(error.localizedDescription)")
            await MainActor.run {
                rollbackBookmarks(
                    favorites: originalFavorites,
                    bookmarked: originalBookmarked,
                    for: mealType
                )
            }
        }
    }
    
    func toggleBookmarkSearchView(
        for food: Food,
        mealType: MealType,
        animated: Bool = true
    ) async {
        let snapshot = await toggleBookmarkOptimistic(
            for: food,
            mealType: mealType,
            animated: animated
        )
        
        await persistBookmarkToggle(
            for: mealType,
            originalFavorites: snapshot.favorites,
            originalBookmarked: snapshot.bookmarked
        )
    }
    
    // MARK: - Add Bookmarks
    func addBookmarks(for foods: [Food]) async {
        guard !foods.isEmpty else { return }
        
        let mealType = selectedMealType
        
        let originalFavoriteFoods = favoriteFoods
        let originalBookmarkedFoods = bookmarkedFoods
        
        let update = {
            for food in foods
                    where !self.bookmarkedFoods.contains(food.searchFoodId) {
                self.favoriteFoods.append(food)
                self.bookmarkedFoods.insert(food.searchFoodId)
            }
            
            self.bookmarksByType[mealType] = self.favoriteFoods
            self.bookmarkedIdsByType[mealType] = self.bookmarkedFoods
            
            self.historyFoods = self.visibleHistory(for: mealType)
            
            if self.query.isEmpty {
                self.foods = self.favoriteFoods
            }
        }
        
        await MainActor.run {
            withAnimation {
                update()
            }
        }
        
        do {
            try await firestore.addBookmarkFirestore(
                favoriteFoods,
                for: mealType
            )
        } catch {
            Logger.search
                .error("addBookmarks failed: \(error.localizedDescription)")
            await MainActor.run {
                rollbackBookmarks(
                    favorites: originalFavoriteFoods,
                    bookmarked: originalBookmarkedFoods,
                    for: mealType
                )
            }
        }
    }
    
    // MARK: - Update Metadata
    func updateMetadata(
        _ metadata: FoodMetadata,
        for mealType: MealType
    ) {
        foodMetadataDict[metadata.foodId] = metadata
        
        var updatedMetadata = metadataByType[mealType] ?? [:]
        updatedMetadata[metadata.foodId] = metadata
        metadataByType[mealType] = updatedMetadata
    }
    
    // MARK: - Bookmark Management
    func isBookmarkedSearchView(_ food: Food) -> Bool {
        bookmarkedFoods.contains(food.searchFoodId)
    }
    
    func moveBookmarks(
        from indices: IndexSet,
        to newOffset: Int,
        in filteredBookmarks: [Food]
    ) {
        let itemsToMove = indices.map { filteredBookmarks[$0] }
        let idsToMove = Set(itemsToMove.map { $0.searchFoodId })
        
        var updatedFavorites = favoriteFoods
        updatedFavorites.removeAll { idsToMove.contains($0.searchFoodId) }
        
        let insertionIndex = newOffset < filteredBookmarks.count
        ? updatedFavorites
            .firstIndex(
                where: { $0.searchFoodId == filteredBookmarks[newOffset]
                        .searchFoodId
                }) ?? updatedFavorites.count
        : updatedFavorites.count
        
        updatedFavorites.insert(contentsOf: itemsToMove, at: insertionIndex)
        favoriteFoods = updatedFavorites
        bookmarksByType[selectedMealType] = updatedFavorites
        isMoving = true
        
        if query.isEmpty {
            foods = updatedFavorites
        }
        
        Task {
            await persistBookmarks(favoriteFoods, for: selectedMealType)
            
            try? await Task.sleep(for: .seconds(0.5))
            
            await MainActor.run {
                isMoving = false
            }
        }
    }
    
    var bookmarksMoveAction: ((IndexSet, Int) -> Void)? {
        guard !isSearchActive else { return nil }
        
        return { [weak self] indices, newOffset in
            guard let self else { return }
            self.moveBookmarks(
                from: indices,
                to: newOffset,
                in: self.filteredBookmarks
            )
        }
    }
    
    func isBookmarked(_ food: Food, for mealType: MealType) -> Bool {
        let bookmarked = bookmarkedIdsByType[mealType] ?? []
        return bookmarked.contains(food.searchFoodId)
    }
    
    // MARK: - Transfer Bookmarks
    func transferBookmarks(for foods: [Food], to mealType: MealType) async {
        let fromMealType = selectedMealType
        guard fromMealType != mealType else { return }
        
        let fromIds = Set(foods.map { $0.searchFoodId })
        let fromExisting = bookmarksByType[fromMealType] ?? []
        let fromUpdated = fromExisting.filter {
            !fromIds.contains($0.searchFoodId)
        }
        
        let toExisting = bookmarksByType[mealType] ?? []
        let toExistingIds = Set(toExisting.map { $0.searchFoodId })
        let toUpdated = toExisting + foods.filter {
            !toExistingIds.contains($0.searchFoodId)
        }
        
        await MainActor.run {
            withAnimation {
                bookmarksByType[fromMealType] = fromUpdated
                bookmarkedIdsByType[fromMealType] = Set(
                    fromUpdated.map { $0.searchFoodId
                    })
                
                bookmarksByType[mealType] = toUpdated
                bookmarkedIdsByType[mealType] = Set(
                    toUpdated.map { $0.searchFoodId
                    })
                
                if selectedMealType == fromMealType {
                    favoriteFoods = fromUpdated
                    bookmarkedFoods = bookmarkedIdsByType[fromMealType] ?? []
                    historyFoods = visibleHistory(for: fromMealType)
                }
            }
        }
        
        do {
            try await firestore
                .addBookmarkFirestore(fromUpdated, for: fromMealType)
            try await firestore.addBookmarkFirestore(toUpdated, for: mealType)
            
            let metadataToMove = foods.compactMap {
                foodMetadataDict[$0.searchFoodId]
            }
            
            if !metadataToMove.isEmpty {
                try await firestore.saveFoodMetadataBatch(
                    metadataToMove,
                    for: mealType
                )
                
                await MainActor.run {
                    var updated = metadataByType[mealType] ?? [:]
                    for item in metadataToMove {
                        updated[item.foodId] = item
                    }
                    metadataByType[mealType] = updated
                }
            }
        } catch {
            Logger.search
                .error("moveBookmarks failed: \(error.localizedDescription)")
        }
    }
    
    // MARK: - Add to History
    func addToHistory(_ food: Food, for mealType: MealType) async {
        var history = historyByType[mealType] ?? []
        
        history.removeAll { $0.searchFoodId == food.searchFoodId }
        history.insert(food, at: 0)
        
        var removedFoods: [Food] = []
        while history.count > maxHistoryCount {
            if let removed = history.popLast() {
                removedFoods.append(removed)
            }
        }
        
        historyByType[mealType] = history
        
        let removedFoodsCopy = removedFoods
        let historyCopy = history
        
        await MainActor.run {
            for removedFood in removedFoodsCopy {
                if !bookmarkedFoods.contains(removedFood.searchFoodId) {
                    removeMetadataIfNotInHistory(
                        for: removedFood,
                        mealType: mealType
                    )
                }
            }
            
            if selectedMealType == mealType {
                historyFoods = historyCopy
                    .filter { !bookmarkedFoods.contains($0.searchFoodId) }
            }
        }
        
        Task {
            do {
                try await firestore.addHistoryFirestore(history, for: mealType)
            } catch {
                Logger.search
                    .error(
                        "addHistoryFirestore failed: \(error.localizedDescription)"
                    )
            }
        }
    }
    
    // MARK: - Delete Item
    func deleteSearchViewItems(for ids: Set<Food.ID>) async {
        let mealType = selectedMealType
        let originalHistory = historyByType[mealType] ?? []
        let originalFavorites = bookmarksByType[mealType] ?? []
        let originalBookmarked = bookmarkedIdsByType[mealType] ?? []
        
        let updatedHistory = originalHistory.filter {
            !ids.contains($0.searchFoodId)
        }
        let updatedFavorites = originalFavorites.filter {
            !ids.contains($0.searchFoodId)
        }
        let updatedBookmarked = originalBookmarked.subtracting(ids)
        
        await MainActor.run {
            withAnimation {
                historyByType[mealType] = updatedHistory
                bookmarksByType[mealType] = updatedFavorites
                bookmarkedIdsByType[mealType] = updatedBookmarked
                
                if selectedMealType == mealType {
                    favoriteFoods = updatedFavorites
                    bookmarkedFoods = updatedBookmarked
                    historyFoods = visibleHistory(for: mealType)
                    if query.isEmpty {
                        foods = updatedFavorites
                    }
                }
            }
        }
        
        await deleteMetadataIfOrphaned(for: ids, mealType: mealType)
        
        do {
            try await firestore.addHistoryFirestore(
                updatedHistory,
                for: mealType
            )
            try await firestore.addBookmarkFirestore(
                updatedFavorites,
                for: mealType
            )
        } catch {
            Logger.search
                .error("removeHistory failed: \(error.localizedDescription)")
            await MainActor.run {
                historyByType[mealType] = originalHistory
                bookmarksByType[mealType] = originalFavorites
                bookmarkedIdsByType[mealType] = originalBookmarked
                
                if selectedMealType == mealType {
                    favoriteFoods = originalFavorites
                    bookmarkedFoods = originalBookmarked
                    historyFoods = visibleHistory(for: mealType)
                }
            }
        }
    }
    
    private func deleteMetadataIfOrphaned(
        for ids: Set<Food.ID>,
        mealType: MealType
    ) async {
        let orphanedIds = await MainActor.run { () -> [Int] in
            var result: [Int] = []
            
            for id in ids {
                let inHistory = (historyByType[mealType] ?? []).contains {
                    $0.searchFoodId == id
                }
                let inBookmarks = bookmarkedIdsByType[mealType]?.contains(
                    id
                ) ?? false
                
                guard !inHistory && !inBookmarks else { continue }
                
                foodMetadataDict.removeValue(forKey: id)
                metadataByType[mealType]?.removeValue(forKey: id)
                result.append(id)
            }
            
            return result
        }
        
        guard !orphanedIds.isEmpty else { return }
        
        do {
            try await firestore.deleteFoodMetadataBatch(
                for: orphanedIds,
                mealType: mealType
            )
        } catch {
            Logger.search.error(
                "deleteFoodMetadataBatch failed: \(error.localizedDescription)"
            )
        }
    }
    
    // MARK: - Add Meal Items Batch
    func addMealItemsBatch(
        for foods: [Food],
        to mealType: MealType,
        on date: Date,
        singleAdd: Bool = false
    ) async -> Bool {
        guard !foods.isEmpty else { return false }
        
        var itemsToSave: [MealItem] = []
        var metadataToSave: [FoodMetadata] = []
        
        for food in foods {
            do {
                let detail = try await fatSecretManager
                    .fetchFoodDetails(foodId: food.searchFoodId)
                
                guard let defaultServing = detail.servings.serving.first else {
                    continue
                }
                
                let metadata = foodMetadataDict[food.searchFoodId]
                
                let amount: Double
                let serving: Serving
                
                if let metadata,
                   let savedAmount = Double(metadata.amount),
                   let matched = detail.servings.serving.first(
                    where: {
                        $0.measurementDescription == metadata
                            .servingDescription
                    }
                   ) {
                    amount = savedAmount
                    serving = matched
                } else {
                    amount = defaultServing.isMetricMeasurement ? 100 : 1
                    serving = defaultServing
                }
                
                let nutrients = storageNutrients(
                    for: serving,
                    amount: amount
                )
                
                itemsToSave.append(
                    MealItem(
                        foodId: food.searchFoodId,
                        foodName: food.searchFoodName,
                        portionUnit: serving.portionUnit,
                        nutrients: nutrients,
                        measurementDescription: serving.measurementDescription,
                        metricServingUnit: serving.metricServingUnit,
                        amount: amount,
                        date: date,
                        mealType: mealType
                    )
                )
                
                metadataToSave.append(
                    makeFoodMetadata(
                        from: food,
                        serving: serving,
                        amount: amount,
                        nutrients: nutrients,
                        mealType: mealType
                    )
                )
            } catch {
                if Task.isCancelled {
                    await MainActor.run {
                        isAddingLoading = false
                        isSingleAddingLoading = false
                    }
                    return false
                }
                
                await MainActor.run {
                    isAddingLoading = false
                    isSingleAddingLoading = false
                    
                    switch error {
                    case let appError as AppError:
                        addError = appError
                        addErrorMessage = appError.errorDescription
                    default:
                        addError = .network
                        addErrorMessage = AppError.network.errorDescription
                    }
                    
                    showAddErrorAlert = true
                }
                
                return false
            }
        }
        
        let finalItems = itemsToSave
        let finalMetadata = metadataToSave
        
        if singleAdd {
            await MainActor.run {
                pendingMealItems.append(contentsOf: finalItems)
            }
        } else {
            await MainActor.run {
                for item in finalItems {
                    mainViewModel.addMealItemMainView(
                        item,
                        to: mealType,
                        for: date
                    )
                }
            }
        }
        
        do {
            try await firestore.addMealItemsFirestoreBatch(finalItems)
            
            if !finalMetadata.isEmpty {
                try await firestore.saveFoodMetadataBatch(
                    finalMetadata,
                    for: mealType
                )
                
                await MainActor.run {
                    for metadata in finalMetadata {
                        updateMetadata(metadata, for: mealType)
                    }
                }
            }
            
            let currentHistory = historyByType[mealType] ?? []
            try await firestore
                .addHistoryFirestore(currentHistory, for: mealType)
        } catch {
            await MainActor.run {
                isAddingLoading = false
                isSingleAddingLoading = false
                
                switch error {
                case let appError as AppError:
                    addError = appError
                    addErrorMessage = appError.errorDescription
                default:
                    addError = .network
                    addErrorMessage = AppError.network.errorDescription
                }
                
                showAddErrorAlert = true
            }
            
            return false
        }
        
        return true
    }
    
    @MainActor
    func addHistoryOptimisticForAdd(for foods: [Food]) -> [Food] {
        let targetMealType = selectedMealType
        let originalHistory = historyByType[targetMealType] ?? []
        guard !foods.isEmpty else { return originalHistory }
        
        var history = originalHistory
        let newIds = Set(foods.map { $0.searchFoodId })
        history.removeAll { newIds.contains($0.searchFoodId) }
        history.insert(contentsOf: foods, at: 0)
        
        while history.count > maxHistoryCount {
            history.removeLast()
        }
        
        historyByType[targetMealType] = history
        
        if selectedMealType == targetMealType {
            withAnimation {
                historyFoods = visibleHistory(for: targetMealType)
                if !query.isEmpty {
                    self.foods.removeAll { newIds.contains($0.searchFoodId) }
                }
            }
        }
        
        return originalHistory
    }
    
    func startAddMealItems(
        for foods: [Food],
        on date: Date,
        singleAdd: Bool,
        originalHistory: [Food],
        onSuccess: @escaping () -> Void
    ) {
        addMealItemsTask?.cancel()
        
        if singleAdd {
            isSingleAddingLoading = true
        }
        
        addMealItemsTask = Task {
            
            let success = await addMealItemsBatch(
                for: foods,
                to: selectedMealType,
                on: date,
                singleAdd: singleAdd
            )
            
            if success {
                if singleAdd {
                    addMealItemToMainView()
                }
                
                onSuccess()
            }
        }
    }
    
    func addMealItemToMainView() {
        guard let item = pendingMealItems.last else { return }
        
        mainViewModel.addMealItemMainView(
            item,
            to: item.mealType,
            for: item.date
        )
        
        pendingMealItems.removeAll()
    }
    
    // MARK: - Batch Helpers
    private func makeMealItem(
        from food: Food,
        metadata: FoodMetadata,
        mealType: MealType,
        date: Date
    ) -> MealItem {
        let isMetric = [UnitNutrients.g.rawValue, UnitNutrients.ml.rawValue]
            .contains(metadata.measurementDescription)
        
        return MealItem(
            foodId: food.searchFoodId,
            foodName: food.searchFoodName,
            portionUnit: isMetric
            ? metadata.metricServingUnit
            : metadata.measurementDescription,
            nutrients: metadata.nutrients,
            measurementDescription: metadata.measurementDescription,
            metricServingUnit: metadata.metricServingUnit,
            amount: Double(metadata.amount) ?? 0,
            date: date,
            mealType: mealType
        )
    }
    
    private func makeFoodMetadata(
        from food: Food,
        serving: Serving,
        amount: Double,
        nutrients: [NutrientType: Double],
        mealType: MealType
    ) -> FoodMetadata {
        let adjusted = adjustedMacros(from: nutrients)
        
        return FoodMetadata(
            foodId: food.searchFoodId,
            foodName: food.searchFoodName,
            mealType: mealType,
            amount: String(amount),
            servingDescription: serving.measurementDescription,
            calories: adjusted.calories,
            fat: adjusted.fat,
            carbs: adjusted.carbs,
            protein: adjusted.protein,
            formattedText: FormatterMealText.format(
                amountValue: amount,
                measurement: serving.measurementDescription,
                servingSize: serving.metricServingAmount,
                unit: serving.metricServingUnit
            ),
            measurementDescription: serving.measurementDescription,
            metricServingAmount: serving.metricServingAmount,
            metricServingUnit: serving.metricServingUnit,
            nutrients: nutrients
        )
    }
    
    private func storageNutrients(
        for serving: Serving,
        amount: Double
    ) -> [NutrientType: Double] {
        let baseAmount = serving.isMetricMeasurement ? amount * 0.01 : amount
        
        return NutrientValueProvider()
            .fromServing(serving)
            .reduce(into: [NutrientType: Double]()) { result, value in
                let scaled = value.value * baseAmount
                result[value.type] = value.type == .servingSize
                ? value.value
                : scaled
            }
    }
    
    private func adjustedMacros(
        from nutrients: [NutrientType: Double]
    ) -> (calories: Double, fat: Double, carbs: Double, protein: Double) {
        (
            nutrients[.calories] ?? 0,
            nutrients[.fat] ?? 0,
            nutrients[.carbohydrate] ?? 0,
            nutrients[.protein] ?? 0
        )
    }
    
    var selectedFoodsToAdd: [Food] {
        let ids = selectedItems
        guard !ids.isEmpty else { return [] }
        
        let bookmarked = favoriteFoods.filter {
            ids.contains($0.searchFoodId)
        }
        let bookmarkedIds = Set(bookmarked.map { $0.searchFoodId })
        
        let recent = historyFoods.filter {
            ids.contains($0.searchFoodId) &&
            !bookmarkedIds.contains($0.searchFoodId)
        }
        let recentIds = Set(recent.map { $0.searchFoodId })
        
        let results = foods.filter {
            ids.contains($0.searchFoodId) &&
            !bookmarkedIds.contains($0.searchFoodId) &&
            !recentIds.contains($0.searchFoodId)
        }
        
        return bookmarked + recent + results
    }
    
    // MARK: - Select Segment
    func selectSegment(_ segment: ListSegment) {
        guard selectedSegment != segment else { return }
        
        triggerListUpdateLock()
        
        withAnimation {
            selectedSegment = segment
            refreshSelectAllState()
        }
        
        Task {
            do {
                try await firestore
                    .saveSelectedSegmentFirestore(segment.rawValue)
            } catch {
                Logger.search
                    .error(
                        "saveSelectedSegment failed: \(error.localizedDescription)"
                    )
            }
        }
    }
    
    func refreshSelectAllState() {
        let sourceIds = currentSegmentFoodIds
        isAllSelected = !sourceIds.isEmpty
        && sourceIds.isSubset(of: selectedItems)
    }
    
    var currentSegmentFoodIds: Set<Food.ID> {
        let sourceFoods: [Food]
        switch selectedSegment {
        case .bookmarks: sourceFoods = favoriteFoods
        case .recent: sourceFoods = historyFoods
        case .all: sourceFoods = favoriteFoods + historyFoods
        }
        
        return Set(sourceFoods.map { $0.searchFoodId })
    }
    
    // MARK: - Pagination
    enum PageDirection {
        case next
        case previous
    }
    
    func canLoadPage(direction: PageDirection) -> Bool {
        switch direction {
        case .next: !isLastPage && foods.count == maxResultsPerPage
        case .previous: currentPage > 0
        }
    }
    
    func loadPage(direction: PageDirection) {
        isLoading = true
        
        switch direction {
        case .next: currentPage += 1
        case .previous:
            if currentPage > 0 {
                currentPage -= 1
            }
        }
        performSearch(query)
    }
    
    // MARK: - State
    var contentState: SearchContentState {
        if isLoading {
            return .loading
        }
        
        if isAddingLoading {
            return .adding
        }
        
        if let error = appError {
            return .error(error)
        }
        
        if !debouncedQuery.isEmpty {
            return foods.isEmpty ? .error(.results) : .results
        }
        
        if favoriteFoods.isEmpty && historyFoods.isEmpty {
            return .emptyEntries
        }
        
        switch selectedSegment {
        case .bookmarks:
            return favoriteFoods.isEmpty ? .emptyBookmarks : .results
        case .recent:
            return historyFoods.isEmpty ? .emptyRecent : .results
        case .all:
            return .results
        }
    }
    
    var shouldShowHistorySection: Bool {
        (
            selectedSegment == .recent ||
            selectedSegment == .all ||
            !debouncedQuery.isEmpty
        )
        && !filteredHistory.isEmpty
    }

    var shouldShowBookmarksSection: Bool {
        (
            selectedSegment == .bookmarks ||
            selectedSegment == .all ||
            !debouncedQuery.isEmpty
        )
        && !filteredBookmarks.isEmpty
    }
    
    var isResultsDisabled: Bool {
        showRemoveBookmarksAlert ||
        showDeleteHistoryDialog ||
        showAddErrorAlert
    }
    
    var shouldShowFilter: Bool {
        query.isEmpty &&
        !isAddingLoading &&
        (
            !favoriteFoods.isEmpty ||
            !historyFoods.isEmpty ||
            !filteredResults.isEmpty
        )
    }
    
    var shouldShowSelect: Bool {
        guard !isAddingLoading else { return false }
        
        if !debouncedQuery.isEmpty {
            return !filteredResults.isEmpty
            || !filteredBookmarks.isEmpty
            || !filteredHistory.isEmpty
        }
        
        switch selectedSegment {
        case .bookmarks:
            return !favoriteFoods.isEmpty
        case .recent:
            return !historyFoods.isEmpty
        case .all:
            return !favoriteFoods.isEmpty || !historyFoods.isEmpty
        }
    }
    
    func dismissEmptySearch() {
        if query.isEmpty && isSearchActive {
            isSearchActive = false
        }
    }
    
    // MARK: - Error
    enum SearchContentState: Equatable {
        case loading
        case adding
        case error(AppError)
        case emptyEntries
        case emptyBookmarks
        case emptyRecent
        case results
    }
    
    // MARK: - Alert
    func triggerFoodAlert(delay: Bool) {
        foodAlertTask?.cancel()
        foodAlertTask = Task { @MainActor [weak self] in
            guard let self else { return }
            
            withAnimation(.snappy(duration: 0.3)) {
                self.isFoodAddedAlertVisible = false
                self.isAlertInProgress = true
            }
            
            if delay {
                try? await Task.sleep(for: .seconds(0.3))
                guard !Task.isCancelled else { return }
            }
            
            withAnimation(.snappy(duration: 0.3)) {
                self.isFoodAddedAlertVisible = true
                self.isSingleAddingLoading = false
            }
            
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            
            withAnimation(.snappy(duration: 0.3)) {
                self.isFoodAddedAlertVisible = false
            }
            
            try? await Task.sleep(for: .seconds(0.3))
            guard !Task.isCancelled else { return }
            
            withAnimation(.snappy(duration: 0.3)) {
                self.isAlertInProgress = false
            }
        }
    }
    
    // MARK: - Filtered Lists
    var filteredBookmarks: [Food] {
        filteredByQuery(favoriteFoods)
    }
    
    var filteredHistory: [Food] {
        filteredByQuery(historyFoods)
    }
    
    var selectedHistoryFoods: [Food] {
        historyFoods.filter {
            selectedItems.contains($0.searchFoodId)
        }
    }
    
    var filteredResults: [Food] {
        let historyIds = Set(historyFoods.map { $0.searchFoodId })
        return foods.filter { food in
            !isBookmarkedSearchView(food) &&
            !historyIds.contains(food.searchFoodId)
        }
    }
    
    private func filteredByQuery(_ list: [Food]) -> [Food] {
        guard !debouncedQuery.isEmpty else { return list }
        let lowercased = debouncedQuery.lowercased()
        return list.filter {
            $0.searchFoodName.lowercased().contains(lowercased)
        }
    }
    
    // MARK: - UI Helper
    var isDismissDisabled: Bool {
        isSearchActive || isEditingActive
    }

    var usesRowIndices: Bool {
        isUpdatingList && !isEditingActive
    }

    func editModeBinding(
        for editModeState: Binding<EditMode>
    ) -> Binding<EditMode> {
        Binding(
            get: { editModeState.wrappedValue },
            set: { newValue in
                if newValue.isEditing {
                    self.isActivatingEditMode = true
                } else {
                    self.isActivatingEditMode = false
                    editModeState.wrappedValue = newValue
                }
            }
        )
    }

    @MainActor
    func activateEditMode(using editModeState: Binding<EditMode>) async {
        guard isActivatingEditMode else { return }

        await Task.yield()

        guard !Task.isCancelled else { return }

        withAnimation {
            editModeState.wrappedValue = .active
        }
        
        isActivatingEditMode = false
    }

    func triggerListUpdateLock() {
        listUpdateTask?.cancel()
        isUpdatingList = true
        
        listUpdateTask = Task {
            try? await Task.sleep(for: .seconds(0.35))
            guard !Task.isCancelled else { return }
            
            self.isUpdatingList = false
        }
    }
    
    var queryBinding: Binding<String> {
        Binding(
            get: { self.query },
            set: { newValue in
                withAnimation {
                    self.query = newValue
                }
            }
        )
    }
    
    var selectedItemsBinding: Binding<Set<Food.ID>> {
        Binding(
            get: { self.selectedItems },
            set: { newValue in
                withAnimation {
                    self.selectedItems = newValue
                }
            }
        )
    }
    
    func moveBookmarkBinding(for food: Food) -> Binding<MealType> {
        Binding(
            get: { self.selectedMealType },
            set: { newMealType in
                Task {
                    await self.transferBookmarks(
                        for: [food],
                        to: newMealType
                    )
                }
            }
        )
    }
    
    var mealTypeBinding: Binding<MealType> {
        Binding(
            get: { self.selectedMealType },
            set: {
                self.triggerListUpdateLock()
                self.displaySearchViewData(for: $0, animated: true)
            }
        )
    }
    
    var segmentBinding: Binding<ListSegment> {
        Binding(
            get: { self.selectedSegment },
            set: { self.selectSegment($0) }
        )
    }
    
    func moveSelectedBookmarksBinding(
        onExitEditMode: @escaping () -> Void
    ) -> Binding<MealType> {
        Binding(
            get: { self.selectedMealType },
            set: { newMealType in
                let ids = self.selectedItems
                let foodsToMove = self.favoriteFoods.filter {
                    ids.contains($0.searchFoodId)
                }
                
                onExitEditMode()
                
                Task {
                    await self.transferBookmarks(
                        for: foodsToMove,
                        to: newMealType
                    )
                }
            }
        )
    }
    
    var energyUnit: EnergyUnit {
        mainViewModel.energyUnit
    }
    
    func handleEditModeChange(_ isEditing: Bool) {
        withAnimation {
            isEditingActive = isEditing
        }
        
        if query.isEmpty && isSearchActive {
            isSearchActive = false
        }
    }
    
    func isDestructiveAdd(for food: Food) -> Bool {
        guard historyFoods.first?.searchFoodId != food.searchFoodId else {
            return false
        }
        
        return !query.isEmpty || historyFoods.contains {
            $0.searchFoodId == food.searchFoodId
        }
    }
    
    var isDeleteButtonDisabled: Bool {
        guard !selectedItems.isEmpty else { return true }
        
        let deletableIds = Set(filteredBookmarks.map(\.searchFoodId))
            .union(filteredHistory.map(\.searchFoodId))
        
        return selectedItems.isDisjoint(with: deletableIds)
    }

    var showPagination: Bool {
        return !query.isEmpty && contentState == .results
    }
    
    var navigationSubtitleText: String {
        isEditingActive
        ? selectionStatusText(for: selectedSegment,edit: false)
        : ""
    }
    
    var selectedBookmarksCount: Int {
        favoriteFoods.filter { selectedItems.contains($0.searchFoodId) }.count
    }
    
    var selectedHistoryCount: Int {
        historyFoods.filter { selectedItems.contains($0.searchFoodId) }.count
    }
    
    var selectedResultsCount: Int {
        let bookmarkedIds = Set(favoriteFoods.map { $0.searchFoodId })
        let historyIds = Set(historyFoods.map { $0.searchFoodId })
        
        return foods.filter {
            selectedItems.contains($0.searchFoodId) &&
            !bookmarkedIds.contains($0.searchFoodId) &&
            !historyIds.contains($0.searchFoodId)
        }.count
    }
    
    func selectionStatusText(
        for segment: ListSegment,
        edit: Bool = false
    ) -> String {
        if segment == .all || !debouncedQuery.isEmpty {
            let bookmarks = selectedBookmarksCount
            let recent = selectedHistoryCount
            let results = selectedResultsCount
            let total = bookmarks + recent + results
            
            guard total > 0 else { return "Select" }
            
            let noun: String
            if recent == 0 && results == 0 {
                noun = bookmarks == 1 ? "Bookmark" : "Bookmarks"
            } else if bookmarks == 0 && results == 0 {
                noun = "Recent"
            } else {
                noun = total == 1 ? "item" : "items"
            }
            
            return edit
            ? "Edit \(total) \(noun.lowercased())"
            : "\(total) \(noun)"
        }
        
        let count = segment == .bookmarks
        ? selectedBookmarksCount
        : selectedHistoryCount
        
        let noun = segment == .bookmarks
        ? (count == 1 ? "Bookmark" : "Bookmarks")
        : "Recent"
        
        guard count > 0 else { return "Select" }
        
        return edit ? "Edit \(count) \(noun.lowercased())" : "\(count) \(noun)"
    }
    
    var deleteItemsMessage: String {
        let bookmarks = selectedBookmarksCount
        let recent = selectedHistoryCount
        
        let bookmarksText = bookmarks == 1
        ? "1 selected bookmark"
        : "\(bookmarks) selected bookmarks"
        
        let recentText: String
        if bookmarks == 0 {
            recentText = recent == 1
            ? "1 selected recent log"
            : "\(recent) selected recent logs"
        } else {
            recentText = recent == 1
            ? "1 recent log"
            : "\(recent) recent logs"
        }
        
        let target: String
        if recent == 0 {
            target = bookmarksText
        } else if bookmarks == 0 {
            target = recentText
        } else {
            target = "\(bookmarksText) and \(recentText)"
        }
        
        return "\(target) will be deleted."
    }
    
    var deleteItemsTitle: String {
        let bookmarks = selectedBookmarksCount
        let recent = selectedHistoryCount
        let total = bookmarks + recent
        
        let noun: String
        if recent == 0 {
            noun = bookmarks == 1 ? "bookmark" : "bookmarks"
        } else if bookmarks == 0 {
            noun = recent == 1 ? "recent log" : "recent logs"
        } else {
            noun = total == 1 ? "item" : "items"
        }
        
        return "Delete \(total) \(noun)"
    }
    
    var addErrorTitle: String {
        switch addError {
        case .network, .networkRefresh: return "Network Error"
        case .decoding: return "Data Processing Issue"
        default: return "Error"
        }
    }
}

enum ListSegment: String, CaseIterable {
    case all = "All Logs"
    case bookmarks = "Bookmarks"
    case recent = "Recent"
    
    var systemImage: String {
        switch self {
        case .all: "line.3.horizontal.decrease"
        case .bookmarks: "bookmark"
        case .recent: "clock"
        }
    }
    
    var toolbarSystemImage: String {
        switch self {
        case .all: "line.3.horizontal.decrease"
        case .bookmarks: "bookmark.fill"
        case .recent: "clock.fill"
        }
    }
}

extension SearchViewModel: SearchViewModelProtocol {}

#Preview {
    PreviewContentView.contentView
}

#Preview {
    PreviewSearchView.searchView
}
