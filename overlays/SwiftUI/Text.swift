// This source file is part of Darling.
//
// Copyright (C) 2026 Darling Developers
//
// SwiftUI for Darling: text, localized string keys and images. See Core.swift.

import AppKit

// MARK: - Localized string keys

/// The key of a string in the app's localization tables.
@frozen
public struct LocalizedStringKey: Equatable, ExpressibleByStringInterpolation {
    @usableFromInline internal var key: String
    @usableFromInline internal var hasFormatting: Bool = false

    public init(_ value: String) {
        key = value
    }

    public init(stringLiteral value: String) {
        key = value
    }

    /// The parts of an interpolated key: the literal text, and %@ for each value.
    public struct StringInterpolation: StringInterpolationProtocol {
        internal var key = ""
        internal var arguments: [String] = []

        public init(literalCapacity: Int, interpolationCount: Int) {
            key.reserveCapacity(literalCapacity + interpolationCount * 2)
        }

        public mutating func appendLiteral(_ literal: String) {
            key += literal.replacingOccurrences(of: "%", with: "%%")
        }

        public mutating func appendInterpolation(_ string: String) {
            key += "%@"
            arguments.append(string)
        }

        public mutating func appendInterpolation<T>(_ value: T) {
            key += "%@"
            arguments.append(String(describing: value))
        }
    }

    public init(stringInterpolation: StringInterpolation) {
        key = String(format: stringInterpolation.key, arguments: stringInterpolation.arguments)
        hasFormatting = !stringInterpolation.arguments.isEmpty
    }

    internal func resolved(tableName: String?, bundle: Bundle?) -> String {
        (bundle ?? .main).localizedString(forKey: key, value: key, table: tableName)
    }
}

// MARK: - Text

/// Text whose string is computed (a localized string).
@usableFromInline
internal class AnyTextStorage: @unchecked Sendable {
    internal let resolve: @Sendable () -> String

    internal init(_ resolve: @escaping @Sendable () -> String) {
        self.resolve = resolve
    }
}

/// A modifier of text other than the ones Text.Modifier spells out.
@usableFromInline
internal class AnyTextModifier: @unchecked Sendable {
    internal init() {}
}

/// Text that is shown.
@frozen
public struct Text: Equatable, Sendable {
    @usableFromInline @frozen
    internal enum Storage: Equatable, @unchecked Sendable {
        case verbatim(String)
        case anyTextStorage(AnyTextStorage)

        @usableFromInline static func == (lhs: Storage, rhs: Storage) -> Bool {
            switch (lhs, rhs) {
            case let (.verbatim(a), .verbatim(b)): return a == b
            case let (.anyTextStorage(a), .anyTextStorage(b)): return a === b || a.resolve() == b.resolve()
            default: return false
            }
        }
    }

    @usableFromInline @frozen
    internal enum Modifier: Equatable, @unchecked Sendable {
        case color(Color?)
        case font(Font?)
        case italic
        case weight(Font.Weight?)
        case kerning(CGFloat)
        case tracking(CGFloat)
        case baseline(CGFloat)
        case rounded
        case anyTextModifier(AnyTextModifier)

        @usableFromInline static func == (lhs: Modifier, rhs: Modifier) -> Bool {
            switch (lhs, rhs) {
            case let (.color(a), .color(b)): return a == b
            case let (.font(a), .font(b)): return a == b
            case (.italic, .italic), (.rounded, .rounded): return true
            case let (.weight(a), .weight(b)): return a == b
            case let (.kerning(a), .kerning(b)), let (.tracking(a), .tracking(b)), let (.baseline(a), .baseline(b)): return a == b
            case let (.anyTextModifier(a), .anyTextModifier(b)): return a === b
            default: return false
            }
        }
    }

    @usableFromInline internal var storage: Text.Storage
    @usableFromInline internal var modifiers: [Text.Modifier] = [Modifier]()

    public init<S>(_ content: S) where S: StringProtocol {
        storage = .verbatim(String(content))
    }

    public init(verbatim content: String) {
        storage = .verbatim(content)
    }

    public init(_ key: LocalizedStringKey, tableName: String? = nil, bundle: Bundle? = nil, comment: StaticString? = nil) {
        let bundle = bundle
        storage = .anyTextStorage(AnyTextStorage { key.resolved(tableName: tableName, bundle: bundle) })
    }

    public init(_ resource: LocalizedStringResource) {
        storage = .anyTextStorage(AnyTextStorage { String(localized: resource) })
    }

    internal var string: String {
        switch storage {
        case let .verbatim(string): return string
        case let .anyTextStorage(storage): return storage.resolve()
        }
    }

    public func font(_ font: Font?) -> Text {
        var text = self
        text.modifiers.append(.font(font))
        return text
    }

    public func foregroundColor(_ color: Color?) -> Text {
        var text = self
        text.modifiers.append(.color(color))
        return text
    }

    public func foregroundStyle<S>(_ style: S) -> Text where S: ShapeStyle {
        var text = self
        if let color = style as? Color {
            text.modifiers.append(.color(color))
        } else if let level = style as? HierarchicalShapeStyle {
            text.modifiers.append(.color(level.id == 0 ? .primary : .secondary))
        }
        return text
    }

    public func fontWeight(_ weight: Font.Weight?) -> Text {
        var text = self
        text.modifiers.append(.weight(weight))
        return text
    }

    public func bold() -> Text {
        fontWeight(.bold)
    }

    public func italic() -> Text {
        var text = self
        text.modifiers.append(.italic)
        return text
    }
}

extension Text: View {
    public typealias Body = Never
    public var body: Never { _primitiveBody(Self.self) }
}

// MARK: - Image

/// What an Image is: an AppKit image.
@usableFromInline
internal class AnyImageProviderBox: @unchecked Sendable {
    internal let nsImage: NSImage?
    internal var resizable = false
    internal var capInsets = EdgeInsets()

    internal init(_ nsImage: NSImage?) {
        self.nsImage = nsImage
    }
}

/// An image.
@frozen
public struct Image: Equatable, Sendable {
    @usableFromInline internal var provider: AnyImageProviderBox

    /// How an image fills a frame larger than it.
    public enum ResizingMode: Sendable {
        case tile
        case stretch
    }

    public init(nsImage: NSImage) {
        provider = AnyImageProviderBox(nsImage)
    }

    public init(_ name: String, bundle: Bundle? = nil) {
        provider = AnyImageProviderBox((bundle ?? .main).image(forResource: name) ?? NSImage(named: name))
    }

    public init(systemName: String) {
        provider = AnyImageProviderBox(NSImage(systemSymbolName: systemName, accessibilityDescription: nil))
    }

    /// The image, stretched (or tiled) to the size it is given.
    public func resizable(capInsets: EdgeInsets = EdgeInsets(), resizingMode: Image.ResizingMode = .stretch) -> Image {
        let box = AnyImageProviderBox(provider.nsImage)
        box.resizable = true
        box.capInsets = capInsets
        return Image(box: box)
    }

    internal init(box: AnyImageProviderBox) {
        provider = box
    }

    public static func == (lhs: Image, rhs: Image) -> Bool {
        lhs.provider === rhs.provider
    }
}

extension Image: View {
    public typealias Body = Never
    public var body: Never { _primitiveBody(Self.self) }
}
