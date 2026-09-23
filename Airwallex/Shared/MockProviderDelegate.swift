//
//  MockProviderDelegate.swift
//  Airwallex
//
//  Created by Weiping Li on 2025/3/24.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import UIKit

class MockProviderDelegate: UIViewController {
    var presentedViewControllerSpy: UIViewController?

    override var presentedViewController: UIViewController? {
        return self
    }

    override func present(_ viewControllerToPresent: UIViewController, animated flag: Bool, completion: (() -> Void)? = nil) {
        presentedViewControllerSpy = viewControllerToPresent
        completion?()
    }

    override func dismiss(animated flag: Bool, completion: (() -> Void)? = nil) {
        presentedViewControllerSpy = nil
        completion?()
    }
}
