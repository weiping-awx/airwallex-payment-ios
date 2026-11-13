//
//  APIErrorResponse.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
import Foundation

/// Error body returned by the payment API.
public struct APIErrorResponse: Decodable, Equatable {
    /// Error message. Nil when the payload omits it.
    public let message: String?

    /// Error code. Nil when the payload omits it.
    public let code: String?

    public init(message: String? = nil, code: String? = nil) {
        self.message = message
        self.code = code
    }

    /// Error thrown to callers when the API rejects a request.
    public var error: NSError {
        var userInfo: [String: Any] = [:]
        if let message, !message.isEmpty {
            userInfo[NSLocalizedDescriptionKey] = message
        }
        if let code, !code.isEmpty {
            userInfo[NSLocalizedFailureReasonErrorKey] = code
        }
        return NSError(
            domain: AWXSDKErrorDomain,
            code: AWXSDKErrorCode.internalError.rawValue,
            userInfo: userInfo
        )
    }
}
