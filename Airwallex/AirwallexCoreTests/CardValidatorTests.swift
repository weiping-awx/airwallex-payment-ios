//
//  CardValidatorTests.swift
//  AirwallexCoreTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

@testable import AirwallexCore
import Foundation
import Testing

@Suite
struct CardValidatorTests {
    // MARK: - CardBrand Open Enum

    @Test func cardBrandAllAvailableOrder() {
        #expect(
            CardBrand.allAvailable == [
                .visa,
                .mastercard,
                .amex,
                .JCB,
                .dinersClub,
                .discover,
                .unionPay,
                .maestro
            ]
        )
    }

    @Test func cardBrandRawValuesAndAliases() {
        #expect(CardBrand.visa.rawValue == "visa")
        #expect(CardBrand.amex.rawValue == "amex")
        #expect(CardBrand.mastercard.rawValue == "mastercard")
        #expect(CardBrand.discover.rawValue == "discover")
        #expect(CardBrand.JCB.rawValue == "jcb")
        #expect(CardBrand.dinersClub.rawValue == "diners")
        #expect(CardBrand.unionPay.rawValue == "unionpay")
        #expect(CardBrand.maestro.rawValue == "maestro")
        #expect(CardBrand(rawValue: "cartes_bancaires").rawValue == "cartes_bancaires")

        #expect(CardBrand(rawValue: "VISA") == .visa)
        #expect(CardBrand(rawValue: "amex") == .amex)
        #expect(CardBrand(rawValue: "american express") == .amex)
        #expect(CardBrand(rawValue: "American Express") == .amex)
        #expect(CardBrand(rawValue: "Mastercard") == .mastercard)
        #expect(CardBrand(rawValue: "Discover") == .discover)
        #expect(CardBrand(rawValue: "JCB") == .JCB)
        #expect(CardBrand(rawValue: "diners") == .dinersClub)
        #expect(CardBrand(rawValue: "diner") == .dinersClub)
        #expect(CardBrand(rawValue: "Diners Club") == .dinersClub)
        #expect(CardBrand(rawValue: "diners club international") == .dinersClub)
        #expect(CardBrand(rawValue: "unionpay") == .unionPay)
        #expect(CardBrand(rawValue: "Union Pay") == .unionPay)
        #expect(CardBrand(rawValue: "Maestro") == .maestro)
        #expect(CardBrand(rawValue: "CustomScheme").rawValue == "CustomScheme")
        #expect(CardBrand(rawValue: "").rawValue == "")
    }

    @Test func cardBrandCodableRoundTrip() throws {
        let json = Data(#"["visa","American Express","diners club international","union pay","future_brand"]"#.utf8)
        let decoded = try JSONDecoder().decode([CardBrand].self, from: json)
        #expect(decoded == [.visa, .amex, .dinersClub, .unionPay, CardBrand(rawValue: "future_brand")])

        let encoded = try JSONEncoder().encode(decoded)
        let redecoded = try JSONDecoder().decode([String].self, from: encoded)
        #expect(redecoded == ["visa", "amex", "diners", "unionpay", "future_brand"])
    }

    // MARK: - Brand Detection

    @Test func brandForCardNumber() {
        #expect(CardValidator.brand(forCardNumber: "4242424242424242") == .visa)
        #expect(CardValidator.brand(forCardNumber: "4012000300001003") == .visa)
        #expect(CardValidator.brand(forCardNumber: "5353") == .mastercard)
        #expect(CardValidator.brand(forCardNumber: "378282246310005") == .amex)
        #expect(CardValidator.brand(forCardNumber: "348282246310005") == .amex)
        #expect(CardValidator.brand(forCardNumber: "6011111111111117") == .discover)
        #expect(CardValidator.brand(forCardNumber: "6011016011016011") == .discover)
        #expect(CardValidator.brand(forCardNumber: "3056930009020004") == .dinersClub)
        #expect(CardValidator.brand(forCardNumber: "36438936438936") == .dinersClub)
        #expect(CardValidator.brand(forCardNumber: "3566002020360505") == .JCB)
        #expect(CardValidator.brand(forCardNumber: "3569599999097585") == .JCB)
        #expect(CardValidator.brand(forCardNumber: "6200000000000005") == .unionPay)
        #expect(CardValidator.brand(forCardNumber: "6228480088888888888") == .unionPay)
    }

    @Test func brandForCardNumberMaestro() {
        #expect(CardValidator.brand(forCardNumber: "6300000000000000") == .maestro)
        #expect(CardValidator.brand(forCardNumber: "4936980000000000") == .maestro)
        // Prefixes previously claimed by Mastercard now resolve to Maestro
        #expect(CardValidator.brand(forCardNumber: "5000000000000000") == .maestro)
        #expect(CardValidator.brand(forCardNumber: "5600000000000000") == .maestro)
        #expect(CardValidator.brand(forCardNumber: "5900000000000000") == .maestro)
        #expect(CardValidator.brand(forCardNumber: "6700000000000000") == .maestro)
        // Mastercard retains the non-overlapping range
        #expect(CardValidator.brand(forCardNumber: "5100000000000000") == .mastercard)
        #expect(CardValidator.brand(forCardNumber: "5500000000000000") == .mastercard)
    }

    @Test func mostSpecificCardBrandForNumber() {
        #expect(CardValidator.brand(forCardNumber: "499") == .visa)
        #expect(CardValidator.brand(forCardNumber: "49") == .visa)
        #expect(CardValidator.brand(forCardNumber: "493698") == .maestro)
        #expect(CardValidator.brand(forCardNumber: "") == CardBrand(rawValue: ""))
        #expect(CardValidator.brand(forCardNumber: "0000000000000000") == CardBrand(rawValue: ""))
    }

    // MARK: - Card Length Validation

    @Test func isValidCardLengthBasic() {
        #expect(CardValidator.isValidCardLength("4242424242424242"))
        #expect(!CardValidator.isValidCardLength("424242424242424"))
        #expect(!CardValidator.isValidCardLength("0000000000000000"))
        #expect(!CardValidator.isValidCardLength(""))
    }

    @Test func isValidCardLengthUnionPay() {
        let validNumbers = [
            "6262626262626262",
            "62626262626262620",
            "626262626262626200",
            "6262626262626262000"
        ]
        for cardNumber in validNumbers {
            #expect(CardValidator.brand(forCardNumber: cardNumber) == .unionPay)
            #expect(CardValidator.isValidCardLength(cardNumber))
        }

        let invalidNumbers = [
            "626262626262626",
            "62626262626262620001"
        ]
        for cardNumber in invalidNumbers {
            #expect(CardValidator.brand(forCardNumber: cardNumber) == .unionPay)
            #expect(!CardValidator.isValidCardLength(cardNumber))
        }
    }

    @Test func isValidCardLengthAmex() {
        let validNumbers = [
            "340011112222333",
            "370011112222333"
        ]
        for cardNumber in validNumbers {
            #expect(CardValidator.brand(forCardNumber: cardNumber) == .amex)
            #expect(CardValidator.isValidCardLength(cardNumber))
        }

        let invalidNumbers = [
            "34001111222233",
            "3400111122223333"
        ]
        for cardNumber in invalidNumbers {
            #expect(CardValidator.brand(forCardNumber: cardNumber) == .amex)
            #expect(!CardValidator.isValidCardLength(cardNumber))
        }
    }

    @Test func isValidCardLengthDinersClub() {
        let validNumbers = [
            "30001111222233",
            "3000111122223333",
            "3000111122223333444",

            "36001111222233",
            "3600111122223333",
            "3600111122223333444",

            "38001111222233",
            "3800111122223333",
            "3800111122223333444"
        ]
        for cardNumber in validNumbers {
            #expect(CardValidator.brand(forCardNumber: cardNumber) == .dinersClub)
            #expect(CardValidator.isValidCardLength(cardNumber))
        }

        let invalidNumbers = [
            "3000111122223",
            "300011112222333",
            "30001111222233334",
            "300011112222333344",
            "30001111222233334444",

            "3600111122223",
            "360011112222333",
            "36001111222233334",
            "360011112222333344",
            "36001111222233334444",

            "3900111122223",
            "390011112222333",
            "39001111222233334",
            "390011112222333344",
            "39001111222233334444"
        ]
        for cardNumber in invalidNumbers {
            #expect(CardValidator.brand(forCardNumber: cardNumber) == .dinersClub)
            #expect(!CardValidator.isValidCardLength(cardNumber))
        }
    }

    @Test func isValidCardLengthDiscover() {
        let validNumbers = [
            "6011111122223333",
            "6011111122223333444",

            "6440111122223333",
            "6440111122223333444"
        ]
        for cardNumber in validNumbers {
            #expect(CardValidator.brand(forCardNumber: cardNumber) == .discover)
            #expect(CardValidator.isValidCardLength(cardNumber))
        }

        let invalidNumbers = [
            "601111112222333",
            "60111111222233334",
            "601111112222333344",
            "60111111222233334444",

            "644011112222333",
            "64401111222233334",
            "644011112222333344",
            "64401111222233334444"
        ]
        for cardNumber in invalidNumbers {
            #expect(CardValidator.brand(forCardNumber: cardNumber) == .discover)
            #expect(!CardValidator.isValidCardLength(cardNumber))
        }
    }

    @Test func isValidCardLengthJCB() {
        let validNumbers = [
            "3528111122223333"
        ]
        for cardNumber in validNumbers {
            #expect(CardValidator.brand(forCardNumber: cardNumber) == .JCB)
            #expect(CardValidator.isValidCardLength(cardNumber))
        }

        let invalidNumbers = [
            "352811112222333",
            "35281111222233334"
        ]
        for cardNumber in invalidNumbers {
            #expect(CardValidator.brand(forCardNumber: cardNumber) == .JCB)
            #expect(!CardValidator.isValidCardLength(cardNumber))
        }
    }

    @Test func isValidCardLengthMastercard() {
        let validNumbers = [
            "5100111122223333",
            "5500111122223333",
            "2200111122223333"
        ]
        for cardNumber in validNumbers {
            #expect(CardValidator.brand(forCardNumber: cardNumber) == .mastercard)
            #expect(CardValidator.isValidCardLength(cardNumber))
        }

        let invalidNumbers = [
            "510011112222333",
            "51001111222233334",
            "220011112222333",
            "22001111222233334",
            "550011112222333",
            "55001111222233334"
        ]
        for cardNumber in invalidNumbers {
            #expect(CardValidator.brand(forCardNumber: cardNumber) == .mastercard)
            #expect(!CardValidator.isValidCardLength(cardNumber))
        }
    }

    @Test func isValidCardLengthVisa() {
        let validNumbers = [
            "4000111122223333",
            "4929711122223333",
            "4136001122223",
            "4445091122223",
            "4445501122223",
            "4506031122223",
            "4506171122223",
            "4506281122223",
            "4506361122223",
            "4506401122223",
            "4506621122223",
            "4631001122223",
            "4761421122223",
            "4761431122223",
            "4929011122223",
            "4929201122223",
            "4929231122223",
            "4929281122223",
            "4929371122223",
            "4929391122223",
            "4929601122223"
        ]
        for cardNumber in validNumbers {
            #expect(CardValidator.brand(forCardNumber: cardNumber) == .visa)
            #expect(CardValidator.isValidCardLength(cardNumber))
        }

        let invalidNumbers = [
            "400011112222333",
            "49297111222233334",
            "4111111122223",

            "413600112222",
            "444509112222",
            "444550112222",
            "450603112222",
            "450617112222",
            "450628112222",
            "450636112222",
            "450640112222",
            "450662112222",
            "463100112222",
            "476142112222",
            "476143112222",
            "492901112222",
            "492920112222",
            "492923112222",
            "492928112222",
            "492937112222",
            "492939112222",
            "492960112222",

            "41360011222233",
            "44450911222233",
            "44455011222233",
            "45060311222233",
            "45061711222233",
            "45062811222233",
            "45063611222233",
            "45064011222233",
            "45066211222233",
            "46310011222233",
            "47614211222233",
            "47614311222233",
            "49290111222233",
            "49292011222233",
            "49292311222233",
            "49292811222233",
            "49293711222233",
            "49293911222233",
            "49296011222233"
        ]
        for cardNumber in invalidNumbers {
            #expect(CardValidator.brand(forCardNumber: cardNumber) == .visa)
            #expect(!CardValidator.isValidCardLength(cardNumber))
        }
    }

    @Test func isValidCardLengthMaestro() {
        let validNumbers = [
            "630000000000",
            "6300000000000",
            "6300000000000000",
            "6300000000000000000"
        ]
        for cardNumber in validNumbers {
            #expect(CardValidator.brand(forCardNumber: cardNumber) == .maestro)
            #expect(CardValidator.isValidCardLength(cardNumber))
        }

        let invalidNumbers = [
            "63000000000",
            "63000000000000000000"
        ]
        for cardNumber in invalidNumbers {
            #expect(CardValidator.brand(forCardNumber: cardNumber) == .maestro)
            #expect(!CardValidator.isValidCardLength(cardNumber))
        }
    }

    // MARK: - Formatting, CVC Length, Max Length, and Possible Brands

    @Test func maxLengthForCardNumber() {
        #expect(CardValidator.maxLength(forCardNumber: "3569") == 16)
        #expect(CardValidator.maxLength(forCardNumber: "622848") == 19)
        #expect(CardValidator.maxLength(forCardNumber: "6011") == 19)
        #expect(CardValidator.maxLength(forCardNumber: "3643") == 19)
        #expect(CardValidator.maxLength(forCardNumber: "") == 19)
        #expect(CardValidator.maxLength(forCardNumber: "0000") == 16)
    }

    @Test func cvcLengthForBrand() {
        #expect(CardValidator.cvcLength(for: .amex) == 4)
        #expect(CardValidator.cvcLength(for: .mastercard) == 3)
        #expect(CardValidator.cvcLength(for: .visa) == 3)
        #expect(CardValidator.cvcLength(for: CardBrand(rawValue: "")) == 3)
    }

    @Test func cardNumberFormatForBrand() {
        #expect(CardValidator.cardNumberFormat(for: .amex) == [4, 6, 5])
        #expect(CardValidator.cardNumberFormat(for: .dinersClub) == [4, 6, 9])
        #expect(CardValidator.cardNumberFormat(for: .visa) == [4, 4, 4])
        #expect(CardValidator.cardNumberFormat(for: .mastercard) == [4, 4, 4])
        #expect(CardValidator.cardNumberFormat(for: CardBrand(rawValue: "")) == [4, 4, 4])
    }

    @Test func possibleBrandsForCardNumber() {
        var candidates = CardValidator.possibleBrands(forCardNumber: "6")
        #expect(candidates == [.discover, .unionPay, .maestro])

        candidates = CardValidator.possibleBrands(forCardNumber: "60")
        #expect(candidates == [.discover, .maestro])

        candidates = CardValidator.possibleBrands(forCardNumber: "")
        #expect(candidates.count == 8)

        candidates = CardValidator.possibleBrands(forCardNumber: nil)
        #expect(candidates.count == 8)

        candidates = CardValidator.possibleBrands(forCardNumber: "0000")
        #expect(candidates.isEmpty)
    }
}
