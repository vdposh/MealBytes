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
    var debouncedQuery: String = ""
    private(set) var query: String = "" {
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
    var isAllSelected: Bool = false
    var isMoving: Bool = false
    var showAddErrorAlert = false
    var isFoodAddedAlertVisible: Bool = false
    
    @ObservationIgnored private var bookmarksByType: [MealType: [Food]] = [:]
    @ObservationIgnored private var bookmarkedIdsByType:
    [MealType: Set<Int>] = [:]
    @ObservationIgnored private var metadataByType:
    [MealType: [Int: FoodMetadata]] = [:]
    
    @ObservationIgnored private var historyByType: [MealType: [Food]] = [:]
    @ObservationIgnored private let maxHistoryCount = 12
    
    private var matchedSearchFoodIds: Set<Food.ID> = []
    private var loggedSearchResultIds: [MealType: Set<Food.ID>] = [:]
    private var currentPage = 0
    private var hasNextPage = false
    private var selectButtonVisible = false
    
    @ObservationIgnored private var requestedPage = 0
    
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
    
    init(mainViewModel: MainViewModelProtocol) {
        self.mainViewModel = mainViewModel
    }
    
    // MARK: - Search
    var queryBinding: Binding<String> {
        Binding(
            get: { self.query },
            set: { newValue in
                withAnimation {
                    if !self.isSelectButtonDisabled {
                        self.selectButtonVisible = self.shouldShowSelectButton
                    }
                    
                    self.query = newValue
                }
            }
        )
    }
    
    func performSearch(_ query: String, page: Int? = nil) {
        if query.isEmpty {
            resetSearch()
            return
        }
        guard query == debouncedQuery else { return }
        
        currentSearchTask?.cancel()
        
        let page = page ?? requestedPage
        requestedPage = page
        if !isLoading {
            selectButtonVisible = shouldShowSelectButton
            isLoading = true
        }
        let searchQuery = query
        
        currentSearchTask = Task {
            do {
                let response = try await fatSecretManager.fetchFoods(
                    query: searchQuery,
                    page: page
                )
                
                await MainActor.run {
                    guard !Task.isCancelled,
                          debouncedQuery == searchQuery else {
                        return
                    }
                    
                    appError = nil
                    
                    let isEmptyPage = response
                        .foods.isEmpty && page > currentPage
                    if isEmptyPage {
                        requestedPage = currentPage
                        hasNextPage = false
                    } else {
                        currentPage = page
                        foods = response.foods
                        matchedSearchFoodIds.formUnion(
                            response.foods.lazy.map(\.id)
                        )
                        hasNextPage = response.hasNextPage(after: page)
                    }
                    
                    isLoading = false
                    
                    if isEmptyPage && filteredResults.isEmpty {
                        loadPage(direction: .previous)
                    }
                }
            } catch {
                await MainActor.run {
                    guard !Task.isCancelled,
                          debouncedQuery == searchQuery else {
                        return
                    }
                    
                    appError = error as? AppError ?? .networkRefresh
                    isLoading = false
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
            startSearch(for: query)
            return
        }
        
        debounceSearchTask?.cancel()
        debounceSearchTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(0.3))
            guard !Task.isCancelled, let self,
                  !self.query.isEmpty,
                  self.debouncedQuery != self.query else { return }
            self.startSearch(for: self.query)
        }
    }
    
    private func startSearch(for query: String) {
        isLoading = true
        debouncedQuery = query
        currentPage = 0
        hasNextPage = false
        foods = []
        matchedSearchFoodIds.removeAll()
        loggedSearchResultIds.removeAll()
        performSearch(query, page: 0)
    }
    
    private func resetSearch() {
        currentSearchTask?.cancel()
        currentSearchTask = nil
        debounceSearchTask?.cancel()
        debounceSearchTask = nil
        currentPage = 0
        requestedPage = 0
        hasNextPage = false
        matchedSearchFoodIds.removeAll()
        loggedSearchResultIds.removeAll()
        foods = favoriteFoods
        appError = nil
        isLoading = false
        debouncedQuery = ""
    }
    
    func dismissEmptySearch() {
        if query.isEmpty && isSearchActive {
            isSearchActive = false
        }
    }
    
    // MARK: - Search View
    func resetSearchView() {
        selectedItems.removeAll()
        foodAlertTask?.cancel()
        query = ""
        isSearchActive = false
        isEditingActive = false
        isFoodAddedAlertVisible = false
        showAddErrorAlert = false
        isSingleAddingLoading = false
        selectedFood = nil
        addError = nil
        foodAlertTask = nil
    }
    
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
            
            if self.query.isEmpty {
                self.foods = self.favoriteFoods
                self.isLoading = false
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
    
    var mealTypeBinding: Binding<MealType> {
        Binding(
            get: { self.selectedMealType },
            set: { self.displaySearchViewData(for: $0, animated: true) }
        )
    }
    
    var isDismissDisabled: Bool {
        (isSearchActive && !query.isEmpty) || isEditingActive
    }
    
    var energyUnit: EnergyUnit {
        mainViewModel.energyUnit
    }
    
    // MARK: - Food Metadata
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
    
    func updateMetadata(
        _ metadata: FoodMetadata,
        for mealType: MealType
    ) {
        metadataByType[mealType, default: [:]][metadata.foodId] = metadata
        if selectedMealType == mealType {
            foodMetadataDict[metadata.foodId] = metadata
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
    
    private func deleteMetadataIfOrphaned(
        for ids: Set<Food.ID>,
        mealType: MealType
    ) async {
        guard !ids.isEmpty else { return }
        
        let orphanedIds = await MainActor.run { () -> [Food.ID] in
            guard let bookmarks = bookmarkedIdsByType[mealType] else {
                return []
            }
            let history = historyByType[mealType] ?? []
            let orphanedIds = ids.subtracting(history.map(\.id))
                .subtracting(bookmarks)
            
            for id in orphanedIds {
                metadataByType[mealType]?.removeValue(forKey: id)
                if selectedMealType == mealType {
                    foodMetadataDict.removeValue(forKey: id)
                }
            }
            return Array(orphanedIds)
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
    
    // MARK: - Bookmarks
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
    
    func isBookmarkedSearchView(_ food: Food) -> Bool {
        bookmarkedFoods.contains(food.searchFoodId)
    }
    
    func isBookmarked(_ food: Food, for mealType: MealType) -> Bool {
        let bookmarked = bookmarkedIdsByType[mealType] ?? []
        return bookmarked.contains(food.searchFoodId)
    }
    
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
    func toggleBookmarkOptimistic(for food: Food, mealType: MealType) {
        let originalFavorites = applyBookmarkToggle(
            for: food,
            mealType: mealType
        )
        
        Task {
            await persistBookmarkToggle(
                for: mealType,
                originalFavorites: originalFavorites
            )
        }
    }
    
    func toggleBookmarkSearchView(
        for food: Food,
        mealType: MealType,
        animated: Bool = true
    ) async {
        let originalFavorites = await MainActor.run {
            applyBookmarkToggle(
                for: food,
                mealType: mealType,
                animated: animated
            )
        }
        
        await persistBookmarkToggle(
            for: mealType,
            originalFavorites: originalFavorites
        )
    }
    
    private func applyBookmarkToggle(
        for food: Food,
        mealType: MealType,
        animated: Bool = true
    ) -> [Food] {
        let originalFavorites = bookmarksByType[mealType] ?? []
        
        let update = {
            var updatedFavorites = originalFavorites
            
            if self.isBookmarked(food, for: mealType) {
                updatedFavorites
                    .removeAll { $0.searchFoodId == food.searchFoodId }
                self.removeMetadataIfNotInHistory(
                    for: food,
                    mealType: mealType
                )
            } else {
                updatedFavorites.append(food)
            }
            
            self.applyBookmarks(updatedFavorites, for: mealType)
        }
        
        if animated {
            withAnimation {
                update()
            }
        } else {
            update()
        }
        
        return originalFavorites
    }
    
    private func persistBookmarkToggle(
        for mealType: MealType,
        originalFavorites: [Food]
    ) async {
        do {
            let finalFavorites = await MainActor.run {
                bookmarksByType[mealType] ?? []
            }
            try await firestore
                .addBookmarkFirestore(finalFavorites, for: mealType)
        } catch {
            Logger.search
                .error("toggleBookmark failed: \(error.localizedDescription)")
            await MainActor.run {
                applyBookmarks(originalFavorites, for: mealType)
            }
        }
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
    
    // MARK: - Reorder Bookmarks
    func bookmarksMoveAction(for items: [Food]) -> ((IndexSet, Int) -> Void)? {
        guard !isSearchActive else { return nil }
        
        let mealType = selectedMealType
        return { [weak self] indices, newOffset in
            guard let self, self.selectedMealType == mealType,
                  self.filteredBookmarks == items else { return }
            self.moveBookmarks(
                from: indices,
                to: newOffset,
                in: items
            )
        }
    }
    
    private func moveBookmarks(
        from indices: IndexSet,
        to newOffset: Int,
        in filteredBookmarks: [Food]
    ) {
        guard !indices.isEmpty,
              indices.allSatisfy(filteredBookmarks.indices.contains),
              (0...filteredBookmarks.count).contains(newOffset) else { return }
        
        let movedIDs = Set(indices.map { filteredBookmarks[$0].searchFoodId })
        let source = IndexSet(favoriteFoods.indices.filter {
            movedIDs.contains(favoriteFoods[$0].searchFoodId)
        })
        let nextFood = filteredBookmarks.dropFirst(newOffset).first
        let destination = nextFood.flatMap { favoriteFoods.firstIndex(of: $0) }
        ?? favoriteFoods.endIndex
        
        var updatedFavorites = favoriteFoods
        updatedFavorites.move(fromOffsets: source, toOffset: destination)
        guard filteredByQuery(updatedFavorites) != filteredBookmarks else {
            return
        }
        
        let mealType = selectedMealType
        favoriteFoods = updatedFavorites
        bookmarksByType[mealType] = updatedFavorites
        isMoving = true
        if query.isEmpty {
            foods = updatedFavorites
        }
        
        Task {
            await persistBookmarks(updatedFavorites, for: mealType)
            
            try? await Task.sleep(for: .seconds(0.5))
            
            await MainActor.run {
                isMoving = false
            }
        }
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
    
    // MARK: - Move Bookmarks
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
    
    // MARK: - History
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
    
    func addToHistory(_ food: Food, for mealType: MealType) async {
        let (history, evictedIds) = await MainActor.run {
            updateHistory(adding: [food], for: mealType)
        }
        
        Task {
            do {
                try await firestore.addHistoryFirestore(history, for: mealType)
                await deleteMetadataIfOrphaned(
                    for: evictedIds,
                    mealType: mealType
                )
            } catch {
                Logger.search.error(
                    "addHistoryFirestore failed: \(error.localizedDescription)"
                )
            }
        }
    }
    
    private func historyAdding(
        _ foods: [Food],
        for mealType: MealType
    ) -> [Food] {
        var seenIds = Set<Food.ID>()
        let history = foods + (historyByType[mealType] ?? [])
        let uniqueFoods = history.filter { seenIds.insert($0.id).inserted }
        return Array(uniqueFoods.prefix(maxHistoryCount))
    }
    
    private func updateHistory(
        adding foods: [Food],
        for mealType: MealType
    ) -> (history: [Food], evictedIds: Set<Food.ID>) {
        let previous = historyByType[mealType] ?? []
        let history = historyAdding(foods, for: mealType)
        let evictedIds = Set(previous.map(\.id)).subtracting(history.map(\.id))
        historyByType[mealType] = history
        if selectedMealType == mealType {
            historyFoods = visibleHistory(for: mealType)
        }
        return (history, evictedIds)
    }
    
    /// Returns history for mealType excluding items already bookmarked.
    private func visibleHistory(for mealType: MealType) -> [Food] {
        let bookmarked = bookmarkedIdsByType[mealType] ?? []
        let allHistory = historyByType[mealType] ?? []
        return allHistory.filter { !bookmarked.contains($0.searchFoodId) }
    }
    
    // MARK: - Delete Items
    func deleteSearchViewItems(for ids: Set<Food.ID>) async {
        let mealType = selectedMealType
        let originalHistory = historyByType[mealType] ?? []
        let originalFavorites = bookmarksByType[mealType] ?? []
        let originalBookmarked = bookmarkedIdsByType[mealType] ?? []
        let deletedIds = Set(originalHistory.map(\.searchFoodId))
            .union(originalBookmarked)
            .intersection(ids)
        guard !deletedIds.isEmpty else { return }
        
        let updatedHistory = originalHistory.filter {
            !deletedIds.contains($0.searchFoodId)
        }
        let updatedFavorites = originalFavorites.filter {
            !deletedIds.contains($0.searchFoodId)
        }
        let updatedBookmarked = originalBookmarked.subtracting(deletedIds)
        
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
        
        await deleteMetadataIfOrphaned(for: deletedIds, mealType: mealType)
        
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
    
    var isDeleteButtonDisabled: Bool {
        guard !selectedItems.isEmpty else { return true }
        
        let deletableIds = Set(filteredBookmarks.map(\.searchFoodId))
            .union(filteredHistory.map(\.searchFoodId))
        
        return selectedItems.isDisjoint(with: deletableIds)
    }
    
    var deleteItemsTitle: String {
        let bookmarks = selectedBookmarksCount
        let recent = selectedHistoryCount
        let total = bookmarks + recent
        
        let noun: CountedNoun
        if recent == 0 {
            noun = .bookmark
        } else if bookmarks == 0 {
            noun = .recentEntry
        } else {
            noun = .item
        }
        
        return "Delete \(total) \(noun.form(for: total))"
    }
    
    var deleteItemsMessage: String {
        let bookmarks = selectedBookmarksCount
        let recent = selectedHistoryCount
        
        let bookmarkNoun = CountedNoun.bookmark.form(for: bookmarks)
        let recentNoun = CountedNoun.recentEntry.form(for: recent)
        
        let target: String
        if recent == 0 {
            target = "\(bookmarks) selected \(bookmarkNoun)"
        } else if bookmarks == 0 {
            target = "\(recent) selected \(recentNoun)"
        } else {
            target = "\(bookmarks) \(bookmarkNoun) and \(recent) \(recentNoun)"
        }
        
        return "\(target) will be deleted."
    }
    
    // MARK: - Add Meal Items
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
        
        let results = filteredResults.filter {
            ids.contains($0.searchFoodId) &&
            !bookmarkedIds.contains($0.searchFoodId) &&
            !recentIds.contains($0.searchFoodId)
        }
        
        return bookmarked + recent + results
    }
    
    func isDestructiveAdd(for food: Food) -> Bool {
        guard !isBookmarkedSearchView(food),
              historyFoods.first?.searchFoodId != food.searchFoodId else {
            return false
        }
        
        return !query.isEmpty || historyFoods.contains {
            $0.searchFoodId == food.searchFoodId
        }
    }
    
    func addHistoryOptimisticForAdd(for foods: [Food]) {
        guard !foods.isEmpty else { return }
        
        let previewHistory = historyAdding(foods, for: selectedMealType)
        withAnimation {
            historyFoods = previewHistory.filter {
                !bookmarkedFoods.contains($0.id)
            }
        }
    }
    
    func startAddMealItems(
        for foods: [Food],
        on date: Date,
        singleAdd: Bool,
        onSuccess: @escaping () -> Void
    ) {
        addMealItemsTask?.cancel()
        
        let mealType = selectedMealType
        let searchQuery = debouncedQuery
        let searchPage = currentPage
        let resultIds = singleAdd && !searchQuery.isEmpty
        ? Set(filteredResults.map(\.id)).intersection(foods.map(\.id))
        : []
        
        if singleAdd {
            addHistoryOptimisticForAdd(for: foods)
            foodAlertTask?.cancel()
            isSingleAddingLoading = true
            isFoodAddedAlertVisible = false
        }
        
        addMealItemsTask = Task {
            guard let loggedIds = await addMealItemsBatch(
                for: foods,
                to: mealType,
                on: date,
                singleAdd: singleAdd
            ) else { return }
            
            await MainActor.run {
                guard !Task.isCancelled else { return }
                
                if singleAdd {
                    withAnimation {
                        isSingleAddingLoading = false
                    }
                    
                    let loggedResultIds = resultIds.intersection(loggedIds)
                    if !loggedResultIds.isEmpty,
                       debouncedQuery == searchQuery {
                        loggedSearchResultIds[mealType, default: []]
                            .formUnion(loggedResultIds)
                        
                        if selectedMealType == mealType,
                           currentPage == searchPage,
                           filteredResults.isEmpty {
                            loadPage(
                                direction: canLoadPage(direction: .next)
                                ? .next
                                : .previous
                            )
                        }
                    }
                }
                
                onSuccess()
            }
        }
    }
    
    func cancelAddMealItems() {
        addMealItemsTask?.cancel()
        foodAlertTask?.cancel()
        isSingleAddingLoading = false
        isAddingLoading = false
        isFoodAddedAlertVisible = false
        addMealItemsTask = nil
        foodAlertTask = nil
        historyFoods = visibleHistory(for: selectedMealType)
    }
    
    private func addMealItemsBatch(
        for foods: [Food],
        to mealType: MealType,
        on date: Date,
        singleAdd: Bool
    ) async -> Set<Food.ID>? {
        guard !foods.isEmpty, !Task.isCancelled else { return nil }
        
        var itemsToSave: [MealItem] = []
        var metadataToSave: [FoodMetadata] = []
        
        for food in foods {
            do {
                let detail = try await fatSecretManager
                    .fetchFoodDetails(foodId: food.searchFoodId)
                try Task.checkCancellation()
                
                guard let defaultServing = detail.servings.serving.first else {
                    continue
                }
                
                let metadata = await MainActor.run {
                    metadataByType[mealType]?[food.searchFoodId]
                }
                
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
                await showAddMealItemsError(error)
                return nil
            }
        }
        
        let finalItems = itemsToSave
        let finalMetadata = metadataToSave
        
        let shouldSave = await MainActor.run {
            guard !Task.isCancelled else { return false }
            
            if !singleAdd {
                for item in finalItems {
                    mainViewModel.addMealItemMainView(
                        item,
                        to: mealType,
                        for: date
                    )
                }
            }
            
            return true
        }
        guard shouldSave else { return nil }
        
        let loggedIds = Set(finalItems.map(\.foodId))
        let loggedFoods = foods.filter { loggedIds.contains($0.id) }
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
            
            let (history, evictedIds) = await MainActor.run {
                updateHistory(adding: loggedFoods, for: mealType)
            }
            try await firestore.addHistoryFirestore(history, for: mealType)
            
            let orphanCandidates = evictedIds.union(loggedIds)
            await deleteMetadataIfOrphaned(
                for: orphanCandidates,
                mealType: mealType
            )
        } catch {
            await showAddMealItemsError(error)
            return nil
        }
        
        if singleAdd, let item = finalItems.last {
            await MainActor.run {
                mainViewModel
                    .addMealItemMainView(item, to: mealType, for: date)
            }
        }
        
        return loggedIds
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
    
    // MARK: - Segment
    var segmentBinding: Binding<ListSegment> {
        Binding(
            get: { self.selectedSegment },
            set: { self.selectSegment($0) }
        )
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
    
    func selectSegment(_ segment: ListSegment) {
        guard selectedSegment != segment else { return }
        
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
    
    // MARK: - Edit Mode
    func handleEditModeChange(_ isEditing: Bool) {
        withAnimation {
            isEditingActive = isEditing
        }
        
        if query.isEmpty && isSearchActive {
            isSearchActive = false
        }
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
    
    // MARK: - UI Helper
    var shouldShowSelectButton: Bool {
        guard !isAddingLoading else { return false }
        if isSelectButtonDisabled { return selectButtonVisible }
        guard contentState == .results else { return false }
        
        return debouncedQuery.isEmpty ||
        !filteredResults.isEmpty ||
        !filteredBookmarks.isEmpty ||
        !filteredHistory.isEmpty
    }
    
    var isSelectButtonDisabled: Bool {
        isLoading || query != debouncedQuery
    }
    
    var selectedFoodsToBookmark: [Food] {
        let recent = historyFoods.filter {
            selectedItems.contains($0.searchFoodId)
        }
        return recent + selectedResultsFoods
    }
    
    var navigationSubtitleText: String {
        isEditingActive
        ? selectionStatusText(for: selectedSegment,edit: false)
        : ""
    }
    
    func selectionStatusText(
        for segment: ListSegment,
        edit: Bool = false
    ) -> String {
        if edit, segment == .recent, let resultsSelectionStatusText {
            return resultsSelectionStatusText
        }
        
        if segment == .all || (!edit && !debouncedQuery.isEmpty) {
            let bookmarks = selectedBookmarksCount
            let recent = selectedHistoryCount
            let results = selectedResultsFoods.count
            let total = bookmarks + recent + results
            
            guard total > 0 else { return "Select" }
            
            let noun: CountedNoun
            if recent == 0 && results == 0 {
                noun = .bookmark
            } else if bookmarks == 0 && results == 0 {
                noun = .recentEntry
            } else if bookmarks == 0 && recent == 0 {
                noun = .result
            } else {
                noun = .item
            }
            
            let form = noun.form(for: total)
            return edit
            ? "Edit \(total) \(form)"
            : "\(total) \(form)"
        }
        
        let count = segment == .bookmarks
        ? selectedBookmarksCount
        : selectedHistoryCount
        
        guard count > 0 else { return "Select" }
        
        let noun: CountedNoun = segment == .bookmarks
        ? .bookmark
        : .recentEntry
        let form = noun.form(for: count)
        return edit ? "Edit \(count) \(form)" : "\(count) \(form)"
    }
    
    private var resultsSelectionStatusText: String? {
        let results = selectedResultsFoods.count
        guard results > 0 else { return nil }
        let resultNoun = CountedNoun.result.form(for: results)
        
        let recent = selectedHistoryCount
        guard recent > 0 else { return "Edit \(results) \(resultNoun)" }
        let recentNoun = CountedNoun.recentEntry.form(for: recent)
        return "Edit \(recent) \(recentNoun) and \(results) \(resultNoun)"
    }
    
    var selectedBookmarksCount: Int {
        favoriteFoods.filter { selectedItems.contains($0.searchFoodId) }.count
    }
    
    var selectedHistoryCount: Int {
        historyFoods.filter { selectedItems.contains($0.searchFoodId) }.count
    }
    
    private var selectedResultsFoods: [Food] {
        guard !debouncedQuery.isEmpty, !selectedItems.isEmpty else {
            return []
        }
        
        return filteredResults.filter {
            selectedItems.contains($0.searchFoodId)
        }
    }
    
    // MARK: - Pagination
    enum PageDirection {
        case next
        case previous
    }
    
    var showPagination: Bool {
        !query.isEmpty &&
        (canLoadPage(direction: .next) || canLoadPage(direction: .previous))
    }
    
    func canLoadPage(direction: PageDirection) -> Bool {
        switch direction {
        case .next: hasNextPage
        case .previous: currentPage > 0
        }
    }
    
    func loadPage(direction: PageDirection) {
        guard !query.isEmpty, query == debouncedQuery, !isLoading,
              canLoadPage(direction: direction) else { return }
        
        let page: Int
        switch direction {
        case .next: page = currentPage + 1
        case .previous: page = currentPage - 1
        }
        performSearch(query, page: page)
    }
    
    // MARK: - Search Results
    enum SearchContentState: Equatable {
        case loading
        case adding
        case error(AppError)
        case emptyEntries
        case emptyBookmarks
        case emptyRecent
        case results
    }
    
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
            let hasResults = !foods.isEmpty ||
            !filteredBookmarks.isEmpty || !filteredHistory.isEmpty ||
            showPagination
            return hasResults ? .results : .error(.results)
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
    
    var filteredBookmarks: [Food] {
        filteredByQuery(favoriteFoods)
    }
    
    var filteredHistory: [Food] {
        filteredByQuery(historyFoods)
    }
    
    var filteredResults: [Food] {
        let historyIds = Set(historyFoods.map { $0.searchFoodId })
        let loggedIds = loggedSearchResultIds[selectedMealType] ?? []
        return foods.filter { food in
            !isBookmarkedSearchView(food) &&
            !historyIds.contains(food.searchFoodId) &&
            !loggedIds.contains(food.searchFoodId)
        }
    }
    
    private func filteredByQuery(_ list: [Food]) -> [Food] {
        guard !debouncedQuery.isEmpty else { return list }
        let lowercased = debouncedQuery.lowercased()
        let matchedIds = matchedSearchFoodIds
        return list.filter {
            matchedIds.contains($0.id) ||
            $0.searchFoodName.lowercased().contains(lowercased)
        }
    }
    
    // MARK: - Food Added Alert
    func triggerFoodAlert(delay: Bool) {
        foodAlertTask?.cancel()
        withAnimation(.snappy(duration: 0.3)) {
            isFoodAddedAlertVisible = !delay
        }
        
        foodAlertTask = Task { @MainActor [weak self] in
            guard let self, !Task.isCancelled else { return }
            
            do {
                if delay {
                    try await Task.sleep(for: .seconds(0.3))
                    try Task.checkCancellation()
                    withAnimation(.snappy(duration: 0.3)) {
                        self.isFoodAddedAlertVisible = true
                    }
                }
                
                try await Task.sleep(for: .seconds(1.5))
                try Task.checkCancellation()
                withAnimation(.snappy(duration: 0.3)) {
                    self.isFoodAddedAlertVisible = false
                }
            } catch {
                return
            }
        }
    }
    
    // MARK: - Add Error
    private func showAddMealItemsError(_ error: Error) async {
        await MainActor.run {
            guard !Task.isCancelled else { return }
            
            isAddingLoading = false
            isSingleAddingLoading = false
            historyFoods = visibleHistory(for: selectedMealType)
            addError = error as? AppError ?? .network
            showAddErrorAlert = true
        }
    }
    
    var addErrorTitle: String {
        addError?.alertTitle ?? AppError.genericAlertTitle
    }
    
    var addErrorMessage: String {
        addError?.message ?? ""
    }
}

enum ListSegment: String, CaseIterable {
    case all = "All Entries"
    case bookmarks = "Bookmarks"
    case recent = "Recent Entries"
    
    var systemImage: String {
        switch self {
        case .all: "line.3.horizontal.decrease"
        case .bookmarks: "bookmark"
        case .recent: "clock"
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
