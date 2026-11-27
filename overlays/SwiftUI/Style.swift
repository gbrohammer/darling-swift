// This source file is part of Darling.
//
// Copyright (C) 2026 Darling Developers
//
// SwiftUI for Darling: colors, shape styles, fonts, gradients and shapes. See Core.swift.

import AppKit
import CoreGraphics

// MARK: - Shape styles

/// Something a shape or text can be filled with: a color, a gradient, the foreground style.
public protocol ShapeStyle: Sendable {
}

/// The current foreground style (the environment's, primary by default).
@frozen
public struct ForegroundStyle: ShapeStyle {
    @inlinable public init() {}
}

/// The levels of the foreground style: primary, secondary, ...
@frozen
public struct HierarchicalShapeStyle: ShapeStyle {
    @usableFromInline internal var id: UInt32

    @usableFromInline internal init(id: UInt32) {
        self.id = id
    }

    public static let primary = HierarchicalShapeStyle(id: 0)
    public static let secondary = HierarchicalShapeStyle(id: 1)
    public static let tertiary = HierarchicalShapeStyle(id: 2)
    public static let quaternary = HierarchicalShapeStyle(id: 3)
}

// MARK: - Color

/// What a Color is: an AppKit color, resolved when drawn.
@usableFromInline
internal class AnyColorBox: @unchecked Sendable {
    internal let nsColor: NSColor

    internal init(_ nsColor: NSColor) {
        self.nsColor = nsColor
    }
}

/// A color.
@frozen
public struct Color: Hashable, CustomStringConvertible, Sendable {
    @usableFromInline internal var provider: AnyColorBox

    internal init(_ nsColor: NSColor) {
        provider = AnyColorBox(nsColor)
    }

    /// The color space of the components of a color.
    public enum RGBColorSpace: Sendable {
        case sRGB
        case sRGBLinear
        case displayP3
    }

    public init(_ colorSpace: Color.RGBColorSpace = .sRGB, red: Double, green: Double, blue: Double, opacity: Double = 1) {
        let components = [CGFloat(red), CGFloat(green), CGFloat(blue), CGFloat(opacity)]
        let space: NSColorSpace
        switch colorSpace {
        case .sRGB, .sRGBLinear: space = .sRGB
        case .displayP3: space = .displayP3
        }
        self.init(NSColor(colorSpace: space, components: components, count: 4))
    }

    public init(_ colorSpace: Color.RGBColorSpace = .sRGB, white: Double, opacity: Double = 1) {
        self.init(colorSpace, red: white, green: white, blue: white, opacity: opacity)
    }

    public init(nsColor: NSColor) {
        self.init(nsColor)
    }

    /// The color with its opacity multiplied by `opacity`.
    public func opacity(_ opacity: Double) -> Color {
        Color(provider.nsColor.withAlphaComponent(provider.nsColor.alphaComponent * CGFloat(opacity)))
    }

    public var cgColor: CGColor? {
        provider.nsColor.cgColor
    }

    public static let black = Color(NSColor.black)
    public static let white = Color(NSColor.white)
    public static let gray = Color(NSColor.gray)
    public static let red = Color(NSColor.systemRed)
    public static let orange = Color(NSColor.systemOrange)
    public static let yellow = Color(NSColor.systemYellow)
    public static let green = Color(NSColor.systemGreen)
    public static let blue = Color(NSColor.systemBlue)
    public static let purple = Color(NSColor.systemPurple)
    public static let pink = Color(NSColor.systemPink)
    public static let clear = Color(NSColor.clear)
    public static let primary = Color(NSColor.labelColor)
    public static let secondary = Color(NSColor.secondaryLabelColor)
    public static let accentColor = Color(NSColor.controlAccentColor)

    public static func == (lhs: Color, rhs: Color) -> Bool {
        lhs.provider === rhs.provider || lhs.provider.nsColor.isEqual(rhs.provider.nsColor)
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(provider.nsColor.hash)
    }

    public var description: String {
        provider.nsColor.description
    }
}

extension Color: ShapeStyle {}

extension Color: View {
    public typealias Body = Never
    public var body: Never { _primitiveBody(Self.self) }
}

// MARK: - Gradients

/// Colors at locations from 0 to 1.
@frozen
public struct Gradient: Equatable {
    /// A color at a location of a gradient.
    @frozen
    public struct Stop: Equatable {
        public var color: Color
        public var location: CGFloat

        public init(color: Color, location: CGFloat) {
            self.color = color
            self.location = location
        }
    }

    public var stops: [Gradient.Stop]

    public init(stops: [Gradient.Stop]) {
        self.stops = stops
    }

    public init(colors: [Color]) {
        let last = CGFloat(max(colors.count - 1, 1))
        self.stops = colors.enumerated().map { Stop(color: $0.element, location: CGFloat($0.offset) / last) }
    }
}

/// A gradient along a line from `startPoint` to `endPoint`.
@frozen
public struct LinearGradient: ShapeStyle, View, Sendable {
    @usableFromInline internal var gradient: Gradient
    @usableFromInline internal var startPoint: UnitPoint
    @usableFromInline internal var endPoint: UnitPoint

    public init(gradient: Gradient, startPoint: UnitPoint, endPoint: UnitPoint) {
        self.gradient = gradient
        self.startPoint = startPoint
        self.endPoint = endPoint
    }

    public init(colors: [Color], startPoint: UnitPoint, endPoint: UnitPoint) {
        self.init(gradient: Gradient(colors: colors), startPoint: startPoint, endPoint: endPoint)
    }

    public typealias Body = Never
    public var body: Never { _primitiveBody(Self.self) }
}

// MARK: - Fonts

/// What a Font is: an AppKit font made for the text it is applied to.
@usableFromInline
internal class AnyFontBox: @unchecked Sendable {
    internal let make: @Sendable () -> NSFont

    internal init(_ make: @escaping @Sendable () -> NSFont) {
        self.make = make
    }
}

/// A font.
@frozen
public struct Font: Hashable, Sendable {
    @usableFromInline internal var provider: AnyFontBox

    internal init(_ make: @escaping @Sendable () -> NSFont) {
        provider = AnyFontBox(make)
    }

    /// A weight of a font.
    @frozen
    public struct Weight: Hashable {
        @usableFromInline internal var value: CGFloat

        @usableFromInline internal init(value: CGFloat) {
            self.value = value
        }

        public static let ultraLight = Weight(value: -0.8)
        public static let thin = Weight(value: -0.6)
        public static let light = Weight(value: -0.4)
        public static let regular = Weight(value: 0)
        public static let medium = Weight(value: 0.23)
        public static let semibold = Weight(value: 0.3)
        public static let bold = Weight(value: 0.4)
        public static let heavy = Weight(value: 0.56)
        public static let black = Weight(value: 0.62)

    }

    /// The design of a font.
    public enum Design: Hashable, Sendable {
        case `default`
        case serif
        case rounded
        case monospaced
    }

    public static func system(size: CGFloat, weight: Font.Weight? = nil, design: Font.Design? = nil) -> Font {
        let nsWeight = (weight ?? .regular).value
        return Font {
            if design == .monospaced {
                return NSFont.monospacedSystemFont(ofSize: size, weight: nsWeight)
            }
            return NSFont.systemFont(ofSize: size, weight: nsWeight)
        }
    }

    public static let body = Font.system(size: NSFont.systemFontSize())
    public static let headline = Font.system(size: NSFont.systemFontSize(), weight: .bold)
    public static let caption = Font.system(size: NSFont.smallSystemFontSize())

    public static func == (lhs: Font, rhs: Font) -> Bool {
        lhs.provider === rhs.provider
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(provider))
    }
}

// MARK: - Shapes

/// A 2D path.
public struct Path: @unchecked Sendable {
    internal var cgPath: CGMutablePath

    public init() {
        cgPath = CGMutablePath()
    }

    public init(_ rect: CGRect) {
        cgPath = CGMutablePath()
        cgPath.addRect(rect)
    }

    public init(roundedRect rect: CGRect, cornerRadius: CGFloat) {
        cgPath = CGMutablePath()
        let radius = min(cornerRadius, rect.width / 2, rect.height / 2)
        cgPath.addRoundedRect(in: rect, cornerWidth: radius, cornerHeight: radius)
    }

    public init(ellipseIn rect: CGRect) {
        cgPath = CGMutablePath()
        cgPath.addEllipse(in: rect)
    }
}

/// A 2D shape, drawn as a view filled with the foreground style.
public protocol Shape: Sendable, View {
    func path(in rect: CGRect) -> Path
}

extension Shape {
    public var body: _ShapeView<Self, ForegroundStyle> {
        _ShapeView(shape: self, style: ForegroundStyle())
    }

    @inlinable
    public func fill<S: ShapeStyle>(_ content: S, style: FillStyle = FillStyle()) -> _ShapeView<Self, S> {
        _ShapeView(shape: self, style: content, fillStyle: style)
    }

    @inlinable
    public func stroke<S: ShapeStyle>(_ content: S, lineWidth: CGFloat = 1) -> StrokeShapeView<Self, S, EmptyView> {
        StrokeShapeView(shape: self, style: content, strokeStyle: StrokeStyle(lineWidth: lineWidth),
                        isAntialiased: true, background: EmptyView())
    }

    @inlinable
    public func stroke<S: ShapeStyle>(_ content: S, style: StrokeStyle) -> StrokeShapeView<Self, S, EmptyView> {
        StrokeShapeView(shape: self, style: content, strokeStyle: style, isAntialiased: true, background: EmptyView())
    }
}

/// How corners are rounded.
public enum RoundedCornerStyle: Sendable {
    case circular
    case continuous
}

/// A rectangle with rounded corners.
@frozen
public struct RoundedRectangle: Shape {
    public var cornerSize: CGSize
    public var style: RoundedCornerStyle

    @inlinable public init(cornerSize: CGSize, style: RoundedCornerStyle = .continuous) {
        self.cornerSize = cornerSize
        self.style = style
    }

    @inlinable public init(cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) {
        self.init(cornerSize: CGSize(width: cornerRadius, height: cornerRadius), style: style)
    }

    public func path(in rect: CGRect) -> Path {
        Path(roundedRect: rect, cornerRadius: cornerSize.width)
    }
}

/// A rectangle with fully rounded ends.
@frozen
public struct Capsule: Shape {
    public var style: RoundedCornerStyle

    @inlinable public init(style: RoundedCornerStyle = .continuous) {
        self.style = style
    }

    public func path(in rect: CGRect) -> Path {
        Path(roundedRect: rect, cornerRadius: min(rect.width, rect.height) / 2)
    }
}

/// A circle, centered in its frame.
@frozen
public struct Circle: Shape {
    @inlinable public init() {}

    public func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        return Path(ellipseIn: CGRect(x: rect.midX - side / 2, y: rect.midY - side / 2, width: side, height: side))
    }
}

/// A rectangle.
@frozen
public struct Rectangle: Shape {
    @inlinable public init() {}

    public func path(in rect: CGRect) -> Path {
        Path(rect)
    }
}

/// How a path is filled.
@frozen
public struct FillStyle: Equatable {
    public var isEOFilled: Bool
    public var isAntialiased: Bool

    @inlinable public init(eoFill: Bool = false, antialiased: Bool = true) {
        isEOFilled = eoFill
        isAntialiased = antialiased
    }
}

/// How a path is stroked.
@frozen
public struct StrokeStyle: Equatable {
    public var lineWidth: CGFloat
    public var lineCap: CGLineCap
    public var lineJoin: CGLineJoin
    public var miterLimit: CGFloat
    public var dash: [CGFloat]
    public var dashPhase: CGFloat

    public init(lineWidth: CGFloat = 1, lineCap: CGLineCap = .butt, lineJoin: CGLineJoin = .miter, miterLimit: CGFloat = 10,
                dash: [CGFloat] = [CGFloat](), dashPhase: CGFloat = 0) {
        self.lineWidth = lineWidth
        self.lineCap = lineCap
        self.lineJoin = lineJoin
        self.miterLimit = miterLimit
        self.dash = dash
        self.dashPhase = dashPhase
    }
}

/// The outline of a shape, as a shape.
@frozen
public struct _StrokedShape<S>: Shape where S: Shape {
    public var shape: S
    public var style: StrokeStyle

    @inlinable public init(shape: S, style: StrokeStyle) {
        self.shape = shape
        self.style = style
    }

    /// The outline is drawn by stroking the shape's path (the renderer does it); as a path, it is the shape's.
    public func path(in rect: CGRect) -> Path {
        shape.path(in: rect)
    }
}

/// A shape filled with a style.
@frozen
public struct _ShapeView<Content, Style>: View where Content: Shape, Style: ShapeStyle {
    public var shape: Content
    public var style: Style
    public var fillStyle: FillStyle

    @inlinable public init(shape: Content, style: Style, fillStyle: FillStyle = FillStyle()) {
        self.shape = shape
        self.style = style
        self.fillStyle = fillStyle
    }

    public typealias Body = Never
    public var body: Never { _primitiveBody(Self.self) }
}

/// A view that draws a shape.
public protocol ShapeView<Content>: View {
    associatedtype Content: Shape
    var shape: Self.Content { get }
}

/// A shape's outline drawn with a style, over a background.
@frozen
public struct StrokeShapeView<Content, Style, Background>: ShapeView where Content: Shape, Style: ShapeStyle, Background: View {
    @usableFromInline internal typealias ViewType = ModifiedContent<_ShapeView<_StrokedShape<Content>, Style>, _BackgroundModifier<Background>>
    @usableFromInline internal var view: StrokeShapeView<Content, Style, Background>.ViewType

    @inlinable public init(shape: Content, style: Style, strokeStyle: StrokeStyle, isAntialiased: Bool, background: Background) {
        view = ModifiedContent(content: _ShapeView(shape: _StrokedShape(shape: shape, style: strokeStyle), style: style,
                                                   fillStyle: FillStyle(antialiased: isAntialiased)),
                               modifier: _BackgroundModifier(background: background))
    }

    public var shape: Content { view.content.shape.shape }

    public var body: ModifiedContent<_ShapeView<_StrokedShape<Content>, Style>, _BackgroundModifier<Background>> {
        view
    }
}

/// The content clipped to a shape.
@frozen
public struct _ClipEffect<ClipShape> where ClipShape: Shape {
    public var shape: ClipShape
    public var style: FillStyle

    @inlinable public init(shape: ClipShape, style: FillStyle = FillStyle()) {
        self.shape = shape
        self.style = style
    }
}

extension _ClipEffect: ViewModifier {
    public typealias Body = Never
}

/// A style drawn behind the content.
@frozen
public struct _BackgroundStyleModifier<Style>: ViewModifier where Style: ShapeStyle {
    public var style: Style
    public var ignoresSafeAreaEdges: Edge.Set

    @inlinable public init(style: Style, ignoresSafeAreaEdges: Edge.Set) {
        self.style = style
        self.ignoresSafeAreaEdges = ignoresSafeAreaEdges
    }

    public typealias Body = Never
}

extension View {
    @inlinable
    public func clipShape<S: Shape>(_ shape: S, style: FillStyle = FillStyle()) -> some View {
        modifier(_ClipEffect(shape: shape, style: style))
    }

    @inlinable
    public func cornerRadius(_ radius: CGFloat, antialiased: Bool = true) -> some View {
        clipShape(RoundedRectangle(cornerRadius: radius, style: .circular), style: FillStyle(antialiased: antialiased))
    }

    @inlinable
    public func background<S: ShapeStyle>(_ style: S, ignoresSafeAreaEdges edges: Edge.Set = .all) -> some View {
        modifier(_BackgroundStyleModifier(style: style, ignoresSafeAreaEdges: edges))
    }
}
