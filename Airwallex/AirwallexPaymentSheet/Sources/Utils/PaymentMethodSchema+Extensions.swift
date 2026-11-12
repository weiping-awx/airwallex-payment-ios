//
//  PaymentMethodSchema+Extensions.swift
//  Airwallex
//
//  Created by Weiping Li on 2025/1/14.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Foundation
#if canImport(AirwallexPayment)
import AirwallexCore
import AirwallexPayment
#endif

extension PaymentMethodSchema {
    var bankField: SchemaField? {
        fields.first { field in
            !field.hidden && field.type == SchemaField.FieldType.banks && field.uiType == SchemaField.UIType.logoList
        }
    }
    
    var uiFields: [SchemaField] {
        fields.filter { field in
            guard !field.hidden else { return false }
            return field.uiType == SchemaField.UIType.text || field.uiType == SchemaField.UIType.email || field.uiType == SchemaField.UIType.phone
        }
    }
    
    var hiddenFields: [SchemaField] {
        fields.filter { $0.hidden }
    }
    
    func parametersForHiddenFields(session: Session) -> [String: Any] {
        let fields = hiddenFields
        var params = [String: Any]()
        // flow
        if let flowField = fields.first(where: { $0.name == SchemaField.Name.flow }) {
            if flowField.candidates.contains(where: { $0.value == PaymentMethodFlow.app }) {
                params[SchemaField.Name.flow] = PaymentMethodFlow.app
            } else {
                params[SchemaField.Name.flow] = flowField.candidates.first?.value
            }
        }
        // osType
        if fields.contains(where: { $0.name == SchemaField.Name.osType }) {
            params[SchemaField.Name.osType] = "ios"
        }
        // country_code
        if fields.contains(where: { $0.name == SchemaField.Name.countryCode }) {
            params[SchemaField.Name.countryCode] = session.countryCode
        }
        // shipping
        if fields.contains(where: { $0.name == SchemaField.Name.shipping }),
           let shipping = session.billing?.placeDetails?.encodeToJSON() {
            params[SchemaField.Name.shipping] = shipping
        }

        return params
    }
}

extension SchemaField {
    var textFieldType: TextFieldType {
        Self.textFieldType(uiType: uiType)
    }
    
    static func textFieldType(uiType: UIType) -> TextFieldType {
        switch uiType {
        case .email:
            return .email
        case .phone:
            return .phoneNumber
        default:
            return .default
        }
    }
    
    static func phonePrefix(countryCode: String?, currencyCode: String?) -> String? {
        var prefix: String?
        
        if let countryCode {
            do {
                guard let url = Bundle.paymentSheet.url(forResource: "CountryCodes", withExtension: "json") else {
                    throw ErrorMessage(rawValue: "no data for country code")
                }
                let data = try Data(contentsOf: url)
                let dict = try JSONDecoder().decode([String: String].self, from: data)
                prefix = dict[countryCode]
            } catch {
                // continue to check currency code
            }
        }
        
        if let prefix { return prefix }
        
        if let currencyCode {
            do {
                guard let url = Bundle.paymentSheet.url(forResource: "CurrencyCodes", withExtension: "json") else {
                    throw ErrorMessage(rawValue: "no data for currency code")
                }
                let data = try Data(contentsOf: url)
                let dict = try JSONDecoder().decode([String: String].self, from: data)
                prefix = dict[currencyCode]
            } catch {
                // prefix not found
            }
        }
        return prefix
    }
}
