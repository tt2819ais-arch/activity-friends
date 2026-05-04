// WidgetBundle.swift
// Widget extension entry point. Bundles all widgets exposed to iOS.

import WidgetKit
import SwiftUI

@main
struct ActivityFriendsWidgetBundle: WidgetBundle {
    // Deployment target is iOS 17 so the @available 16.2 guards always succeed at runtime.
    var body: some Widget {
        ActivityWidget()
        ActivityLiveActivityWidget()
    }
}
