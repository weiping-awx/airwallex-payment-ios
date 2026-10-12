//
//  SDKLoggerTests.swift
//  AirwallexCoreSwiftTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

@testable import AirwallexCoreSwift
import Foundation
import Testing

/// Holds the process-wide logging flags for one test so the two suites cannot toggle them at the same time.
final class LoggingTestIsolation {
    private static let semaphore = DispatchSemaphore(value: 1)

    init() {
        Self.semaphore.wait()
    }

    deinit {
        Self.semaphore.signal()
    }
}

@Suite(.serialized)
struct SDKLoggerTests {
    private let isolation = LoggingTestIsolation()
    private let directory: URL

    init() throws {
        _ = isolation
        PaymentContext.isAnalyticsEnabled = true
        PaymentContext.isLocalLogFileEnabled = false
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("SDKLoggerTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        self.directory = directory
        SDKLogger.logDirectoryOverride = directory
        UserDefaults.standard.removeObject(forKey: SDKLogger.logDateKey)
    }

    @Test func skipsFileWhenAnalyticsIsDisabled() throws {
        defer {
            PaymentContext.isAnalyticsEnabled = true
            PaymentContext.isLocalLogFileEnabled = false
        }
        PaymentContext.isAnalyticsEnabled = false
        PaymentContext.isLocalLogFileEnabled = true
        let file = logFile()
        try Data("existing\n".utf8).write(to: file)

        SDKLogger.debug("debug")
        SDKLogger.info("info")
        SDKLogger.error("error")

        let contents = try String(contentsOf: file, encoding: .utf8)
        #expect(contents == "existing\n")
    }

    @Test func appendsInsideTheRetentionWindow() {
        let now = Date()
        let lastLogDate = now.addingTimeInterval(-(SDKLogger.logRetention - 1)).timeIntervalSince1970
        #expect(!SDKLogger.shouldReplaceLogFile(fileExists: true, lastLogDate: lastLogDate, now: now))
    }

    @Test func replacesAfterTheRetentionWindow() {
        let now = Date()
        let lastLogDate = now.addingTimeInterval(-SDKLogger.logRetention).timeIntervalSince1970
        #expect(SDKLogger.shouldReplaceLogFile(fileExists: true, lastLogDate: lastLogDate, now: now))
    }

    @Test func replacesWhenTheFileIsMissing() {
        #expect(SDKLogger.shouldReplaceLogFile(fileExists: false, lastLogDate: Date().timeIntervalSince1970, now: Date()))
    }

    @Test func appendsEntriesWhenLocalLogFileIsEnabled() throws {
        defer { PaymentContext.isLocalLogFileEnabled = false }
        PaymentContext.isLocalLogFileEnabled = true
        let file = logFile()
        try Data("old\n".utf8).write(to: file)
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: SDKLogger.logDateKey)

        SDKLogger.info("first")
        SDKLogger.error("second")

        let contents = try String(contentsOf: file, encoding: .utf8)
        let first = try #require(contents.range(of: "\nfirst\n"))
        let second = try #require(contents.range(of: "\nsecond\n"))
        #expect(contents.hasPrefix("old\n"))
        #expect(first.lowerBound < second.lowerBound)
    }

    @Test func replacesTheFileAfterTheRetentionWindow() throws {
        defer { PaymentContext.isLocalLogFileEnabled = false }
        PaymentContext.isLocalLogFileEnabled = true
        let file = logFile()
        try Data("old\n".utf8).write(to: file)
        let stale = Date().addingTimeInterval(-(SDKLogger.logRetention + 1))
        UserDefaults.standard.set(stale.timeIntervalSince1970, forKey: SDKLogger.logDateKey)

        SDKLogger.info("fresh")

        let contents = try String(contentsOf: file, encoding: .utf8)
        #expect(!contents.contains("old"))
        #expect(contents.contains("\nfresh\n"))
    }

    @Test func logsTheCallSiteWhenTheMessageIsEmpty() throws {
        defer { PaymentContext.isLocalLogFileEnabled = false }
        PaymentContext.isLocalLogFileEnabled = true
        SDKLogger.debug()
        SDKLogger.debug("")
        SDKLogger.info("")
        SDKLogger.error("")
        let contents = try String(contentsOf: logFile(), encoding: .utf8)
        #expect(contents.contains("called"))
    }

    @Test func skipsTheFileWhenLocalLoggingIsOff() {
        SDKLogger.info("hidden")
        #expect(!FileManager.default.fileExists(atPath: logFile().path))
    }

    private func logFile() -> URL {
        directory.appendingPathComponent("AirwallexSDK.log")
    }
}
