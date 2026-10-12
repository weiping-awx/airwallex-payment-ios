//
//  SDKLogger.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
import Foundation
import os

/// Console and local-file diagnostics for the SDK.
///
/// `Airwallex.disableAnalytics()` skips every level before either destination.
/// The local file is written only when `Airwallex.enableLocalLogFile()` is on.
package enum SDKLogger {
    static let logDateKey = "AirwallexSDK_last_log_date"
    static let logRetention: TimeInterval = 60 * 60 * 24 * 7

    /// Tests point this at a temporary directory. Production uses Documents.
    static var logDirectoryOverride: URL?

    private static let console = os.Logger(subsystem: "com.airwallex.payment.sdk", category: "general")
    private static let fileQueue = DispatchQueue(label: "com.airwallex.payment.sdk.logger")

    package static func debug(
        _ message: String? = nil,
        file: String = #file,
        function: String = #function,
        line: Int = #line
    ) {
        log(.debug, message, file: file, function: function, line: line)
    }

    package static func info(
        _ message: String? = nil,
        file: String = #file,
        function: String = #function,
        line: Int = #line
    ) {
        log(.info, message, file: file, function: function, line: line)
    }

    package static func error(
        _ message: String? = nil,
        file: String = #file,
        function: String = #function,
        line: Int = #line
    ) {
        log(.error, message, file: file, function: function, line: line)
    }

    static func shouldReplaceLogFile(fileExists: Bool, lastLogDate: TimeInterval, now: Date) -> Bool {
        guard fileExists else { return true }
        return now.timeIntervalSince1970 - lastLogDate >= logRetention
    }

    private static func log(
        _ level: Level,
        _ message: String?,
        file: String,
        function: String,
        line: Int
    ) {
        guard Airwallex.analyticsEnabled() else { return }
        let text = formattedMessage(message, file: file, function: function, line: line)
        writeToConsole(level, text)
        guard Airwallex.isLocalLogFileEnabled() else { return }
        fileQueue.sync {
            writeToFile(text)
        }
    }

    private static func formattedMessage(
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

    private static func writeToConsole(_ level: Level, _ text: String) {
        switch level {
        case .debug:
            console.debug("\(text, privacy: .auto)")
        case .info:
            console.info("\(text, privacy: .auto)")
        case .error:
            console.error("\(text, privacy: .auto)")
        }
    }

    private static func logFileURL() -> URL? {
        let directory = logDirectoryOverride
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
        return directory?.appendingPathComponent("AirwallexSDK.log")
    }

    private static func writeToFile(_ text: String) {
        guard let fileURL = logFileURL() else { return }
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let now = Date()
            let exists = FileManager.default.fileExists(atPath: fileURL.path)
            let lastLogDate = UserDefaults.standard.double(forKey: logDateKey)
            let entry = Data((text + "\n").utf8)
            if shouldReplaceLogFile(fileExists: exists, lastLogDate: lastLogDate, now: now) {
                if exists {
                    try FileManager.default.removeItem(at: fileURL)
                }
                try entry.write(to: fileURL)
                UserDefaults.standard.set(now.timeIntervalSince1970, forKey: logDateKey)
            } else {
                let handle = try FileHandle(forWritingTo: fileURL)
                defer { try? handle.close() }
                try handle.seekToEnd()
                try handle.write(contentsOf: entry)
            }
        } catch {
        }
    }

    private enum Level {
        case debug
        case info
        case error
    }
}
