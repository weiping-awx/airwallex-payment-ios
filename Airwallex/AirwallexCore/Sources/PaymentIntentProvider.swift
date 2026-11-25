//
//  PaymentIntentProvider.swift
//  AirwallexCore
//
//  Created by Weiping Li on 6/11/25.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Foundation

/// Provides payment intents on-demand during the payment flow.
///
/// `PaymentIntentProvider` enables delayed payment intent creation, allowing you to defer
/// the creation of a payment intent until just before payment confirmation or when it is required.
///
/// ## Overview
///
/// When using `Session` with a payment intent provider instead of a pre-created intent,
/// the SDK will call `createPaymentIntent()` asynchronously when needed. The provider
/// also supplies the basic payment information (`amount`, `currency`, `customerId`) synchronously.
///
/// ## Usage Example
///
/// ```swift
/// let amount = Decimal(string: "99.99")!
/// let currency = "USD"
/// let customerId = "customer_123"
///
/// let provider = PaymentIntentProvider(
///     amount: amount,
///     currency: currency,
///     customerId: customerId
/// ) {
///     // Call your backend to create the payment intent
///     let response = try await MyBackendAPI.createPaymentIntent(
///         amount: amount,
///         currency: currency,
///         customerId: customerId
///     )
///     return response.paymentIntent
/// }
///
/// // Use with Session
/// let session = Session(
///     paymentIntentProvider: provider,
///     countryCode: "US",
///     returnURL: "myapp://payment/return"
/// )
/// ```
///
/// ## Important Notes
///
/// - The `amount`, `currency`, and `customerId` values must match the values
///   in the `PaymentIntent` returned by `createPaymentIntent`
/// - The `amount` should be zero for recurring-only payments (no immediate charge)
/// - The `createPaymentIntent` closure will only be called once, and the result is cached
/// - If `createPaymentIntent` throws an error, the payment flow will fail
///
/// - SeeAlso: `Session`, `PaymentIntent`
public struct PaymentIntentProvider {
    /// The payment amount.
    ///
    /// This value must be available immediately and should match the amount
    /// of the payment intent that will be created by `createPaymentIntent`.
    ///
    /// - Important: Should be zero for recurring-only payments (no immediate charge).
    ///             Must match the amount in the created payment intent.
    public let amount: Decimal

    /// The three-letter ISO currency code (e.g., "USD", "AUD", "GBP").
    ///
    /// This value must be available immediately and should match the currency
    /// of the payment intent that will be created by `createPaymentIntent`.
    ///
    /// - Important: Must be a valid ISO 4217 currency code.
    public let currency: String

    /// The customer ID associated with this payment, if available.
    ///
    /// This value must be available immediately. If not nil, it should match the
    /// customer ID of the payment intent that will be created by `createPaymentIntent`.
    ///
    /// - Important: Required for recurring payments and saved payment methods.
    public let customerId: String?

    /// Creates a payment intent asynchronously.
    ///
    /// This closure is called by the SDK when the payment intent is needed, typically just
    /// before payment confirmation. Implement this to call your backend API and
    /// create a payment intent with the Airwallex API.
    ///
    /// ## Important
    ///
    /// The returned payment intent must have:
    /// - `amount` matching the `amount` property
    /// - `currency` matching the `currency` property
    /// - `customerId` matching the `customerId` property (if not nil)
    ///
    /// If these values don't match, the SDK will throw a validation error.
    public let createPaymentIntent: () async throws -> PaymentIntent

    /// Creates a payment intent provider for delayed payment intent creation.
    ///
    /// - Parameters:
    ///   - amount: The payment amount. Use `0` for recurring-only payments.
    ///   - currency: The three-letter ISO 4217 currency code (e.g., `"USD"`).
    ///   - customerId: The customer ID associated with this payment, if available. Default: `nil`.
    ///   - createPaymentIntent: Async closure that creates and returns a `PaymentIntent`.
    public init(
        amount: Decimal,
        currency: String,
        customerId: String? = nil,
        createPaymentIntent: @escaping () async throws -> PaymentIntent
    ) {
        self.amount = amount
        self.currency = currency
        self.customerId = customerId
        self.createPaymentIntent = createPaymentIntent
    }
}
