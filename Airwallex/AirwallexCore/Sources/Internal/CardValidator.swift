//
//  CardValidator.swift
//  AirwallexCore
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

package enum CardValidator {
    private struct BrandRule {
        let rangeStart: String
        let rangeEnd: String
        let lengths: [Int]
        let type: CardBrand

        func matchesPrefix(_ number: String) -> Bool {
            guard !number.isEmpty else { return true }

            let lowLength = min(number.count, rangeStart.count)
            let highLength = min(number.count, rangeEnd.count)
            guard let lowNumber = Int(number.prefix(lowLength)),
                  let lowBound = Int(rangeStart.prefix(lowLength)),
                  let highNumber = Int(number.prefix(highLength)),
                  let highBound = Int(rangeEnd.prefix(highLength)) else {
                return false
            }
            return lowNumber >= lowBound && highNumber <= highBound
        }
    }

    private static let defaultMaxLength = 16
    private static let maestroLengths = Array(12...19)
    private static let maestroPrefixes = ["493698", "50", "56", "57", "58", "59", "63", "67", "6"]
    private static let visa13DigitPrefixes = [
        "413600",
        "444509",
        "444550",
        "450603",
        "450617",
        "450628",
        "450636",
        "450640",
        "450662",
        "463100",
        "476142",
        "476143",
        "492901",
        "492920",
        "492923",
        "492928",
        "492937",
        "492939",
        "492960"
    ]

    private static let rules: [BrandRule] = {
        var result: [BrandRule] = [
            // American Express
            BrandRule(rangeStart: "34", rangeEnd: "34", lengths: [15], type: .amex),
            BrandRule(rangeStart: "37", rangeEnd: "37", lengths: [15], type: .amex),

            // Diners Club
            BrandRule(rangeStart: "300", rangeEnd: "305", lengths: [14, 16, 19], type: .dinersClub),
            BrandRule(rangeStart: "36", rangeEnd: "36", lengths: [14, 16, 19], type: .dinersClub),
            BrandRule(rangeStart: "38", rangeEnd: "39", lengths: [14, 16, 19], type: .dinersClub),

            // Discover
            BrandRule(rangeStart: "6011", rangeEnd: "6011", lengths: [16, 19], type: .discover),
            BrandRule(rangeStart: "644", rangeEnd: "65", lengths: [16, 19], type: .discover),

            // JCB
            BrandRule(rangeStart: "3528", rangeEnd: "3589", lengths: [16], type: .JCB),

            // Mastercard
            BrandRule(rangeStart: "51", rangeEnd: "55", lengths: [16], type: .mastercard),
            BrandRule(rangeStart: "22", rangeEnd: "27", lengths: [16], type: .mastercard),

            // UnionPay
            BrandRule(rangeStart: "62", rangeEnd: "62", lengths: [16, 17, 18, 19], type: .unionPay),

            // Visa
            BrandRule(rangeStart: "40", rangeEnd: "49", lengths: [16], type: .visa)
        ]

        result.append(contentsOf: visa13DigitPrefixes.map { prefix in
            BrandRule(rangeStart: prefix, rangeEnd: prefix, lengths: [13], type: .visa)
        })

        result.append(contentsOf: maestroPrefixes.map { prefix in
            BrandRule(rangeStart: prefix, rangeEnd: prefix, lengths: maestroLengths, type: .maestro)
        })

        return result
    }()

    private static func matchedRule(forCardNumber cardNumber: String) -> BrandRule? {
        guard !cardNumber.isEmpty else { return nil }
        var result: BrandRule?
        for rule in rules {
            let currentPrefixLength = result?.rangeStart.count ?? 0
            if rule.rangeStart.count > currentPrefixLength && rule.matchesPrefix(cardNumber) {
                result = rule
            }
        }
        return result
    }

    package static func brand(forCardNumber cardNumber: String) -> CardBrand {
        matchedRule(forCardNumber: cardNumber)?.type ?? CardBrand(rawValue: "")
    }

    package static func maxLength(forCardNumber cardNumber: String) -> Int {
        rules
            .filter { $0.matchesPrefix(cardNumber) }
            .compactMap { $0.lengths.max() }
            .max() ?? defaultMaxLength
    }

    package static func isValidCardLength(_ cardNumber: String) -> Bool {
        guard let rule = matchedRule(forCardNumber: cardNumber) else {
            return false
        }
        if rule.lengths.contains(cardNumber.count) {
            return true
        }
        return rules.contains { candidate in
            candidate.type == rule.type
                && candidate.matchesPrefix(cardNumber)
                && candidate.lengths.contains(cardNumber.count)
        }
    }

    package static func possibleBrands(forCardNumber cardNumber: String?) -> [CardBrand] {
        let number = cardNumber ?? ""
        var results = [CardBrand]()
        for rule in rules where rule.matchesPrefix(number) && !results.contains(rule.type) {
            results.append(rule.type)
        }
        return results
    }

    package static func cardNumberFormat(for brand: CardBrand) -> [Int] {
        switch brand {
        case .amex:
            return [4, 6, 5]
        case .dinersClub:
            return [4, 6, 9]
        default:
            return [4, 4, 4]
        }
    }

    package static func cvcLength(for brand: CardBrand) -> Int {
        switch brand {
        case .amex:
            return 4
        default:
            return 3
        }
    }
}
