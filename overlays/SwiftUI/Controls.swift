// This source file is part of Darling.
//
// Copyright (C) 2026 Darling Developers
//
// SwiftUI for Darling: bindings, focus, buttons, keyboard shortcuts and accessibility. See Core.swift.

import AppKit

// MARK: - Transactions and bindings

/// The context of a change of state (its animation, for example).
@frozen
public struct Transaction {
    @usableFromInline internal var plist: PropertyList

    @inlinable public init() {
        plist = PropertyList()
    }
}

/// A list of typed properties.
@usableFromInline @frozen
internal struct PropertyList: CustomStringConvertible {
    @usableFromInline
    internal class Element: CustomStringConvertible {
        @usableFromInline internal var description: String { "Element" }
    }

    @usableFromInline internal var elements: PropertyList.Element?

    @inlinable internal init() {
        elements = nil
    }

    @usableFromInline internal var description: String { "PropertyList" }
}

/// Where a binding reads and writes its value.
open class AnyLocationBase: @unchecked Sendable {
    internal init() {}
}

open class AnyLocation<Value>: AnyLocationBase, @unchecked Sendable {
    internal override init() {}

    internal func get() -> Value { fatalError("abstract") }
    internal func set(_ value: Value) { fatalError("abstract") }
}

internal final class StoredLocation<Value>: AnyLocation<Value>, @unchecked Sendable {
    private var value: Value
    private let lock = NSLock()

    init(_ value: Value) {
        self.value = value
    }

    override func get() -> Value {
        lock.lock()
        defer { lock.unlock() }
        return value
    }

    override func set(_ newValue: Value) {
        lock.lock()
        value = newValue
        lock.unlock()
    }
}

internal final class FunctionLocation<Value>: AnyLocation<Value>, @unchecked Sendable {
    private let getter: () -> Value
    private let setter: (Value) -> Void

    init(get: @escaping () -> Value, set: @escaping (Value) -> Void) {
        getter = get
        setter = set
    }

    override func get() -> Value { getter() }
    override func set(_ value: Value) { setter(value) }
}

/// A value read and written somewhere else.
@frozen @propertyWrapper @dynamicMemberLookup
public struct Binding<Value> {
    public var transaction: Transaction
    @usableFromInline internal var location: AnyLocation<Value>
    @usableFromInline internal var _value: Value

    internal init(location: AnyLocation<Value>) {
        self.transaction = Transaction()
        self.location = location
        self._value = location.get()
    }

    public init(get: @escaping () -> Value, set: @escaping (Value) -> Void) {
        self.init(location: FunctionLocation(get: get, set: set))
    }

    public static func constant(_ value: Value) -> Binding<Value> {
        Binding(get: { value }, set: { _ in })
    }

    public var wrappedValue: Value {
        get { location.get() }
        nonmutating set { location.set(newValue) }
    }

    public var projectedValue: Binding<Value> {
        self
    }

    public subscript<Subject>(dynamicMember keyPath: WritableKeyPath<Value, Subject>) -> Binding<Subject> {
        let location = self.location
        return Binding<Subject>(get: { location.get()[keyPath: keyPath] },
                                set: { var value = location.get(); value[keyPath: keyPath] = $0; location.set(value) })
    }
}

// MARK: - Focus

/// Which view has the keyboard focus, as the property wrapper `@FocusState`.
@frozen @propertyWrapper
public struct FocusState<Value>: DynamicProperty where Value: Hashable {
    /// A binding to a FocusState, given to `focused(_:equals:)`.
    @frozen @propertyWrapper
    public struct Binding {
        private var _binding: SwiftUI.Binding<Value>

        internal init(_ binding: SwiftUI.Binding<Value>) {
            _binding = binding
        }

        public var wrappedValue: Value {
            get { _binding.wrappedValue }
            nonmutating set { _binding.wrappedValue = newValue }
        }

        public var projectedValue: FocusState<Value>.Binding {
            self
        }

        internal var location: AnyLocation<Value> {
            _binding.location
        }
    }

    @usableFromInline internal var value: Value
    @usableFromInline internal var location: AnyLocation<Value>?
    @usableFromInline internal var resetValue: Value

    internal init(initial: Value) {
        value = initial
        resetValue = initial
        location = StoredLocation(initial)
    }

    public init() where Value == Bool {
        self.init(initial: false)
    }

    public init<T>() where Value == T?, T: Hashable {
        self.init(initial: nil)
    }

    public var wrappedValue: Value {
        get { location?.get() ?? value }
        nonmutating set { location?.set(newValue) }
    }

    public var projectedValue: FocusState<Value>.Binding {
        let location = self.location ?? StoredLocation(value)
        return Binding(SwiftUI.Binding(location: location))
    }
}

internal struct _FocusableModifier: ViewModifier {
    let isFocusable: Bool
    typealias Body = Never
}

internal struct _FocusedModifier<Value: Hashable>: ViewModifier {
    let binding: FocusState<Value>.Binding
    let value: Value
    typealias Body = Never
}

internal struct _FocusEffectModifier: ViewModifier {
    let disabled: Bool
    typealias Body = Never
}

extension View {
    public func focusable(_ isFocusable: Bool = true) -> some View {
        modifier(_FocusableModifier(isFocusable: isFocusable))
    }

    public func focused<Value>(_ binding: FocusState<Value>.Binding, equals value: Value) -> some View where Value: Hashable {
        modifier(_FocusedModifier(binding: binding, value: value))
    }

    public func focusEffectDisabled(_ disabled: Bool = true) -> some View {
        modifier(_FocusEffectModifier(disabled: disabled))
    }
}

// MARK: - Buttons

/// A control that runs an action when the user clicks it.
public struct Button<Label>: View where Label: View {
    internal let action: @MainActor () -> Void
    internal let label: Label

    public init(action: @escaping @MainActor () -> Void, @ViewBuilder label: () -> Label) {
        self.action = action
        self.label = label()
    }

    public typealias Body = Never
    public var body: Never { _primitiveBody(Self.self) }
}

extension Button where Label == Text {
    public init(_ titleKey: LocalizedStringKey, action: @escaping @MainActor () -> Void) {
        self.init(action: action) { Text(titleKey) }
    }
}

/// What a button style is given: the label and a way to run the action.
public struct PrimitiveButtonStyleConfiguration {
    public struct Label: View {
        internal let render: @MainActor () -> Any
        public typealias Body = Never
        public var body: Never { _primitiveBody(Self.self) }
    }

    public let label: PrimitiveButtonStyleConfiguration.Label
    internal let action: @MainActor () -> Void

    @MainActor public func trigger() {
        action()
    }
}

/// How a button looks and behaves.
@MainActor @preconcurrency
public protocol PrimitiveButtonStyle {
    associatedtype Body: View
    @ViewBuilder func makeBody(configuration: Self.Configuration) -> Self.Body
    typealias Configuration = PrimitiveButtonStyleConfiguration
}

/// A button that shows its label only, without a bezel.
public struct PlainButtonStyle: PrimitiveButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
    }
}

internal struct _ButtonStyleModifier<Style: PrimitiveButtonStyle>: ViewModifier {
    let style: Style
    typealias Body = Never
}

extension View {
    public func buttonStyle<S>(_ style: S) -> some View where S: PrimitiveButtonStyle {
        modifier(_ButtonStyleModifier(style: style))
    }
}

// MARK: - Keyboard shortcuts

/// Modifier keys.
@frozen
public struct EventModifiers: OptionSet {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let capsLock = EventModifiers(rawValue: 1 << 0)
    public static let shift = EventModifiers(rawValue: 1 << 1)
    public static let control = EventModifiers(rawValue: 1 << 2)
    public static let option = EventModifiers(rawValue: 1 << 3)
    public static let command = EventModifiers(rawValue: 1 << 4)
    public static let numericPad = EventModifiers(rawValue: 1 << 5)
    public static let function = EventModifiers(rawValue: 1 << 6)
    public static let all = EventModifiers(rawValue: 0x7f)
}

/// A key.
public struct KeyEquivalent: Sendable {
    public var character: Character

    public init(_ character: Character) {
        self.character = character
    }

    public static let `return` = KeyEquivalent("\r")
    public static let escape = KeyEquivalent("\u{1b}")
    public static let space = KeyEquivalent(" ")
    public static let tab = KeyEquivalent("\t")
}

/// A key with modifiers that triggers a control.
public struct KeyboardShortcut: Sendable {
    public var key: KeyEquivalent
    public var modifiers: EventModifiers

    public init(_ key: KeyEquivalent, modifiers: EventModifiers = .command) {
        self.key = key
        self.modifiers = modifiers
    }

    /// Return, the default button of a window.
    public static let defaultAction = KeyboardShortcut(.return, modifiers: [])
    /// Escape, the cancel button of a window.
    public static let cancelAction = KeyboardShortcut(.escape, modifiers: [])
}

internal struct _KeyboardShortcutModifier: ViewModifier {
    let shortcut: KeyboardShortcut
    typealias Body = Never
}

extension View {
    public func keyboardShortcut(_ shortcut: KeyboardShortcut) -> some View {
        modifier(_KeyboardShortcutModifier(shortcut: shortcut))
    }
}

// MARK: - Accessibility

/// What kind of element a view is to assistive technologies.
public struct AccessibilityTraits: OptionSet, Sendable {
    public let rawValue: UInt64

    public init(rawValue: UInt64) {
        self.rawValue = rawValue
    }

    public static let isButton = AccessibilityTraits(rawValue: 1 << 0)
    public static let isHeader = AccessibilityTraits(rawValue: 1 << 1)
    public static let isSelected = AccessibilityTraits(rawValue: 1 << 2)
    public static let isLink = AccessibilityTraits(rawValue: 1 << 3)
    public static let isImage = AccessibilityTraits(rawValue: 1 << 4)
    public static let isStaticText = AccessibilityTraits(rawValue: 1 << 5)
}

/// The accessibility label, hint, traits and visibility given to a view.
public struct AccessibilityAttachmentModifier: ViewModifier {
    internal var label: Text?
    internal var hint: Text?
    internal var traits: AccessibilityTraits = []
    internal var hidden = false

    internal init() {}

    public typealias Body = Never
}

extension View {
    public func accessibilityLabel(_ label: Text) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        var attachment = AccessibilityAttachmentModifier()
        attachment.label = label
        return ModifiedContent(content: self, modifier: attachment)
    }

    public func accessibilityHint(_ hint: Text) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        var attachment = AccessibilityAttachmentModifier()
        attachment.hint = hint
        return ModifiedContent(content: self, modifier: attachment)
    }

    public func accessibilityAddTraits(_ traits: AccessibilityTraits) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        var attachment = AccessibilityAttachmentModifier()
        attachment.traits = traits
        return ModifiedContent(content: self, modifier: attachment)
    }

    public func accessibilityHidden(_ hidden: Bool) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        var attachment = AccessibilityAttachmentModifier()
        attachment.hidden = hidden
        return ModifiedContent(content: self, modifier: attachment)
    }
}

extension ModifiedContent where Modifier == AccessibilityAttachmentModifier {
    /// Adds the hint to the accessibility attachment the view already has.
    public func accessibilityHint(_ hint: Text) -> ModifiedContent<Content, AccessibilityAttachmentModifier> {
        var copy = self
        copy.modifier.hint = hint
        return copy
    }

    public func accessibilityLabel(_ label: Text) -> ModifiedContent<Content, AccessibilityAttachmentModifier> {
        var copy = self
        copy.modifier.label = label
        return copy
    }
}
