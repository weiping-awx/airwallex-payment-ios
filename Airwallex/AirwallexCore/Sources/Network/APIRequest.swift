//
//  APIRequest.swift
//  AirwallexCore
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

package enum HTTPMethod: String {
    case get = "GET"
    case post = "POST"
}

/// Implemented by requests that carry an idempotency `requestId` in their payload.
package protocol IdentifiableRequest {
    var requestId: String { get }
}

/// Base type for payment and checkout requests sent by `APIClient`.
public class APIRequest {
    /// API version sent as `x-api-version`.
    package static let apiVersion = "2026-08-21"

    package var path: String {
        preconditionFailure("path required")
    }

    package var method: HTTPMethod { .get }

    package var credential: APICredential { .clientSecret }

    package var baseURL: APIBaseURL { .payment }

    package var headers: [String: String] {
        [
            "Content-Type": "application/json",
            "x-api-version": Self.apiVersion,
            "User-Agent": "Airwallex-iOS-SDK",
            // wpdebug
            "baggage": "ahoy=ace-1029"
        ]
    }

    /// Query value for GET, or JSON body for POST. Nil sends neither.
    package var payload: (any Encodable)? { nil }

    package var keyEncodingStrategy: JSONEncoder.KeyEncodingStrategy { .useDefaultKeys }

    package var keyDecodingStrategy: JSONDecoder.KeyDecodingStrategy { .useDefaultKeys }

    /// Analytics name derived from the request type.
    /// `GetPaymentConsentsRequest` becomes `get_payment_consents`.
    package var eventName: String {
        let typeName = String(describing: type(of: self))
        let stripped = typeName.hasSuffix("Request")
            ? String(typeName.dropLast("Request".count))
            : typeName
        var result = ""
        for (index, character) in stripped.enumerated() {
            if character.isUppercase, index > 0 {
                result.append("_")
            }
            result.append(character.lowercased())
        }
        return result
    }

    public init() {}
}

extension APIRequest {
    package func queryItems() throws(AirwallexError) -> [URLQueryItem]? {
        guard let data = try encodedData() else { return nil }
        let object: Any
        do {
            object = try JSONSerialization.jsonObject(with: data)
        } catch {
            throw encodingError("Failed to parse encoded query payload.", underlyingError: error)
        }
        guard let dictionary = object as? [String: Any] else {
            throw encodingError("Request query payload must be a JSON object.")
        }
        var items: [URLQueryItem] = []
        for (key, value) in dictionary {
            if value is NSNull {
                continue
            }
            items.append(URLQueryItem(name: key, value: try queryItemValue(value)))
        }
        return items
    }

    package func encodedData() throws(AirwallexError) -> Data? {
        guard let payload else { return nil }
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = keyEncodingStrategy
        do {
            return try encoder.encode(payload)
        } catch {
            throw encodingError(error.localizedDescription, underlyingError: error)
        }
    }

    private func queryItemValue(_ value: Any) throws(AirwallexError) -> String {
        if let string = value as? String {
            return string
        }
        if let number = value as? NSNumber {
            if CFGetTypeID(number) == CFBooleanGetTypeID() {
                return number.boolValue ? "true" : "false"
            }
            return number.stringValue
        }
        throw encodingError("Request query payload must contain only strings, numbers, and booleans.")
    }

    private func encodingError(
        _ message: String,
        underlyingError: (any Error)? = nil,
        file: String = #fileID,
        function: String = #function,
        line: Int = #line
    ) -> AirwallexError {
        AirwallexError(
            code: .encodingError,
            message: message,
            additionalInfo: [.request: eventName],
            underlyingError: underlyingError,
            file: file,
            function: function,
            line: line
        )
    }
}
