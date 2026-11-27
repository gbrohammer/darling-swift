// This source file is part of Darling.
//
// Copyright (C) 2026 Darling Developers
//
// WidgetKit, written for Darling from the framework's public Swift interface (declarations only) and documentation:
// the part an app (not a widget extension) uses to manage its Control Center controls (macOS 26). Darling has no
// Control Center, so an app has no controls there and reloading them does nothing. Widgets themselves (the
// extension side of WidgetKit) are not here.

import Foundation

/// A control of the app that is in Control Center.
public struct ControlInfo {
    /// The kind of the control, as the app's ControlWidget declares it.
    public let kind: String

    internal init(kind: String) {
        self.kind = kind
    }
}

extension ControlInfo: Identifiable, Hashable, Equatable {
    public var id: String {
        kind
    }

    public static func == (lhs: ControlInfo, rhs: ControlInfo) -> Bool {
        lhs.kind == rhs.kind
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(kind)
    }
}

/// The app's controls in Control Center.
public class ControlCenter {
    public static let shared = ControlCenter()

    internal init() {}

    /// The app's controls that the user added to Control Center: none, as Darling has no Control Center.
    public func currentControls() async throws -> [ControlInfo] {
        []
    }

    /// Asks Control Center to update the app's controls of a kind; there is nothing to update in Darling.
    public func reloadControls(ofKind kind: String) {}

    /// Asks Control Center to update all of the app's controls; there is nothing to update in Darling.
    public func reloadAllControls() {}
}
