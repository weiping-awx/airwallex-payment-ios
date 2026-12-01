//
//  Optional+String.swift
//  AirwallexCore
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

package extension Optional where Wrapped == String {
    /// Returns the string when it contains at least one non-whitespace character, or `nil` when `nil`, empty, or whitespace-only.
    var nilIfEmpty: String? {
        guard let self, !self.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return self
    }
}
