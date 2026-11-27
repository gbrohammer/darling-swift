// This source file is part of Darling.
//
// Copyright (C) 2026 Darling Developers
//
// DeveloperToolsSupport, written for Darling from the public API documentation: the
// resource types Xcode generates for an app's asset catalog ("generated asset symbols",
// macOS 14). Each names an image or color in a bundle's asset catalog; AppKit and SwiftUI
// load it. Built with library evolution, like macOS's, so programs reach the types only
// through their metadata.

import Foundation

/// An image in an asset catalog.
@available(macOS 14.0, *)
public struct ImageResource: Hashable, @unchecked Sendable {
    internal let name: String
    internal let bundle: Bundle

    /// The image called `name` in the asset catalog of `bundle`.
    public init(name: String, bundle: Bundle) {
        self.name = name
        self.bundle = bundle
    }
}

/// A color in an asset catalog.
@available(macOS 14.0, *)
public struct ColorResource: Hashable, @unchecked Sendable {
    internal let name: String
    internal let bundle: Bundle

    /// The color called `name` in the asset catalog of `bundle`.
    public init(name: String, bundle: Bundle) {
        self.name = name
        self.bundle = bundle
    }
}
