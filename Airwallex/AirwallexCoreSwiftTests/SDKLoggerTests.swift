//
//  SDKLoggerTests.swift
//  AirwallexCoreSwiftTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

@testable import AirwallexCoreSwift
import Foundation
import Testing

/// Holds the process-wide logging flags for one test so suites sharing `PaymentContext` cannot toggle them at the same time.
final class LoggingTestIsolation {
    private static let semaphore = DispatchSemaphore(value: 1)

    init() {
        Self.semaphore.wait()
    }

    deinit {
        Self.semaphore.signal()
    }
}

@Suite
struct SDKLoggerTests {
    private final class State {
        var isAnalyticsEnabled = true
        var isLocalLogFileEnabled = false
    }

    private let state: State
    private let directory: URL
    private let userDefaults: UserDefaults
    private let suiteName: String
    private let logger: SDKLogger.Instance

    init() throws {
        let id = UUID().uuidString
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("SDKLoggerTests-\(id)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let suiteName = "SDKLoggerTests.\(id)"
        let userDefaults = try #require(UserDefaults(suiteName: suiteName))

        let state = State()
        self.state = state
        self.directory = directory
        self.suiteName = suiteName
        self.userDefaults = userDefaults
        self.logger = SDKLogger.Instance(
            directoryProvider: { directory },
            userDefaults: userDefaults,
            isAnalyticsEnabled: { state.isAnalyticsEnabled },
            isLocalLogFileEnabled: { state.isLocalLogFileEnabled }
        )
    }

    @Test func skipsFileWhenAnalyticsIsDisabled() throws {
        defer { cleanup() }
        state.isAnalyticsEnabled = false
        state.isLocalLogFileEnabled = true
        let file = logFile()
        try Data("existing\n".utf8).write(to: file)

        logger.debug("debug")
        logger.info("info")
        logger.error("error")

        let contents = try String(contentsOf: file, encoding: .utf8)
        #expect(contents == "existing\n")
    }

    @Test func appendsInsideTheRetentionWindow() {
        defer { cleanup() }
        let now = Date()
        let lastLogDate = now.addingTimeInterval(-(SDKLogger.logRetention - 1)).timeIntervalSince1970
        #expect(!SDKLogger.shouldReplaceLogFile(fileExists: true, lastLogDate: lastLogDate, now: now))
    }

    @Test func replacesAfterTheRetentionWindow() {
        defer { cleanup() }
        let now = Date()
        let lastLogDate = now.addingTimeInterval(-SDKLogger.logRetention).timeIntervalSince1970
        #expect(SDKLogger.shouldReplaceLogFile(fileExists: true, lastLogDate: lastLogDate, now: now))
    }

    @Test func replacesWhenTheFileIsMissing() {
        defer { cleanup() }
        #expect(SDKLogger.shouldReplaceLogFile(fileExists: false, lastLogDate: Date().timeIntervalSince1970, now: Date()))
    }

    @Test func appendsEntriesWhenLocalLogFileIsEnabled() throws {
        defer { cleanup() }
        state.isLocalLogFileEnabled = true
        let file = logFile()
        try Data("old\n".utf8).write(to: file)
        userDefaults.set(Date().timeIntervalSince1970, forKey: SDKLogger.logDateKey)

        logger.info("first")
        logger.error("second")

        let contents = try String(contentsOf: file, encoding: .utf8)
        let first = try #require(contents.range(of: "\nfirst\n"))
        let second = try #require(contents.range(of: "\nsecond\n"))
        #expect(contents.hasPrefix("old\n"))
        #expect(first.lowerBound < second.lowerBound)
    }

    @Test func replacesTheFileAfterTheRetentionWindow() throws {
        defer { cleanup() }
        state.isLocalLogFileEnabled = true
        let file = logFile()
        try Data("old\n".utf8).write(to: file)
        let stale = Date().addingTimeInterval(-(SDKLogger.logRetention + 1))
        userDefaults.set(stale.timeIntervalSince1970, forKey: SDKLogger.logDateKey)

        logger.info("fresh")

        let contents = try String(contentsOf: file, encoding: .utf8)
        #expect(!contents.contains("old"))
        #expect(contents.contains("\nfresh\n"))
    }

    @Test func logsTheCallSiteWhenTheMessageIsEmpty() throws {
        defer { cleanup() }
        state.isLocalLogFileEnabled = true
        logger.debug()
        logger.debug("")
        logger.info("")
        logger.error("")
        let contents = try String(contentsOf: logFile(), encoding: .utf8)
        #expect(contents.contains("called"))
    }

    @Test func skipsTheFileWhenLocalLoggingIsOff() {
        defer { cleanup() }
        logger.info("hidden")
        #expect(!FileManager.default.fileExists(atPath: logFile().path))
    }

    private func logFile() -> URL {
        directory.appendingPathComponent("AirwallexSDK.log")
    }

    private func cleanup() {
        userDefaults.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: directory)
    }
}
