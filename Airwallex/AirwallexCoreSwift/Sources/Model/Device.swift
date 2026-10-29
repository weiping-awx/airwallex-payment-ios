//
//  Device.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexRisk)
import AirwallexRisk
#endif
import Foundation
import UIKit

/// Client device information. It is recommended to provide this data to increase the odds of having frictionless 3DS.
public struct Device: Codable, Equatable, Sendable {
    /// Mobile specific data.
    public struct Mobile: Codable, Equatable, Sendable {
        /// OS type.
        public let osType: String
        /// Device model.
        public let deviceModel: String
        /// OS version.
        public let osVersion: String

        public init(
            osType: String,
            deviceModel: String,
            osVersion: String
        ) {
            self.osType = osType
            self.deviceModel = deviceModel
            self.osVersion = osVersion
        }

        public static var current: Mobile {
            let device = UIDevice.current
            return Mobile(
                osType: device.systemName,
                deviceModel: device.model,
                osVersion: device.systemVersion
            )
        }
    }

    /// Device unique identifier or Advertisement unique identifier or IMEI.
    public var deviceId: String?
    /// Mobile specific data.
    public var mobile: Mobile?

    public init(deviceId: String? = nil, mobile: Mobile? = .current) {
        self.deviceId = deviceId
        self.mobile = mobile
    }

    /// Creates a `Device` instance with the current `AirwallexRisk` session ID.
    public static func withRiskSessionId() -> Device {
        Device(deviceId: Risk.sessionID?.uuidString, mobile: .current)
    }
}
