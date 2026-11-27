// This source file is part of Darling.
//
// Copyright (C) 2026 Darling Developers
//
// NSMenuItem.sectionHeader(title:) (macOS 14), written for Darling from the public API
// documentation. As in the macOS SDK, the Objective-C +sectionHeaderWithTitle: is refined
// for Swift (AppKit.apinotes) and this overlay function is what Swift code binds to.

@_exported import Foundation

extension NSMenuItem {
    /// A menu item that titles the section of items following it.
    @available(macOS 14.0, *)
    public static func sectionHeader(title: String) -> NSMenuItem {
        return __sectionHeader(withTitle: title)
    }
}
