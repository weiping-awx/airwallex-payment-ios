//
//  Strings.swift
//  Airwallex
//
//  Created by Weiping Li on 2024/12/25.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
import Foundation

package extension String {
    func filterIllegalCharacters(in set: CharacterSet) -> String {
        components(separatedBy: set).joined()
    }
    
    static func flagEmoji(countryCode: String) -> String {
        String(String.UnicodeScalarView(
            countryCode.unicodeScalars.compactMap { UnicodeScalar(127397 + $0.value) }
        ))
    }
    var isValidEmail: Bool {
        let emailRegex = "[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,63}"
        let emailTest = NSPredicate(format: "SELF MATCHES %@", emailRegex)
        return emailTest.evaluate(with: self)
    }
    
    var isValidE164PhoneNumber: Bool {
        let e164Regex = #"^\+?[1-9]\d{1,14}$"#
        return NSPredicate(format: "SELF MATCHES %@", e164Regex).evaluate(with: self)
    }
    
    var isValidCountryCode: Bool {
        NSLocale.isoCountryCodes.contains(self)
    }
    
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    func payloadOfJWT() throws(AirwallexError) -> [String: Any] {
        // JWT format: header.payload.signature
        let components = self.components(separatedBy: ".")

        guard components.count >= 2 else {
            throw AirwallexError(
                code: .decodingError,
                message: "The JWT is not in a valid format."
            )
        }

        // Get the payload (second part)
        let payload = components[1]

        // Base64Url decode the payload
        var base64 = payload
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")

        // Add padding if needed
        let paddingLength = 4 - (base64.count % 4)
        if paddingLength < 4 {
            base64 += String(repeating: "=", count: paddingLength)
        }

        // Decode base64
        guard let data = Data(base64Encoded: base64) else {
            throw AirwallexError(
                code: .decodingError,
                message: "The JWT contains invalid base64."
            )
        }

        // Parse JSON
        let jsonObject: Any
        do {
            jsonObject = try JSONSerialization.jsonObject(with: data, options: [])
        } catch {
            throw AirwallexError(
                code: .decodingError,
                message: "The JWT payload contains invalid JSON.",
                underlyingError: error
            )
        }
        guard let json = jsonObject as? [String: Any] else {
            throw AirwallexError(
                code: .decodingError,
                message: "The JWT payload contains invalid JSON."
            )
        }
        return json
    }
}
