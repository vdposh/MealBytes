//
//  FoodResponse.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 07/03/2025.
//

import SwiftUI

struct FoodResponse: Decodable {
    let foods: [Food]
    private let maxResults: Int
    private let totalResults: Int?
    
    init(from decoder: Decoder) throws {
        let container = try decoder
            .container(keyedBy: ContainerKeys.self)
        let foodsContainer = try container
            .nestedContainer(
                keyedBy: FoodsKeys.self,
                forKey: .foods
            )
        
        func decodeInt(forKey key: FoodsKeys) -> Int? {
            (try? foodsContainer.decode(Int.self, forKey: key))
            ?? (try? foodsContainer.decode(String.self, forKey: key))
                .flatMap(Int.init)
        }
        
        if let pageSize = decodeInt(forKey: .maxResults), pageSize > 0 {
            maxResults = pageSize
        } else {
            maxResults = 20
        }
        totalResults = decodeInt(forKey: .totalResults)
        
        if let array = try? foodsContainer.decode(
            [Food].self,
            forKey: .food
        ) {
            self.foods = array
        }
        else if let single = try? foodsContainer.decode(
            Food.self,
            forKey: .food
        ) {
            self.foods = [single]
        }
        else {
            self.foods = []
        }
    }
    
    func hasNextPage(after page: Int) -> Bool {
        guard let totalResults else { return foods.count >= maxResults }
        return totalResults > 0 && page < (totalResults - 1) / maxResults
    }
    
    private enum ContainerKeys: String, CodingKey {
        case foods
    }
    
    private enum FoodsKeys: String, CodingKey {
        case food
        case maxResults = "max_results"
        case totalResults = "total_results"
    }
}
