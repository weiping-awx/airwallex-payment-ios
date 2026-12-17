//
//  SDKLoggerTests.swift
//  AirwallexCoreTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

@testable import AirwallexCore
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
            isLocalLogFileEnabled: { state.isLocalLogFileEnabled }
        )
    }

    @Test func writesToFileRegardlessOfAnalyticsSetting() throws {
        let isolation = LoggingTestIsolation()
        defer {
            _ = isolation
            PaymentContext.resetConfigurationForTesting()
            cleanup()
        }
        PaymentContext.resetConfigurationForTesting()
        try PaymentContext.configure(mode: .production, isAnalyticsEnabled: false)
        state.isLocalLogFileEnabled = true

        logger.info("logged while analytics off")

        let contents = try String(contentsOf: logFile(), encoding: .utf8)
        #expect(contents.contains("logged while analytics off"))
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

    @Test func logsAirwallexErrorWithAllowlistedFieldsOnly() throws {
        defer { cleanup() }
        state.isLocalLogFileEnabled = true
        let underlying = NSError(
            domain: "MerchantDomain",
            code: 42,
            userInfo: [NSLocalizedDescriptionKey: "sensitive_underlying_detail"]
        )
        let creationLine = #line + 1
        let error = AirwallexError(
            code: .apiError,
            message: "Request failed.",
            apiDetails: AirwallexError.APIDetails(
                requestName: "confirm_payment",
                statusCode: 400,
                code: "invalid_argument",
                message: "sensitive_api_message",
                requestId: "req_123",
                traceId: "trace_456",
                url: URL(string: "https://api.airwallex.com/pa?token=secret")
            ),
            additionalInfo: [.subtype: "custom_sdk"],
            underlyingError: underlying
        )

        logger.error(error)

        let contents = try String(contentsOf: logFile(), encoding: .utf8)
        #expect(contents.contains("SDKLoggerTests.swift:\(creationLine)"))
        #expect(contents.contains("code=api_error"))
        #expect(contents.contains("message=Request failed."))
        #expect(contents.contains("request=confirm_payment"))
        #expect(contents.contains("status=400"))
        #expect(contents.contains("apiCode=invalid_argument"))
        #expect(contents.contains("requestId=req_123"))
        #expect(contents.contains("traceId=trace_456"))
        #expect(contents.contains("subtype=custom_sdk"))
        #expect(contents.contains("underlyingError=MerchantDomain(42)"))
        #expect(!contents.contains("sensitive_api_message"))
        #expect(!contents.contains("sensitive_underlying_detail"))
        #expect(!contents.contains("token=secret"))
    }

    @Test func sanitizesDecodingAndEncodingUnderlyingErrors() throws {
        defer { cleanup() }
        state.isLocalLogFileEnabled = true

        struct SamplePayload: Decodable {
            let amount: Int
        }

        do {
            _ = try JSONDecoder().decode(SamplePayload.self, from: Data(#"{"amount":"secret_value"}"#.utf8))
        } catch {
            logger.error(AirwallexError(code: .decodingError, message: "decode failed", underlyingError: error))
        }

        let encodingContext = EncodingError.Context(codingPath: [], debugDescription: "sensitive_encoding_debug")
        let encodingError = EncodingError.invalidValue("secret_card_number", encodingContext)
        logger.error(AirwallexError(code: .encodingError, message: "encode failed", underlyingError: encodingError))

        let contents = try String(contentsOf: logFile(), encoding: .utf8)
        #expect(contents.contains("underlyingError=DecodingError.typeMismatch(Int, path=amount)"))
        #expect(contents.contains("underlyingError=EncodingError.invalidValue(path=<root>)"))
        #expect(!contents.contains("secret_value"))
        #expect(!contents.contains("secret_card_number"))
        #expect(!contents.contains("sensitive_encoding_debug"))
    }

    @Test func prefixesFileLogEntriesWithFormattedTimestamp() throws {
        defer { cleanup() }
        state.isLocalLogFileEnabled = true

        logger.info("timed message")
        logger.debug()

        let contents = try String(contentsOf: logFile(), encoding: .utf8)
        let pattern = #"\[\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}\.\d{3}[+-]\d{4}\] Airwallex -> "#
        let regex = try NSRegularExpression(pattern: pattern)
        let matches = regex.matches(in: contents, range: NSRange(contents.startIndex..., in: contents))
        #expect(matches.count == 2)
        #expect(matches.first?.range.location == 0)
    }

    private func logFile() -> URL {
        directory.appendingPathComponent("AirwallexSDK.log")
    }

    private func cleanup() {
        userDefaults.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: directory)
    }
}
