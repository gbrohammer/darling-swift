// This source file is part of Darling.
//
// Copyright (C) 2026 Darling Developers
//
// SwiftUI for Darling: geometry, alignment, the layout modifiers and the stacks. See Core.swift.

import Foundation
import CoreGraphics

// MARK: - Geometry

/// Distances from the edges of a rectangle.
@frozen
public struct EdgeInsets: Equatable {
    public var top: CGFloat
    public var leading: CGFloat
    public var bottom: CGFloat
    public var trailing: CGFloat

    @inlinable public init(top: CGFloat, leading: CGFloat, bottom: CGFloat, trailing: CGFloat) {
        self.top = top
        self.leading = leading
        self.bottom = bottom
        self.trailing = trailing
    }

    @inlinable public init() {
        self.init(top: 0, leading: 0, bottom: 0, trailing: 0)
    }

    @usableFromInline internal init(_all: CGFloat) {
        self.init(top: _all, leading: _all, bottom: _all, trailing: _all)
    }
}

/// An edge of a rectangle.
@frozen
public enum Edge: Int8, CaseIterable {
    case top, leading, bottom, trailing

    /// A set of edges.
    @frozen
    public struct Set: OptionSet {
        public let rawValue: Int8

        public init(rawValue: Int8) {
            self.rawValue = rawValue
        }

        public static let top = Set(rawValue: 1 << 0)
        public static let leading = Set(rawValue: 1 << 1)
        public static let bottom = Set(rawValue: 1 << 2)
        public static let trailing = Set(rawValue: 1 << 3)
        public static let all: Set = [.top, .leading, .bottom, .trailing]
        public static let horizontal: Set = [.leading, .trailing]
        public static let vertical: Set = [.top, .bottom]

        public init(_ e: Edge) {
            self.init(rawValue: 1 << e.rawValue)
        }
    }
}

/// A point in a rectangle, as fractions of its width and height.
@frozen
public struct UnitPoint: Hashable {
    public var x: CGFloat
    public var y: CGFloat

    @inlinable public init() {
        self.init(x: 0, y: 0)
    }

    @inlinable public init(x: CGFloat, y: CGFloat) {
        self.x = x
        self.y = y
    }

    public static let zero = UnitPoint(x: 0, y: 0)
    public static let center = UnitPoint(x: 0.5, y: 0.5)
    public static let leading = UnitPoint(x: 0, y: 0.5)
    public static let trailing = UnitPoint(x: 1, y: 0.5)
    public static let top = UnitPoint(x: 0.5, y: 0)
    public static let bottom = UnitPoint(x: 0.5, y: 1)
    public static let topLeading = UnitPoint(x: 0, y: 0)
    public static let topTrailing = UnitPoint(x: 1, y: 0)
    public static let bottomLeading = UnitPoint(x: 0, y: 1)
    public static let bottomTrailing = UnitPoint(x: 1, y: 1)
}

/// A proposal of a size to a view: nil leaves that dimension to the view.
@frozen
public struct ProposedViewSize: Equatable {
    public var width: CGFloat?
    public var height: CGFloat?

    @inlinable public init(width: CGFloat?, height: CGFloat?) {
        self.width = width
        self.height = height
    }

    @inlinable public init(_ size: CGSize) {
        self.init(width: size.width, height: size.height)
    }

    public static let zero = ProposedViewSize(width: 0, height: 0)
    public static let unspecified = ProposedViewSize(width: nil, height: nil)
    public static let infinity = ProposedViewSize(width: .infinity, height: .infinity)
}

public struct _ProposedSize: Sendable {
    internal var width: CGFloat?
    internal var height: CGFloat?

    internal init(width: CGFloat?, height: CGFloat?) {
        self.width = width
        self.height = height
    }
}

public struct _LayoutTraits: Equatable, Sendable {
    internal var minSize = CGSize.zero
    internal var idealSize = CGSize.zero
    internal var maxSize = CGSize(width: CGFloat.infinity, height: CGFloat.infinity)

    internal init() {}
}

// MARK: - Alignment

/// The identity of an alignment guide.
@frozen
public struct AlignmentKey: Hashable, Comparable {
    private let bits: UInt

    @usableFromInline internal init(_ bits: UInt) {
        self.bits = bits
    }

    public static func < (lhs: AlignmentKey, rhs: AlignmentKey) -> Bool {
        lhs.bits < rhs.bits
    }
}

/// An alignment along the horizontal axis.
@frozen
public struct HorizontalAlignment: Equatable {
    public let key: AlignmentKey

    @usableFromInline internal init(key: AlignmentKey) {
        self.key = key
    }

    public static let leading = HorizontalAlignment(key: AlignmentKey(0))
    public static let center = HorizontalAlignment(key: AlignmentKey(1))
    public static let trailing = HorizontalAlignment(key: AlignmentKey(2))
}

/// An alignment along the vertical axis.
@frozen
public struct VerticalAlignment: Equatable {
    public let key: AlignmentKey

    @usableFromInline internal init(key: AlignmentKey) {
        self.key = key
    }

    public static let top = VerticalAlignment(key: AlignmentKey(3))
    public static let center = VerticalAlignment(key: AlignmentKey(4))
    public static let bottom = VerticalAlignment(key: AlignmentKey(5))
    public static let firstTextBaseline = VerticalAlignment(key: AlignmentKey(6))
    public static let lastTextBaseline = VerticalAlignment(key: AlignmentKey(7))
}

/// An alignment in both axes.
@frozen
public struct Alignment: Equatable {
    public var horizontal: HorizontalAlignment
    public var vertical: VerticalAlignment

    @inlinable public init(horizontal: HorizontalAlignment, vertical: VerticalAlignment) {
        self.horizontal = horizontal
        self.vertical = vertical
    }

    public static let center = Alignment(horizontal: .center, vertical: .center)
    public static let leading = Alignment(horizontal: .leading, vertical: .center)
    public static let trailing = Alignment(horizontal: .trailing, vertical: .center)
    public static let top = Alignment(horizontal: .center, vertical: .top)
    public static let bottom = Alignment(horizontal: .center, vertical: .bottom)
    public static let topLeading = Alignment(horizontal: .leading, vertical: .top)
    public static let topTrailing = Alignment(horizontal: .trailing, vertical: .top)
    public static let bottomLeading = Alignment(horizontal: .leading, vertical: .bottom)
    public static let bottomTrailing = Alignment(horizontal: .trailing, vertical: .bottom)
}

// MARK: - Layout modifiers

/// A fixed size in either dimension, with the content aligned in it.
@frozen
public struct _FrameLayout {
    @usableFromInline internal let width: CGFloat?
    @usableFromInline internal let height: CGFloat?
    @usableFromInline internal let alignment: Alignment

    @usableFromInline internal init(width: CGFloat?, height: CGFloat?, alignment: Alignment) {
        self.width = width
        self.height = height
        self.alignment = alignment
    }
}

extension _FrameLayout: ViewModifier {
    public typealias Body = Never
}

/// Minimum, ideal and maximum sizes, with the content aligned in the frame.
@frozen
public struct _FlexFrameLayout {
    @usableFromInline internal let minWidth: CGFloat?
    @usableFromInline internal let idealWidth: CGFloat?
    @usableFromInline internal let maxWidth: CGFloat?
    @usableFromInline internal let minHeight: CGFloat?
    @usableFromInline internal let idealHeight: CGFloat?
    @usableFromInline internal let maxHeight: CGFloat?
    @usableFromInline internal let alignment: Alignment

    @usableFromInline internal init(minWidth: CGFloat? = nil, idealWidth: CGFloat? = nil, maxWidth: CGFloat? = nil,
                                    minHeight: CGFloat? = nil, idealHeight: CGFloat? = nil, maxHeight: CGFloat? = nil,
                                    alignment: Alignment) {
        self.minWidth = minWidth
        self.idealWidth = idealWidth
        self.maxWidth = maxWidth
        self.minHeight = minHeight
        self.idealHeight = idealHeight
        self.maxHeight = maxHeight
        self.alignment = alignment
    }
}

extension _FlexFrameLayout: ViewModifier {
    public typealias Body = Never
}

/// Space around the content on some of its edges.
@frozen
public struct _PaddingLayout {
    public var edges: Edge.Set
    public var insets: EdgeInsets?

    @inlinable public init(edges: Edge.Set = .all, insets: EdgeInsets?) {
        self.edges = edges
        self.insets = insets
    }
}

extension _PaddingLayout: ViewModifier {
    public typealias Body = Never
}

/// The content at its ideal size in either dimension.
@frozen
public struct _FixedSizeLayout {
    @usableFromInline internal var horizontal: Bool
    @usableFromInline internal var vertical: Bool

    @inlinable public init(horizontal: Bool = true, vertical: Bool = true) {
        self.horizontal = horizontal
        self.vertical = vertical
    }
}

extension _FixedSizeLayout: ViewModifier {
    public typealias Body = Never
}

/// How content fills a frame of another aspect ratio.
@frozen
public enum ContentMode: Hashable, CaseIterable {
    case fit
    case fill
}

/// The content at a fixed aspect ratio.
@frozen
public struct _AspectRatioLayout {
    public var aspectRatio: CGFloat?
    public var contentMode: ContentMode

    @inlinable public init(aspectRatio: CGFloat?, contentMode: ContentMode) {
        self.aspectRatio = aspectRatio
        self.contentMode = contentMode
    }
}

extension _AspectRatioLayout: ViewModifier {
    public typealias Body = Never
}

/// A view drawn over the content.
@frozen
public struct _OverlayModifier<Overlay>: ViewModifier where Overlay: View {
    public var overlay: Overlay
    public var alignment: Alignment

    @inlinable public init(overlay: Overlay, alignment: Alignment = .center) {
        self.overlay = overlay
        self.alignment = alignment
    }

    public typealias Body = Never
}

/// A view drawn behind the content.
@frozen
public struct _BackgroundModifier<Background>: ViewModifier where Background: View {
    public var background: Background
    public var alignment: Alignment

    @inlinable public init(background: Background, alignment: Alignment = .center) {
        self.background = background
        self.alignment = alignment
    }

    public typealias Body = Never
}

/// Actions to run when the content appears and disappears.
@frozen
public struct _AppearanceActionModifier: ViewModifier {
    public var appear: (() -> Void)?
    public var disappear: (() -> Void)?

    @inlinable public init(appear: (() -> Void)? = nil, disappear: (() -> Void)? = nil) {
        self.appear = appear
        self.disappear = disappear
    }

    public typealias Body = Never
}

/// The content brightened (positive amount) or darkened (negative).
@frozen
public struct _BrightnessEffect: Equatable {
    public var amount: Double

    @inlinable public init(amount: Double) {
        self.amount = amount
    }
}

extension _BrightnessEffect: ViewModifier {
    public typealias Body = Never
}

extension View {
    @inlinable
    public func frame(width: CGFloat? = nil, height: CGFloat? = nil, alignment: Alignment = .center) -> some View {
        modifier(_FrameLayout(width: width, height: height, alignment: alignment))
    }

    @inlinable
    public func frame(minWidth: CGFloat? = nil, idealWidth: CGFloat? = nil, maxWidth: CGFloat? = nil,
                      minHeight: CGFloat? = nil, idealHeight: CGFloat? = nil, maxHeight: CGFloat? = nil,
                      alignment: Alignment = .center) -> some View {
        modifier(_FlexFrameLayout(minWidth: minWidth, idealWidth: idealWidth, maxWidth: maxWidth,
                                  minHeight: minHeight, idealHeight: idealHeight, maxHeight: maxHeight, alignment: alignment))
    }

    @inlinable
    public func padding(_ edges: Edge.Set = .all, _ length: CGFloat? = nil) -> some View {
        modifier(_PaddingLayout(edges: edges, insets: length.map { EdgeInsets(_all: $0) }))
    }

    @inlinable
    public func padding(_ length: CGFloat) -> some View {
        padding(.all, length)
    }

    @inlinable
    public func fixedSize(horizontal: Bool = true, vertical: Bool = true) -> some View {
        modifier(_FixedSizeLayout(horizontal: horizontal, vertical: vertical))
    }

    @inlinable
    public func aspectRatio(_ aspectRatio: CGFloat? = nil, contentMode: ContentMode) -> some View {
        modifier(_AspectRatioLayout(aspectRatio: aspectRatio, contentMode: contentMode))
    }

    @inlinable
    public func overlay<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View {
        modifier(_OverlayModifier(overlay: content(), alignment: alignment))
    }

    @inlinable
    public func background<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View {
        modifier(_BackgroundModifier(background: content(), alignment: alignment))
    }

    @inlinable
    public func onAppear(perform action: (() -> Void)? = nil) -> some View {
        modifier(_AppearanceActionModifier(appear: action, disappear: nil))
    }

    @inlinable
    public func onDisappear(perform action: (() -> Void)? = nil) -> some View {
        modifier(_AppearanceActionModifier(appear: nil, disappear: action))
    }

    @inlinable
    public func brightness(_ amount: Double) -> some View {
        modifier(_BrightnessEffect(amount: amount))
    }
}

// MARK: - Stacks

/// The root of a list of views that a container lays out.
public protocol _VariadicView_Root {
    static var _viewListOptions: Int { get }
}

extension _VariadicView_Root {
    public static var _viewListOptions: Int { 0 }
}

/// A root that lays out its children as one view.
public protocol _VariadicView_ViewRoot: _VariadicView_Root {
}

/// A root whose children are laid out as one view.
public protocol _VariadicView_UnaryViewRoot: _VariadicView_ViewRoot {
}

/// A root whose children stay a list of views.
public protocol _VariadicView_MultiViewRoot: _VariadicView_ViewRoot {
}

public enum _VariadicView {
    public typealias Root = _VariadicView_Root
    public typealias ViewRoot = _VariadicView_ViewRoot
    public typealias UnaryViewRoot = _VariadicView_UnaryViewRoot
    public typealias MultiViewRoot = _VariadicView_MultiViewRoot

    /// A container root and the views it lays out.
    @frozen
    public struct Tree<Root, Content> where Root: _VariadicView_Root {
        public var root: Root
        public var content: Content

        @inlinable public init(_ root: Root, @ViewBuilder content: () -> Content) {
            self.root = root
            self.content = content()
        }

        @inlinable public init(root: Root, content: Content) {
            self.root = root
            self.content = content
        }
    }
}

extension _VariadicView.Tree: View where Root: _VariadicView_ViewRoot, Content: View {
    public typealias Body = Never
    public var body: Never { _primitiveBody(Self.self) }
}

/// The layout of a vertical stack.
@frozen
public struct _VStackLayout {
    public var alignment: HorizontalAlignment
    public var spacing: CGFloat?

    @inlinable public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil) {
        self.alignment = alignment
        self.spacing = spacing
    }
}

extension _VStackLayout: _VariadicView_UnaryViewRoot {}

/// The layout of a horizontal stack.
@frozen
public struct _HStackLayout {
    public var alignment: VerticalAlignment
    public var spacing: CGFloat?

    @inlinable public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil) {
        self.alignment = alignment
        self.spacing = spacing
    }
}

extension _HStackLayout: _VariadicView_UnaryViewRoot {}

/// The layout of an overlapping stack.
@frozen
public struct _ZStackLayout: _VariadicView_UnaryViewRoot {
    public var alignment: Alignment

    @inlinable public init(alignment: Alignment = .center) {
        self.alignment = alignment
    }
}

/// Views one above the other.
@frozen
public struct VStack<Content>: View where Content: View {
    @usableFromInline internal var _tree: _VariadicView.Tree<_VStackLayout, Content>

    @inlinable public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) {
        _tree = .init(root: _VStackLayout(alignment: alignment, spacing: spacing), content: content())
    }

    public typealias Body = Never
    public var body: Never { _primitiveBody(Self.self) }
}

/// Views side by side.
@frozen
public struct HStack<Content>: View where Content: View {
    @usableFromInline internal var _tree: _VariadicView.Tree<_HStackLayout, Content>

    @inlinable public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) {
        _tree = .init(root: _HStackLayout(alignment: alignment, spacing: spacing), content: content())
    }

    public typealias Body = Never
    public var body: Never { _primitiveBody(Self.self) }
}

/// Views over each other.
@frozen
public struct ZStack<Content>: View where Content: View {
    @usableFromInline internal var _tree: _VariadicView.Tree<_ZStackLayout, Content>

    @inlinable public init(alignment: Alignment = .center, @ViewBuilder content: () -> Content) {
        _tree = .init(root: _ZStackLayout(alignment: alignment), content: content())
    }

    public typealias Body = Never
    public var body: Never { _primitiveBody(Self.self) }
}

// MARK: - Geometry reader

/// The size of the container a GeometryReader's content is in.
public struct GeometryProxy {
    public let size: CGSize

    internal init(size: CGSize) {
        self.size = size
    }
}

/// A view whose content depends on the size it is given.
@frozen
public struct GeometryReader<Content>: View where Content: View {
    public var content: (GeometryProxy) -> Content

    @inlinable public init(@ViewBuilder content: @escaping (GeometryProxy) -> Content) {
        self.content = content
    }

    public typealias Body = Never
    public var body: Never { _primitiveBody(Self.self) }
}
