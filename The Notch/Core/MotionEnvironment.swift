import SwiftUI

/// What a looping view needs to know before it asks for another frame. `NotchRootView` sets both.
extension EnvironmentValues {
    /// The app's own Animations setting is off. Views treat it exactly like the system's Reduce
    /// Motion, which `accessibilityReduceMotion` reports and an app cannot set.
    @Entry var animationsOff = false

    /// The surface this view is on can be seen. False in the expanded panel while the notch is
    /// closed: the panel stays mounted so that it can close with its contents in place, and a
    /// `TimelineView` inside it goes on ticking behind an opacity of zero.
    @Entry var isSurfaceVisible = true
}
