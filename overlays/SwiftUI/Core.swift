// This source file is part of Darling.
//
// Copyright (C) 2026 Darling Developers
//
// SwiftUI for Darling, written from the public Swift interfaces of SwiftUI and SwiftUICore (declarations only)
// and the documentation. Types Apple declares @frozen keep the stored properties the interface lists, in its
// order, because programs built against the SDK lay those values out themselves; everything else is Darling's.
// Since macOS 15 Apple declares most of these types in SwiftUICore with "originally defined in SwiftUI"; here
// they are all in the module SwiftUI, which gives programs the same names.
//
// Views are rendered by NSHostingView into AppKit views (see AppKit.swift). This file: the view and modifier
// protocols, the result builder's view types, the environment, traits and the graph-input types that the
// protocols' underscored requirements name.

import Foundation
import os

// MARK: - Graph inputs and outputs

// SwiftUI's protocols name these in requirements that programs' conformances bind to the default
// implementations of. Darling's renderer works from the views' bodies instead, so these carry nothing.

/// A value in the view graph.
public struct _GraphValue<Value>: Equatable {
    @usableFromInline internal let index: Int

    @usableFromInline internal init(_ index: Int = 0) {
        self.index = index
    }

    public static func == (a: _GraphValue<Value>, b: _GraphValue<Value>) -> Bool {
        a.index == b.index
    }
}

public struct _GraphInputs {
    @usableFromInline internal init() {}
}

public struct _ViewInputs {
    @usableFromInline internal init() {}
}

public struct _ViewOutputs {
    @usableFromInline internal init() {}
}

public struct _ViewListInputs {
    @usableFromInline internal init() {}
}

public struct _ViewListOutputs {
    @usableFromInline internal init() {}
}

public struct _ViewListCountInputs {
    @usableFromInline internal init() {}
}

// MARK: - View

/// A part of an app's user interface.
@MainActor @preconcurrency
public protocol View {
    static func _makeView(view: _GraphValue<Self>, inputs: _ViewInputs) -> _ViewOutputs
    static func _makeViewList(view: _GraphValue<Self>, inputs: _ViewListInputs) -> _ViewListOutputs
    static func _viewListCount(inputs: _ViewListCountInputs) -> Int?
    associatedtype Body: View
    @ViewBuilder @MainActor @preconcurrency var body: Self.Body { get }
}

extension View {
    public static func _makeView(view: _GraphValue<Self>, inputs: _ViewInputs) -> _ViewOutputs {
        _ViewOutputs()
    }

    public static func _makeViewList(view: _GraphValue<Self>, inputs: _ViewListInputs) -> _ViewListOutputs {
        _ViewListOutputs()
    }

    public static func _viewListCount(inputs: _ViewListCountInputs) -> Int? {
        nil
    }
}

/// The body of a view that has none: a primitive view that the renderer draws itself.
extension Never: View {
    public typealias Body = Never
    public var body: Never {
        fatalError("Never has no body")
    }
}

/// A primitive view's body: it is drawn by the renderer, never asked for its body.
@usableFromInline
internal func _primitiveBody(_ type: Any.Type) -> Never {
    fatalError("\(type) is a primitive view and has no body")
}

// MARK: - Result builder

@resultBuilder
public struct ViewBuilder {
    public static func buildExpression<Content: View>(_ content: Content) -> Content { content }
    public static func buildBlock() -> EmptyView { EmptyView() }
    public static func buildBlock<Content: View>(_ content: Content) -> Content { content }
    public static func buildBlock<each Content: View>(_ content: repeat each Content) -> TupleView<(repeat each Content)> {
        TupleView((repeat each content))
    }
    public static func buildIf<Content: View>(_ content: Content?) -> Content? { content }
    public static func buildEither<TrueContent: View, FalseContent: View>(first: TrueContent) -> _ConditionalContent<TrueContent, FalseContent> {
        _ConditionalContent(storage: .trueContent(first))
    }
    public static func buildEither<TrueContent: View, FalseContent: View>(second: FalseContent) -> _ConditionalContent<TrueContent, FalseContent> {
        _ConditionalContent(storage: .falseContent(second))
    }
    public static func buildLimitedAvailability<Content: View>(_ content: Content) -> AnyView { AnyView(content) }
}

/// Apple's interfaces name the builder of View.body ContentBuilder; it builds views the same way.
public typealias ContentBuilder = ViewBuilder

extension Optional: View where Wrapped: View {
    public typealias Body = Never
    public var body: Never { _primitiveBody(Self.self) }
}

/// No view.
@frozen
public struct EmptyView: View {
    @inlinable public init() {}
    public typealias Body = Never
    public var body: Never { _primitiveBody(Self.self) }
}

/// Views in a tuple, as a block of the result builder makes them.
@frozen
public struct TupleView<T>: View {
    public var value: T

    @inlinable public init(_ value: T) {
        self.value = value
    }

    public typealias Body = Never
    public var body: Never { _primitiveBody(Self.self) }
}

/// One of two views, as `if`/`else` in a result builder makes it.
@frozen
public struct _ConditionalContent<TrueContent, FalseContent> {
    @frozen
    public enum Storage {
        case trueContent(TrueContent)
        case falseContent(FalseContent)
    }

    public let storage: _ConditionalContent<TrueContent, FalseContent>.Storage
}

extension _ConditionalContent: View where TrueContent: View, FalseContent: View {
    @usableFromInline
    internal init(storage: _ConditionalContent<TrueContent, FalseContent>.Storage) {
        self.storage = storage
    }

    public typealias Body = Never
    public var body: Never { _primitiveBody(Self.self) }
}

/// A view whose type is erased.
@frozen
public struct AnyView: View {
    @usableFromInline internal var storage: AnyViewStorageBase

    public init<V: View>(_ view: V) {
        storage = AnyViewStorage(view)
    }

    public typealias Body = Never
    public var body: Never { _primitiveBody(Self.self) }
}

@usableFromInline
internal class AnyViewStorageBase {
    internal var view: Any { fatalError() }
}

internal final class AnyViewStorage<V: View>: AnyViewStorageBase {
    let wrapped: V
    init(_ view: V) { wrapped = view }
    override var view: Any { wrapped }
}

// MARK: - Modifiers

/// Something that changes a view.
@MainActor @preconcurrency
public protocol ViewModifier {
    static func _makeView(modifier: _GraphValue<Self>, inputs: _ViewInputs, body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs) -> _ViewOutputs
    static func _makeViewList(modifier: _GraphValue<Self>, inputs: _ViewListInputs, body: @escaping (_Graph, _ViewListInputs) -> _ViewListOutputs) -> _ViewListOutputs
    static func _viewListCount(inputs: _ViewListCountInputs, body: (_ViewListCountInputs) -> Int?) -> Int?
    associatedtype Body: View
    @ViewBuilder @MainActor @preconcurrency func body(content: Self.Content) -> Self.Body
    typealias Content = _ViewModifier_Content<Self>
}

public struct _Graph {
    @usableFromInline internal init() {}
}

extension ViewModifier {
    public static func _makeView(modifier: _GraphValue<Self>, inputs: _ViewInputs, body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs) -> _ViewOutputs {
        _ViewOutputs()
    }

    public static func _makeViewList(modifier: _GraphValue<Self>, inputs: _ViewListInputs, body: @escaping (_Graph, _ViewListInputs) -> _ViewListOutputs) -> _ViewListOutputs {
        _ViewListOutputs()
    }

    public static func _viewListCount(inputs: _ViewListCountInputs, body: (_ViewListCountInputs) -> Int?) -> Int? {
        nil
    }
}

extension ViewModifier where Body == Never {
    public func body(content: Content) -> Never {
        _primitiveBody(Self.self)
    }
}

/// The view a modifier's body is given: the view it modifies.
public struct _ViewModifier_Content<Modifier: ViewModifier>: View {
    internal let render: @MainActor () -> Any

    internal init(_ render: @escaping @MainActor () -> Any) {
        self.render = render
    }

    public typealias Body = Never
    public var body: Never { _primitiveBody(Self.self) }
}

/// A view with a modifier applied to it.
@frozen
public struct ModifiedContent<Content, Modifier> {
    public var content: Content
    public var modifier: Modifier

    @inlinable public init(content: Content, modifier: Modifier) {
        self.content = content
        self.modifier = modifier
    }
}

extension ModifiedContent: View where Content: View, Modifier: ViewModifier {
    public typealias Body = Never
    public var body: Never { _primitiveBody(Self.self) }
}

extension ModifiedContent: ViewModifier where Content: ViewModifier, Modifier: ViewModifier {
    public typealias Body = Never
}

extension View {
    @inlinable
    public func modifier<T>(_ modifier: T) -> ModifiedContent<Self, T> {
        ModifiedContent(content: self, modifier: modifier)
    }
}

// MARK: - Environment

/// A key of a value in the environment.
public protocol EnvironmentKey {
    associatedtype Value
    static var defaultValue: Self.Value { get }
    static func _valuesEqual(_ lhs: Self.Value, _ rhs: Self.Value) -> Bool
}

extension EnvironmentKey {
    public static func _valuesEqual(_ lhs: Self.Value, _ rhs: Self.Value) -> Bool {
        false
    }
}

extension EnvironmentKey where Value: Equatable {
    public static func _valuesEqual(_ lhs: Self.Value, _ rhs: Self.Value) -> Bool {
        lhs == rhs
    }
}

/// The values views inherit from the views that contain them.
public struct EnvironmentValues: CustomStringConvertible {
    internal var values: [ObjectIdentifier: Any] = [:]

    public init() {}

    public subscript<K: EnvironmentKey>(key: K.Type) -> K.Value {
        get { values[ObjectIdentifier(key)] as? K.Value ?? K.defaultValue }
        set { values[ObjectIdentifier(key)] = newValue }
    }

    public var description: String {
        "EnvironmentValues(\(values.count) values)"
    }
}

internal struct ColorSchemeKey: EnvironmentKey {
    static var defaultValue: ColorScheme { .light }
}

internal struct LineSpacingKey: EnvironmentKey {
    static var defaultValue: CGFloat { 0 }
}

internal struct LineLimitKey: EnvironmentKey {
    static var defaultValue: Int? { nil }
}

internal struct MinimumScaleFactorKey: EnvironmentKey {
    static var defaultValue: CGFloat { 1 }
}

internal struct MultilineTextAlignmentKey: EnvironmentKey {
    static var defaultValue: TextAlignment { .leading }
}

extension EnvironmentValues {
    public var colorScheme: ColorScheme {
        get { self[ColorSchemeKey.self] }
        set { self[ColorSchemeKey.self] = newValue }
    }

    public var lineSpacing: CGFloat {
        get { self[LineSpacingKey.self] }
        set { self[LineSpacingKey.self] = newValue }
    }

    public var lineLimit: Int? {
        get { self[LineLimitKey.self] }
        set { self[LineLimitKey.self] = newValue }
    }

    public var minimumScaleFactor: CGFloat {
        get { self[MinimumScaleFactorKey.self] }
        set { self[MinimumScaleFactorKey.self] = newValue }
    }

    public var multilineTextAlignment: TextAlignment {
        get { self[MultilineTextAlignmentKey.self] }
        set { self[MultilineTextAlignmentKey.self] = newValue }
    }
}

/// The light or dark appearance.
public enum ColorScheme: CaseIterable, Sendable {
    case light
    case dark
}

/// How lines of text are aligned.
@frozen
public enum TextAlignment: Hashable, CaseIterable {
    case leading
    case center
    case trailing
}

/// A property that the view graph updates (Environment, FocusState).
public protocol DynamicProperty {
    mutating func update()
}

extension DynamicProperty {
    public mutating func update() {}
}

/// A value read from the environment, as the property wrapper `@Environment`.
@frozen @propertyWrapper
public struct Environment<Value>: DynamicProperty {
    @usableFromInline @frozen
    internal enum Content: @unchecked Sendable {
        case keyPath(KeyPath<EnvironmentValues, Value>)
        case value(Value)
    }

    @usableFromInline internal var content: Environment<Value>.Content

    @inlinable public init(_ keyPath: KeyPath<EnvironmentValues, Value>) {
        content = .keyPath(keyPath)
    }

    @inlinable public var wrappedValue: Value {
        switch content {
        case let .value(value):
            return value
        case let .keyPath(keyPath):
            // Read outside of a view's update: the default environment.
            return EnvironmentValues()[keyPath: keyPath]
        }
    }
}

/// A modifier that writes a value into the environment of the view it modifies.
@frozen
public struct _EnvironmentKeyWritingModifier<Value>: ViewModifier, _GraphInputsModifier {
    public var keyPath: WritableKeyPath<EnvironmentValues, Value>
    public var value: Value

    @inlinable public init(keyPath: WritableKeyPath<EnvironmentValues, Value>, value: Value) {
        self.keyPath = keyPath
        self.value = value
    }

    public static func _makeInputs(modifier: _GraphValue<Self>, inputs: inout _GraphInputs) {}
    public typealias Body = Never
}

public protocol _GraphInputsModifier {
    static func _makeInputs(modifier: _GraphValue<Self>, inputs: inout _GraphInputs)
}

extension View {
    @inlinable
    public func environment<V>(_ keyPath: WritableKeyPath<EnvironmentValues, V>, _ value: V) -> some View {
        modifier(_EnvironmentKeyWritingModifier(keyPath: keyPath, value: value))
    }
}

// MARK: - Traits

/// A key of a value that a view gives the view that lays it out.
public protocol _ViewTraitKey {
    associatedtype Value
    static var defaultValue: Self.Value { get }
}

/// The layout priority of a view.
@usableFromInline
internal struct LayoutPriorityTraitKey: _ViewTraitKey {
    @inlinable internal static var defaultValue: Double { 0.0 }
    @usableFromInline internal typealias Value = Double
}

/// A modifier that sets a trait of the view it modifies.
@frozen
public struct _TraitWritingModifier<Trait> where Trait: _ViewTraitKey {
    public let value: Trait.Value

    @inlinable public init(value: Trait.Value) {
        self.value = value
    }
}

extension _TraitWritingModifier: ViewModifier {
    public typealias Body = Never
}

extension View {
    @inlinable
    public func layoutPriority(_ value: Double) -> some View {
        modifier(_TraitWritingModifier<LayoutPriorityTraitKey>(value: value))
    }
}

// MARK: - Logging

/// Where SwiftUI reports misuse it can recover from ("runtime issues").
@usableFromInline
internal enum Log {
    @usableFromInline
    internal static var runtimeIssuesLog: OSLog {
        OSLog(subsystem: "com.apple.runtime-issues", category: "SwiftUI")
    }
}
