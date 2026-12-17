//
//  SDKLogger.swift
//  AirwallexCore
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation
import os

/// Console and local-file diagnostics for the SDK.
///
/// Console logs are always written. The local file is written only when `PaymentContext.isLocalLogFileEnabled` is on.
package enum SDKLogger {
    static let logDateKey = "AirwallexSDK_last_log_date"
    static let logRetention: TimeInterval = 60 * 60 * 24 * 7

    private static let shared = Instance()

    package static func debug(
        _ message: String? = nil,
        file: String = #fileID,
        function: String = #function,
        line: Int = #line
    ) {
        shared.debug(message, file: file, function: function, line: line)
    }

    package static func info(
        _ message: String? = nil,
        file: String = #fileID,
        function: String = #function,
        line: Int = #line
    ) {
        shared.info(message, file: file, function: function, line: line)
    }

    package static func error(
        _ message: String? = nil,
        file: String = #fileID,
        function: String = #function,
        line: Int = #line
    ) {
        shared.error(message, file: file, function: function, line: line)
    }

    package static func error(_ error: AirwallexError) {
        shared.error(error)
    }

    static func shouldReplaceLogFile(fileExists: Bool, lastLogDate: TimeInterval, now: Date) -> Bool {
        guard fileExists else { return true }
        return now.timeIntervalSince1970 - lastLogDate >= logRetention
    }

    private enum Level {
        case debug
        case info
        case error
    }

    struct Instance {
        private static let console = os.Logger(subsystem: "com.airwallex.payment.sdk", category: "general")
        private static let timestampFormat = "yyyy-MM-dd HH:mm:ss.SSSZ"

        let directoryProvider: () -> URL?
        let userDefaults: UserDefaults
        let isLocalLogFileEnabled: () -> Bool
        private let dateFormatter: DateFormatter
        private let fileQueue = DispatchQueue(label: "com.airwallex.payment.sdk.logger")

        init(
            directoryProvider: @escaping () -> URL? = {
                FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            },
            userDefaults: UserDefaults = .standard,
            isLocalLogFileEnabled: @escaping () -> Bool = { PaymentContext.isLocalLogFileEnabled }
        ) {
            self.directoryProvider = directoryProvider
            self.userDefaults = userDefaults
            self.isLocalLogFileEnabled = isLocalLogFileEnabled
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = Self.timestampFormat
            self.dateFormatter = formatter
        }

        func debug(
            _ message: String? = nil,
            file: String = #fileID,
            function: String = #function,
            line: Int = #line
        ) {
            log(.debug, message, file: file, function: function, line: line)
        }

        func info(
            _ message: String? = nil,
            file: String = #fileID,
            function: String = #function,
            line: Int = #line
        ) {
            log(.info, message, file: file, function: function, line: line)
        }

        func error(
            _ message: String? = nil,
            file: String = #fileID,
            function: String = #function,
            line: Int = #line
        ) {
            log(.error, message, file: file, function: function, line: line)
        }

        func error(_ error: AirwallexError) {
            var parts = ["code=\(error.code.rawValue), message=\(error.message)"]
            if let apiDetails = error.apiDetails {
                if !apiDetails.requestName.isEmpty {
                    parts.append("request=\(apiDetails.requestName)")
                }
                parts.append("status=\(apiDetails.statusCode)")
                if let apiCode = apiDetails.code, !apiCode.isEmpty {
                    parts.append("apiCode=\(apiCode)")
                }
                if let requestId = apiDetails.requestId, !requestId.isEmpty {
                    parts.append("requestId=\(requestId)")
                }
                if let traceId = apiDetails.traceId, !traceId.isEmpty {
                    parts.append("traceId=\(traceId)")
                }
            }
            for (key, value) in error.additionalInfo.sorted(by: { $0.key.rawValue < $1.key.rawValue }) where !value.isEmpty {
                parts.append("\(key.rawValue)=\(value)")
            }
            if let underlyingError = error.underlyingError {
                parts.append("underlyingError=\(SDKLogger.sanitizedDescription(for: underlyingError))")
            }
            log(.error, parts.joined(separator: ", "), file: error.file, function: error.function, line: error.line)
        }

        private func log(
            _ level: Level,
            _ message: String?,
            file: String,
            function: String,
            line: Int
        ) {
            let text = formattedMessage(message, file: file, function: function, line: line)
            writeToConsole(level, text)
            guard isLocalLogFileEnabled() else { return }
            fileQueue.sync {
                guard isLocalLogFileEnabled() else { return }
                writeToFile(text)
            }
        }

        private func formattedMessage(
            _ message: String?,
            file: String,
            function: String,
            line: Int
        ) -> String {
            let location = "\(URL(fileURLWithPath: file).lastPathComponent):\(line) \(function)"
            if let message, !message.isEmpty {
                return "Airwallex -> \(location)\n\(message)"
            } else {
                return "Airwallex -> \(location) called"
            }
        }

        private func writeToConsole(_ level: Level, _ text: String) {
            switch level {
            case .debug:
                Self.console.debug("\(text, privacy: .auto)")
            case .info:
                Self.console.info("\(text, privacy: .auto)")
            case .error:
                Self.console.error("\(text, privacy: .auto)")
            }
        }

        private func logFileURL() -> URL? {
            directoryProvider()?.appendingPathComponent("AirwallexSDK.log")
        }

        private func writeToFile(_ text: String) {
            guard let fileURL = logFileURL() else { return }
            do {
                try FileManager.default.createDirectory(
                    at: fileURL.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                let now = Date()
                let exists = FileManager.default.fileExists(atPath: fileURL.path)
                let lastLogDate = userDefaults.double(forKey: SDKLogger.logDateKey)
                let timestamp = dateFormatter.string(from: now)
                let entry = Data("[\(timestamp)] \(text)\n".utf8)
                if SDKLogger.shouldReplaceLogFile(fileExists: exists, lastLogDate: lastLogDate, now: now) {
                    if exists {
                        try FileManager.default.removeItem(at: fileURL)
                    }
                    try entry.write(to: fileURL)
                    userDefaults.set(now.timeIntervalSince1970, forKey: SDKLogger.logDateKey)
                } else {
                    let handle = try FileHandle(forWritingTo: fileURL)
                    defer { try? handle.close() }
                    try handle.seekToEnd()
                    try handle.write(contentsOf: entry)
                }
            } catch {
            }
        }
    }

    package static func sanitizedDescription(for error: any Error) -> String {
        switch error {
        case let decodingError as DecodingError:
            switch decodingError {
            case .typeMismatch(let type, let context):
                return "DecodingError.typeMismatch(\(type), path=\(formattedCodingPath(context.codingPath)))"
            case .valueNotFound(let type, let context):
                return "DecodingError.valueNotFound(\(type), path=\(formattedCodingPath(context.codingPath)))"
            case .keyNotFound(let key, let context):
                return "DecodingError.keyNotFound(\(key.stringValue), path=\(formattedCodingPath(context.codingPath)))"
            case .dataCorrupted(let context):
                return "DecodingError.dataCorrupted(path=\(formattedCodingPath(context.codingPath)))"
            @unknown default:
                return "DecodingError.unknown"
            }
        case let encodingError as EncodingError:
            switch encodingError {
            case .invalidValue(_, let context):
                return "EncodingError.invalidValue(path=\(formattedCodingPath(context.codingPath)))"
            @unknown default:
                return "EncodingError.unknown"
            }
        case let airwallexError as AirwallexError:
            return "AirwallexError(\(airwallexError.code.rawValue))"
        default:
            let nsError = error as NSError
            return "\(nsError.domain)(\(nsError.code))"
        }
    }

    private static func formattedCodingPath(_ codingPath: [CodingKey]) -> String {
        guard !codingPath.isEmpty else { return "<root>" }
        return codingPath.map { key in
            if let index = key.intValue {
                return "[\(index)]"
            }
            return key.stringValue
        }.joined(separator: ".")
    }
}
