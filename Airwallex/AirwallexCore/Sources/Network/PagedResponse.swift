//
//  PagedResponse.swift
//  AirwallexCore
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// One page from a list API. `has_more` and `items` are optional in the payload.
public struct PagedResponse<Item: Decodable & Equatable>: Decodable, Equatable {
    /// Whether another page is available.
    public let hasMore: Bool
    /// Values on this page.
    public let items: [Item]

    public init(hasMore: Bool = false, items: [Item] = []) {
        self.hasMore = hasMore
        self.items = items
    }

    private enum CodingKeys: String, CodingKey {
        case hasMore
        case items
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            hasMore: try container.decodeIfPresent(Bool.self, forKey: .hasMore) ?? false,
            items: try container.decodeIfPresent([Item].self, forKey: .items) ?? []
        )
    }
}

extension PagedResponse: Sendable where Item: Sendable {}
