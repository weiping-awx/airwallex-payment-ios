//
//  Bundle+Extensions.swift
//  PaymentTests
//
//  Created by Weiping Li on 2025/3/26.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Foundation

private class BundleProvider {
    static let bundle = Bundle(for: BundleProvider.self)
}

extension Bundle {
    static func dataOfFile(_ file: String, withExtension: String? = "json") -> Data? {
        guard let file = BundleProvider.bundle.url(forResource: file, withExtension: withExtension),
              let data = try? Data(contentsOf: file) else {
            return nil
        }
        return data
    }
}
