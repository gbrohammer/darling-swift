// This source file is part of Darling.
//
// Copyright (C) 2026 Darling Developers
//
// SwiftUI for Darling: hosting SwiftUI in AppKit (NSHostingView), AppKit in SwiftUI (NSViewRepresentable), and the
// renderer that turns a view tree into AppKit views. See Core.swift.
//
// The renderer evaluates the views' bodies down to the primitive views and builds an AppKit view for each:
// labels for text, image views, layer-backed views for colors and gradients, a drawing view for shapes, stack
// views for the stacks, and constrained containers for the layout modifiers. A change of the root view builds
// the tree again. This is the first step: it draws what Microsoft Teams shows; animations, transitions and the
// finer points of SwiftUI's layout are not there yet.

import AppKit
import QuartzCore

// MARK: - Hosting

/// What a hosting view derives its sizes from.
public struct NSHostingSizingOptions: OptionSet, Sendable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let minSize = NSHostingSizingOptions(rawValue: 1 << 0)
    public static let intrinsicContentSize = NSHostingSizingOptions(rawValue: 1 << 1)
    public static let maxSize = NSHostingSizingOptions(rawValue: 1 << 2)
    public static let preferredContentSize = NSHostingSizingOptions(rawValue: 1 << 3)
    public static let standardBounds: NSHostingSizingOptions = [.minSize, .intrinsicContentSize, .maxSize]
}

/// An AppKit view that shows a SwiftUI view.
@MainActor @preconcurrency
open class NSHostingView<Content>: NSView where Content: View {
    private var hosted: NSView?

    public var rootView: Content {
        didSet { rebuild() }
    }

    open var sizingOptions: NSHostingSizingOptions = .standardBounds {
        didSet { invalidateIntrinsicContentSize() }
    }

    public required init(rootView: Content) {
        self.rootView = rootView
        super.init(frame: .zero)
        rebuild()
    }

    public required init?(coder: NSCoder) {
        fatalError("NSHostingView cannot be decoded")
    }

    open override var isFlipped: Bool { true }

    private func rebuild() {
        hosted?.removeFromSuperview()
        let renderer = _Renderer()
        let view = renderer.render(rootView)
        view.translatesAutoresizingMaskIntoConstraints = false
        addSubview(view)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: leadingAnchor),
            view.trailingAnchor.constraint(equalTo: trailingAnchor),
            view.topAnchor.constraint(equalTo: topAnchor),
            view.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        hosted = view
        invalidateIntrinsicContentSize()
    }

    open override var intrinsicContentSize: NSSize {
        guard sizingOptions.contains(.intrinsicContentSize), let hosted else {
            return NSSize(width: NSView.noIntrinsicMetric, height: NSView.noIntrinsicMetric)
        }
        return hosted.fittingSize
    }
}

// MARK: - Representables

/// Options of how a representable's AppKit view takes part in layout.
public struct _PlatformViewRepresentableLayoutOptions: OptionSet {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }
}

/// The views a representable identifies inside its AppKit view (none by default).
public enum _IdentifiedViewTree {
    case empty
}

/// What a representable is given when it makes and updates its AppKit view.
@MainActor @preconcurrency
public struct NSViewRepresentableContext<View> where View: NSViewRepresentable {
    public let coordinator: View.Coordinator
    public var transaction: Transaction
    public var environment: EnvironmentValues

    internal init(coordinator: View.Coordinator, environment: EnvironmentValues) {
        self.coordinator = coordinator
        self.transaction = Transaction()
        self.environment = environment
    }
}

/// A SwiftUI view that is an AppKit view.
@MainActor @preconcurrency
public protocol NSViewRepresentable: View where Self.Body == Never {
    associatedtype NSViewType: NSView
    func makeNSView(context: Self.Context) -> Self.NSViewType
    func updateNSView(_ nsView: Self.NSViewType, context: Self.Context)
    static func dismantleNSView(_ nsView: Self.NSViewType, coordinator: Self.Coordinator)
    associatedtype Coordinator = Void
    func makeCoordinator() -> Self.Coordinator
    func _identifiedViewTree(in nsView: Self.NSViewType) -> _IdentifiedViewTree
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: Self.NSViewType, context: Self.Context) -> CGSize?
    func _overrideSizeThatFits(_ size: inout CGSize, in proposedSize: _ProposedSize, nsView: Self.NSViewType)
    func _overrideLayoutTraits(_ layoutTraits: inout _LayoutTraits, for nsView: Self.NSViewType)
    static func _modifyBridgedViewInputs(_ inputs: inout _ViewInputs)
    static var _invalidatesSizeOnConstraintChanges: Bool { get }
    static func _layoutOptions(_ provider: Self.NSViewType) -> Self.LayoutOptions
    typealias Context = NSViewRepresentableContext<Self>
    typealias LayoutOptions = _PlatformViewRepresentableLayoutOptions
}

extension NSViewRepresentable {
    public static func _makeView(view: _GraphValue<Self>, inputs: _ViewInputs) -> _ViewOutputs {
        _ViewOutputs()
    }

    public static func _makeViewList(view: _GraphValue<Self>, inputs: _ViewListInputs) -> _ViewListOutputs {
        _ViewListOutputs()
    }

    public static func dismantleNSView(_ nsView: Self.NSViewType, coordinator: Self.Coordinator) {}

    public func _identifiedViewTree(in nsView: Self.NSViewType) -> _IdentifiedViewTree {
        .empty
    }

    public func sizeThatFits(_ proposal: ProposedViewSize, nsView: Self.NSViewType, context: Self.Context) -> CGSize? {
        nil
    }

    public func _overrideSizeThatFits(_ size: inout CGSize, in proposedSize: _ProposedSize, nsView: Self.NSViewType) {}

    public func _overrideLayoutTraits(_ layoutTraits: inout _LayoutTraits, for nsView: Self.NSViewType) {}

    public static func _modifyBridgedViewInputs(_ inputs: inout _ViewInputs) {}

    public static var _invalidatesSizeOnConstraintChanges: Bool { true }

    public static func _layoutOptions(_ provider: Self.NSViewType) -> Self.LayoutOptions {
        []
    }

    public var body: Never {
        _primitiveBody(Self.self)
    }
}

extension NSViewRepresentable where Self.Coordinator == Void {
    public func makeCoordinator() -> Self.Coordinator {
        ()
    }
}

// MARK: - Renderer

/// A view the renderer draws itself.
@MainActor
internal protocol _PrimitiveRenderable {
    func _makeNSView(_ renderer: _Renderer) -> NSView
}

/// A modifier the renderer applies to the AppKit view of its content.
@MainActor
internal protocol _PrimitiveModifier {
    func _apply(to content: NSView, _ renderer: _Renderer) -> NSView
}

/// A modifier that changes the environment of its content.
internal protocol _EnvironmentWriting {
    func _write(to environment: inout EnvironmentValues)
}

/// A view that is a list of views to a stack.
internal protocol _ViewList {
    var _elements: [Any] { get }
}

@MainActor
internal final class _Renderer {
    var environment = EnvironmentValues()
    var plainButtons = false

    func render(_ view: Any) -> NSView {
        if let nsView = view as? NSView {
            return nsView
        }
        if let primitive = view as? any _PrimitiveRenderable {
            return primitive._makeNSView(self)
        }
        if let representable = view as? any NSViewRepresentable {
            return renderRepresentable(representable)
        }
        if let view = view as? any View {
            return renderBody(of: view)
        }
        return NSView()
    }

    private func renderBody<V: View>(of view: V) -> NSView {
        if V.Body.self == Never.self {
            return NSView()
        }
        return render(view.body)
    }

    private func renderRepresentable<R: NSViewRepresentable>(_ representable: R) -> NSView {
        let context = NSViewRepresentableContext<R>(coordinator: representable.makeCoordinator(), environment: environment)
        let nsView = representable.makeNSView(context: context)
        representable.updateNSView(nsView, context: context)
        return nsView
    }

    /// The views a stack lays out: the elements of tuples, the present branch of conditionals and optionals.
    func children(_ view: Any) -> [Any] {
        if let list = view as? any _ViewList {
            return list._elements.flatMap { children($0) }
        }
        return [view]
    }

}

/// A container whose content is constrained to it with insets.
internal func _pinned(_ content: NSView, in container: NSView, insets: NSEdgeInsets = NSEdgeInsetsZero) {
    content.translatesAutoresizingMaskIntoConstraints = false
    container.addSubview(content)
    NSLayoutConstraint.activate([
        content.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: insets.left),
        content.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -insets.right),
        content.topAnchor.constraint(equalTo: container.topAnchor, constant: insets.top),
        content.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -insets.bottom),
    ])
}

/// Content centered (or aligned) in a container that may be larger than it.
internal func _aligned(_ content: NSView, in container: NSView, alignment: Alignment) {
    content.translatesAutoresizingMaskIntoConstraints = false
    container.addSubview(content)
    var constraints: [NSLayoutConstraint?] = [
        content.leadingAnchor.constraint(greaterThanOrEqualTo: container.leadingAnchor),
        content.trailingAnchor.constraint(lessThanOrEqualTo: container.trailingAnchor),
        content.topAnchor.constraint(greaterThanOrEqualTo: container.topAnchor),
        content.bottomAnchor.constraint(lessThanOrEqualTo: container.bottomAnchor),
    ]
    switch alignment.horizontal {
    case .leading: constraints.append(content.leadingAnchor.constraint(equalTo: container.leadingAnchor))
    case .trailing: constraints.append(content.trailingAnchor.constraint(equalTo: container.trailingAnchor))
    default: constraints.append(content.centerXAnchor.constraint(equalTo: container.centerXAnchor))
    }
    switch alignment.vertical {
    case .top: constraints.append(content.topAnchor.constraint(equalTo: container.topAnchor))
    case .bottom: constraints.append(content.bottomAnchor.constraint(equalTo: container.bottomAnchor))
    default: constraints.append(content.centerYAnchor.constraint(equalTo: container.centerYAnchor))
    }
    NSLayoutConstraint.activate(constraints.compactMap { $0 })
}

internal final class _FlippedView: NSView {
    override var isFlipped: Bool { true }
    var onAppear: (() -> Void)?
    var onDisappear: (() -> Void)?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil {
            onAppear?()
        } else {
            onDisappear?()
        }
    }
}

internal func _nsColor(_ style: Any, _ renderer: _Renderer) -> NSColor? {
    switch style {
    case let color as Color:
        return color.provider.nsColor
    case let level as HierarchicalShapeStyle:
        return level.id == 0 ? .labelColor : level.id == 1 ? .secondaryLabelColor : .tertiaryLabelColor
    case is ForegroundStyle:
        return .labelColor
    default:
        return nil
    }
}

// MARK: Primitive views

extension EmptyView: _PrimitiveRenderable {
    func _makeNSView(_ renderer: _Renderer) -> NSView { _FlippedView() }
}

extension EmptyView: _ViewList {
    var _elements: [Any] { [] }
}

extension TupleView: _ViewList {
    var _elements: [Any] { Mirror(reflecting: value).children.map { $0.value } }
}

extension TupleView: _PrimitiveRenderable {
    func _makeNSView(_ renderer: _Renderer) -> NSView {
        _stack(renderer.children(self), axis: .vertical, spacing: nil, renderer, alignment: .centerX)
    }
}

extension Optional: _ViewList where Wrapped: View {
    var _elements: [Any] {
        switch self {
        case let .some(view): return [view]
        case .none: return []
        }
    }
}

extension Optional: _PrimitiveRenderable where Wrapped: View {
    func _makeNSView(_ renderer: _Renderer) -> NSView {
        switch self {
        case let .some(view): return renderer.render(view)
        case .none: return _FlippedView()
        }
    }
}

extension _ConditionalContent: _ViewList where TrueContent: View, FalseContent: View {
    var _elements: [Any] {
        switch storage {
        case let .trueContent(view): return [view]
        case let .falseContent(view): return [view]
        }
    }
}

extension _ConditionalContent: _PrimitiveRenderable where TrueContent: View, FalseContent: View {
    func _makeNSView(_ renderer: _Renderer) -> NSView {
        switch storage {
        case let .trueContent(view): return renderer.render(view)
        case let .falseContent(view): return renderer.render(view)
        }
    }
}

extension AnyView: _PrimitiveRenderable {
    func _makeNSView(_ renderer: _Renderer) -> NSView { renderer.render(storage.view) }
}

extension _ViewModifier_Content: _PrimitiveRenderable {
    func _makeNSView(_ renderer: _Renderer) -> NSView { renderer.render(render()) }
}

extension PrimitiveButtonStyleConfiguration.Label: _PrimitiveRenderable {
    func _makeNSView(_ renderer: _Renderer) -> NSView { renderer.render(render()) }
}

extension Color: _PrimitiveRenderable {
    func _makeNSView(_ renderer: _Renderer) -> NSView {
        let view = _FlippedView()
        view.wantsLayer = true
        view.layer?.backgroundColor = provider.nsColor.cgColor
        view.setContentHuggingPriority(.defaultLow - 1, for: .horizontal)
        view.setContentHuggingPriority(.defaultLow - 1, for: .vertical)
        return view
    }
}

internal final class _GradientView: NSView {
    override var isFlipped: Bool { true }
    override func makeBackingLayer() -> CALayer { CAGradientLayer() }
}

extension LinearGradient: _PrimitiveRenderable {
    func _makeNSView(_ renderer: _Renderer) -> NSView {
        let view = _GradientView()
        view.wantsLayer = true
        if let layer = view.layer as? CAGradientLayer {
            layer.colors = gradient.stops.map { $0.color.provider.nsColor.cgColor }
            layer.locations = gradient.stops.map { NSNumber(value: Double($0.location)) }
            layer.startPoint = CGPoint(x: startPoint.x, y: startPoint.y)
            layer.endPoint = CGPoint(x: endPoint.x, y: endPoint.y)
        }
        view.setContentHuggingPriority(.defaultLow - 1, for: .horizontal)
        view.setContentHuggingPriority(.defaultLow - 1, for: .vertical)
        return view
    }
}

extension Text: _PrimitiveRenderable {
    func _makeNSView(_ renderer: _Renderer) -> NSView {
        let field = NSTextField(labelWithString: string)
        var font: Font?
        var color: Color?
        var weight: Font.Weight?
        for modifier in modifiers {
            switch modifier {
            case let .font(value): font = value
            case let .color(value): color = value
            case let .weight(value): weight = value
            default: break
            }
        }
        var nsFont = font?.provider.make() ?? NSFont.systemFont(ofSize: NSFont.systemFontSize())
        if let weight {
            nsFont = NSFont.systemFont(ofSize: nsFont.pointSize, weight: weight.value)
        }
        field.font = nsFont
        if let color {
            field.textColor = color.provider.nsColor
        }
        let environment = renderer.environment
        if let limit = environment.lineLimit {
            field.maximumNumberOfLines = limit
        } else {
            field.maximumNumberOfLines = 0
        }
        field.lineBreakMode = .byWordWrapping
        switch environment.multilineTextAlignment {
        case .leading: field.alignment = .natural
        case .center: field.alignment = .center
        case .trailing: field.alignment = .right
        }
        return field
    }
}

extension Image: _PrimitiveRenderable {
    func _makeNSView(_ renderer: _Renderer) -> NSView {
        let view = NSImageView()
        view.image = provider.nsImage
        view.imageScaling = provider.resizable ? .scaleAxesIndependently : .scaleNone
        if provider.resizable {
            view.setContentHuggingPriority(.defaultLow - 1, for: .horizontal)
            view.setContentHuggingPriority(.defaultLow - 1, for: .vertical)
            view.setContentCompressionResistancePriority(.defaultLow - 1, for: .horizontal)
            view.setContentCompressionResistancePriority(.defaultLow - 1, for: .vertical)
        }
        return view
    }
}

/// A view that shows a shape's path filled with a color or a gradient (shape and gradient layers).
internal final class _ShapeNSView: NSView {
    var path: (CGRect) -> CGPath = { CGPath(rect: $0, transform: nil) }
    var fill: NSColor = .labelColor
    var gradient: LinearGradient?
    var stroke: StrokeStyle?
    private let shapeLayer = CAShapeLayer()
    private var gradientLayer: CAGradientLayer?

    override var isFlipped: Bool { true }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
    }

    required init?(coder: NSCoder) {
        fatalError("not decodable")
    }

    override func layout() {
        super.layout()
        guard let layer else { return }
        shapeLayer.frame = bounds
        shapeLayer.path = path(bounds)
        if let gradient {
            let gradientLayer = self.gradientLayer ?? CAGradientLayer()
            self.gradientLayer = gradientLayer
            gradientLayer.frame = bounds
            gradientLayer.colors = gradient.gradient.stops.map { $0.color.provider.nsColor.cgColor }
            gradientLayer.locations = gradient.gradient.stops.map { NSNumber(value: Double($0.location)) }
            gradientLayer.startPoint = CGPoint(x: gradient.startPoint.x, y: gradient.startPoint.y)
            gradientLayer.endPoint = CGPoint(x: gradient.endPoint.x, y: gradient.endPoint.y)
            shapeLayer.fillColor = NSColor.black.cgColor
            gradientLayer.mask = shapeLayer
            if gradientLayer.superlayer == nil {
                layer.addSublayer(gradientLayer)
            }
        } else {
            if let stroke {
                shapeLayer.fillColor = nil
                shapeLayer.strokeColor = fill.cgColor
                shapeLayer.lineWidth = stroke.lineWidth
                shapeLayer.lineDashPattern = stroke.dash.isEmpty ? nil : stroke.dash.map { NSNumber(value: Double($0)) }
            } else {
                shapeLayer.fillColor = fill.cgColor
            }
            if shapeLayer.superlayer == nil {
                layer.addSublayer(shapeLayer)
            }
        }
    }
}

extension _ShapeView: _PrimitiveRenderable {
    func _makeNSView(_ renderer: _Renderer) -> NSView {
        let view = _ShapeNSView()
        let shape = self.shape
        if let stroked = shape as? any _StrokedShapeProtocol {
            view.stroke = stroked._strokeStyle
            view.path = { stroked._innerPath(in: $0) }
        } else {
            view.path = { shape.path(in: $0).cgPath }
        }
        if let gradient = style as? LinearGradient {
            view.gradient = gradient
        } else if let color = _nsColor(style, renderer) {
            view.fill = color
        }
        view.setContentHuggingPriority(.defaultLow - 1, for: .horizontal)
        view.setContentHuggingPriority(.defaultLow - 1, for: .vertical)
        return view
    }
}

// MARK: Stacks

@MainActor
internal func _stack(_ children: [Any], axis: NSUserInterfaceLayoutOrientation, spacing: CGFloat?, _ renderer: _Renderer,
                     alignment: NSLayoutConstraint.Attribute) -> NSView {
    let stack = NSStackView()
    stack.orientation = axis
    stack.spacing = spacing ?? 8
    stack.alignment = alignment
    for child in children {
        stack.addArrangedSubview(renderer.render(child))
    }
    return stack
}

extension VStack: _PrimitiveRenderable {
    func _makeNSView(_ renderer: _Renderer) -> NSView {
        let alignment: NSLayoutConstraint.Attribute
        switch _tree.root.alignment {
        case .leading: alignment = .leading
        case .trailing: alignment = .trailing
        default: alignment = .centerX
        }
        return _stack(renderer.children(_tree.content), axis: .vertical, spacing: _tree.root.spacing, renderer, alignment: alignment)
    }
}

extension HStack: _PrimitiveRenderable {
    func _makeNSView(_ renderer: _Renderer) -> NSView {
        let alignment: NSLayoutConstraint.Attribute
        switch _tree.root.alignment {
        case .top: alignment = .top
        case .bottom: alignment = .bottom
        default: alignment = .centerY
        }
        return _stack(renderer.children(_tree.content), axis: .horizontal, spacing: _tree.root.spacing, renderer, alignment: alignment)
    }
}

extension ZStack: _PrimitiveRenderable {
    func _makeNSView(_ renderer: _Renderer) -> NSView {
        let container = _FlippedView()
        for child in renderer.children(_tree.content) {
            _aligned(renderer.render(child), in: container, alignment: _tree.root.alignment)
        }
        return container
    }
}

extension _VariadicView.Tree: _PrimitiveRenderable where Root: _VariadicView_ViewRoot, Content: View {
    func _makeNSView(_ renderer: _Renderer) -> NSView {
        _stack(renderer.children(content), axis: .vertical, spacing: nil, renderer, alignment: .centerX)
    }
}

/// A container that renders its content again for the size it gets.
internal final class _GeometryNSView: NSView {
    var renderContent: (@MainActor (CGSize) -> NSView)?
    private var renderedSize: CGSize?
    private var content: NSView?

    override var isFlipped: Bool { true }

    override func layout() {
        super.layout()
        guard renderedSize != bounds.size, let renderContent else { return }
        renderedSize = bounds.size
        content?.removeFromSuperview()
        let size = bounds.size
        // AppKit lays views out on the main thread.
        let view = MainActor.assumeIsolated { renderContent(size) }
        _aligned(view, in: self, alignment: .topLeading)
        content = view
    }
}

extension GeometryReader: _PrimitiveRenderable {
    func _makeNSView(_ renderer: _Renderer) -> NSView {
        let view = _GeometryNSView()
        let content = self.content
        let environment = renderer.environment
        view.renderContent = { size in
            let inner = _Renderer()
            inner.environment = environment
            return inner.render(content(GeometryProxy(size: size)))
        }
        view.setContentHuggingPriority(.defaultLow - 1, for: .horizontal)
        view.setContentHuggingPriority(.defaultLow - 1, for: .vertical)
        return view
    }
}

// MARK: Buttons

internal final class _ActionTarget: NSObject {
    let action: @MainActor () -> Void

    init(_ action: @escaping @MainActor () -> Void) {
        self.action = action
    }

    @MainActor @objc func perform(_ sender: Any?) {
        action()
    }
}

private var actionTargetKey = 0

extension Button: _PrimitiveRenderable {
    func _makeNSView(_ renderer: _Renderer) -> NSView {
        let target = _ActionTarget(action)
        if !renderer.plainButtons, let text = label as? Text {
            let button = NSButton(title: text.string, target: target, action: #selector(_ActionTarget.perform(_:)))
            objc_setAssociatedObject(button, &actionTargetKey, target, .OBJC_ASSOCIATION_RETAIN)
            return button
        }
        let container = _FlippedView()
        _pinned(renderer.render(label), in: container)
        if let click = NSClickGestureRecognizer(target: target, action: #selector(_ActionTarget.perform(_:))) {
            container.addGestureRecognizer(click)
        }
        objc_setAssociatedObject(container, &actionTargetKey, target, .OBJC_ASSOCIATION_RETAIN)
        return container
    }
}

// MARK: Modifiers

extension ModifiedContent: _PrimitiveRenderable where Content: View, Modifier: ViewModifier {
    func _makeNSView(_ renderer: _Renderer) -> NSView {
        if let writer = modifier as? _EnvironmentWriting {
            let saved = renderer.environment
            var environment = saved
            writer._write(to: &environment)
            renderer.environment = environment
            let view = renderer.render(content)
            renderer.environment = saved
            return view
        }
        if modifier is _ButtonStyleModifierProtocol {
            let saved = renderer.plainButtons
            renderer.plainButtons = true
            let view = renderer.render(content)
            renderer.plainButtons = saved
            return view
        }
        if let primitive = modifier as? any _PrimitiveModifier {
            return primitive._apply(to: renderer.render(content), renderer)
        }
        if Modifier.Body.self == Never.self {
            return renderer.render(content)
        }
        let content = self.content
        return renderer.render(modifier.body(content: _ViewModifier_Content { renderer.render(content) }))
    }
}

internal protocol _ButtonStyleModifierProtocol {}

/// A stroked shape: the renderer strokes the inner shape's path.
internal protocol _StrokedShapeProtocol {
    var _strokeStyle: StrokeStyle { get }
    func _innerPath(in rect: CGRect) -> CGPath
}

extension _StrokedShape: _StrokedShapeProtocol {
    var _strokeStyle: StrokeStyle { style }
    func _innerPath(in rect: CGRect) -> CGPath { shape.path(in: rect).cgPath }
}
extension _ButtonStyleModifier: _ButtonStyleModifierProtocol {}

extension _EnvironmentKeyWritingModifier: _EnvironmentWriting {
    func _write(to environment: inout EnvironmentValues) {
        environment[keyPath: keyPath] = value
    }
}

extension _FrameLayout: _PrimitiveModifier {
    func _apply(to content: NSView, _ renderer: _Renderer) -> NSView {
        let container = _FlippedView()
        _aligned(content, in: container, alignment: alignment)
        container.translatesAutoresizingMaskIntoConstraints = false
        if let width {
            container.widthAnchor.constraint(equalToConstant: width).isActive = true
        }
        if let height {
            container.heightAnchor.constraint(equalToConstant: height).isActive = true
        }
        return container
    }
}

extension _FlexFrameLayout: _PrimitiveModifier {
    func _apply(to content: NSView, _ renderer: _Renderer) -> NSView {
        let container = _FlippedView()
        _aligned(content, in: container, alignment: alignment)
        container.translatesAutoresizingMaskIntoConstraints = false
        if let minWidth {
            container.widthAnchor.constraint(greaterThanOrEqualToConstant: minWidth).isActive = true
        }
        if let maxWidth {
            if maxWidth.isFinite {
                container.widthAnchor.constraint(lessThanOrEqualToConstant: maxWidth).isActive = true
            } else {
                container.setContentHuggingPriority(.defaultLow - 1, for: .horizontal)
            }
        }
        if let minHeight {
            container.heightAnchor.constraint(greaterThanOrEqualToConstant: minHeight).isActive = true
        }
        if let maxHeight {
            if maxHeight.isFinite {
                container.heightAnchor.constraint(lessThanOrEqualToConstant: maxHeight).isActive = true
            } else {
                container.setContentHuggingPriority(.defaultLow - 1, for: .vertical)
            }
        }
        return container
    }
}

extension _PaddingLayout: _PrimitiveModifier {
    func _apply(to content: NSView, _ renderer: _Renderer) -> NSView {
        let length = insets ?? EdgeInsets(_all: 16)
        let container = _FlippedView()
        _pinned(content, in: container, insets: NSEdgeInsets(
            top: edges.contains(.top) ? length.top : 0, left: edges.contains(.leading) ? length.leading : 0,
            bottom: edges.contains(.bottom) ? length.bottom : 0, right: edges.contains(.trailing) ? length.trailing : 0))
        return container
    }
}

extension _FixedSizeLayout: _PrimitiveModifier {
    func _apply(to content: NSView, _ renderer: _Renderer) -> NSView {
        if horizontal {
            content.setContentHuggingPriority(.required, for: .horizontal)
            content.setContentCompressionResistancePriority(.required, for: .horizontal)
        }
        if vertical {
            content.setContentHuggingPriority(.required, for: .vertical)
            content.setContentCompressionResistancePriority(.required, for: .vertical)
        }
        return content
    }
}

extension _AspectRatioLayout: _PrimitiveModifier {
    func _apply(to content: NSView, _ renderer: _Renderer) -> NSView {
        guard let aspectRatio, aspectRatio > 0 else { return content }
        content.translatesAutoresizingMaskIntoConstraints = false
        content.widthAnchor.constraint(equalTo: content.heightAnchor, multiplier: aspectRatio).isActive = true
        return content
    }
}

extension _OverlayModifier: _PrimitiveModifier {
    func _apply(to content: NSView, _ renderer: _Renderer) -> NSView {
        let container = _FlippedView()
        _pinned(content, in: container)
        _aligned(renderer.render(overlay), in: container, alignment: alignment)
        return container
    }
}

extension _BackgroundModifier: _PrimitiveModifier {
    func _apply(to content: NSView, _ renderer: _Renderer) -> NSView {
        let container = _FlippedView()
        let background = renderer.render(self.background)
        background.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(background)
        NSLayoutConstraint.activate([
            background.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            background.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            background.topAnchor.constraint(equalTo: container.topAnchor),
            background.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
        _pinned(content, in: container)
        return container
    }
}

extension _BackgroundStyleModifier: _PrimitiveModifier {
    func _apply(to content: NSView, _ renderer: _Renderer) -> NSView {
        let container = _FlippedView()
        container.wantsLayer = true
        container.layer?.backgroundColor = _nsColor(style, renderer)?.cgColor
        _pinned(content, in: container)
        return container
    }
}

extension _ClipEffect: _PrimitiveModifier {
    func _apply(to content: NSView, _ renderer: _Renderer) -> NSView {
        let container = _FlippedView()
        container.wantsLayer = true
        container.layer?.masksToBounds = true
        if let rounded = shape as? RoundedRectangle {
            container.layer?.cornerRadius = rounded.cornerSize.width
        } else if shape is Capsule || shape is Circle {
            container.postsFrameChangedNotifications = true
            let layer = container.layer
            NotificationCenter.default.addObserver(forName: NSView.frameDidChangeNotification, object: container, queue: .main) { _ in
                layer?.cornerRadius = min(container.bounds.width, container.bounds.height) / 2
            }
        }
        _pinned(content, in: container)
        return container
    }
}

extension _BrightnessEffect: _PrimitiveModifier {
    func _apply(to content: NSView, _ renderer: _Renderer) -> NSView {
        content
    }
}

extension _AppearanceActionModifier: _PrimitiveModifier {
    func _apply(to content: NSView, _ renderer: _Renderer) -> NSView {
        let container = _FlippedView()
        container.onAppear = appear
        container.onDisappear = disappear
        _pinned(content, in: container)
        return container
    }
}

extension _TraitWritingModifier: _PrimitiveModifier {
    func _apply(to content: NSView, _ renderer: _Renderer) -> NSView {
        content
    }
}

extension AccessibilityAttachmentModifier: _PrimitiveModifier {
    func _apply(to content: NSView, _ renderer: _Renderer) -> NSView {
        if let label {
            content.setAccessibilityLabel(label.string)
        }
        if let hint {
            content.setAccessibilityHelp(hint.string)
        }
        if hidden {
            content.setAccessibilityElement(false)
        }
        return content
    }
}

extension _KeyboardShortcutModifier: _PrimitiveModifier {
    func _apply(to content: NSView, _ renderer: _Renderer) -> NSView {
        if let button = content as? NSButton {
            button.keyEquivalent = String(shortcut.key.character)
        }
        return content
    }
}

extension _FocusableModifier: _PrimitiveModifier {
    func _apply(to content: NSView, _ renderer: _Renderer) -> NSView { content }
}

extension _FocusedModifier: _PrimitiveModifier {
    func _apply(to content: NSView, _ renderer: _Renderer) -> NSView { content }
}

extension _FocusEffectModifier: _PrimitiveModifier {
    func _apply(to content: NSView, _ renderer: _Renderer) -> NSView {
        content.focusRingType = disabled ? .none : .default
        return content
    }
}
