//
//  UIImage+Bundle.swift
//  AirwallexPayment
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import UIKit

package extension UIImage {
    convenience init?(named name: String, in bundle: Bundle?) {
        self.init(named: name, in: bundle, compatibleWith: nil)
    }
}
