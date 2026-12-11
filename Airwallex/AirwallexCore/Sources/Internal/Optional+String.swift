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

    /// Trims surrounding whitespace, uppercases, and returns the ISO 3166-1 alpha-2 country code
    /// when recognized by `NSLocale.isoCountryCodes`, or `nil` otherwise.
    var normalizedCountryCode: String? {
        guard let self else { return nil }
        let normalized = self.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard NSLocale.isoCountryCodes.contains(normalized) else { return nil }
        return normalized
    }
}
