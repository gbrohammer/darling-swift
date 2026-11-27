// This source file is part of Darling.
//
// Copyright (C) 2026 Darling Developers
//
// AppIntents, written for Darling from the framework's public Swift interface (declarations only) and
// documentation: the protocols, types and defaults an app needs to declare its intents, app enums and app
// shortcuts (Siri and Shortcuts integration). Darling has no Siri, Shortcuts or Spotlight, so nothing ever
// runs an intent: the types hold what the app gives them, defaults are those the documentation gives, and
// registering shortcuts does nothing. Only the part of the framework that Microsoft Teams uses is here.
//
// Built with library evolution, like macOS's, so programs reach the types and protocols through their
// descriptors and metadata; the protocols' requirements, base protocols, associated types and constraints
// are the interface's, as the names programs bind to encode them.

import Foundation

// MARK: - Identity and display

/// A type with an identifier that stays the same across versions of the app.
public protocol PersistentlyIdentifiable {
    static var persistentIdentifier: String { get }
}

extension PersistentlyIdentifiable {
    public static var persistentIdentifier: String { String(reflecting: Self.self) }
}

/// How a type is named to the user.
public struct TypeDisplayRepresentation: ExpressibleByStringLiteral {
    public var name: LocalizedStringResource
    public var numericFormat: LocalizedStringResource?
    public var synonyms: [LocalizedStringResource]

    public init(name: LocalizedStringResource, numericFormat: LocalizedStringResource? = nil) {
        self.init(name: name, numericFormat: numericFormat, synonyms: [])
    }

    public init(name: LocalizedStringResource, numericFormat: LocalizedStringResource? = nil, synonyms: [LocalizedStringResource] = []) {
        self.name = name
        self.numericFormat = numericFormat
        self.synonyms = synonyms
    }

    public init(stringLiteral value: String) {
        self.init(name: LocalizedStringResource(stringLiteral: value))
    }
}

public protocol TypeDisplayRepresentable {
    static var typeDisplayRepresentation: TypeDisplayRepresentation { get }
}

/// How a value is shown to the user: a title, and optionally a subtitle and an image.
public struct DisplayRepresentation: ExpressibleByStringLiteral, Equatable {
    /// An image shown with a value: a system symbol or an image of the app's bundle.
    public struct Image: Equatable {
        internal enum Source: Equatable {
            case systemName(String)
            case named(String)
            case url(URL)
            case data(Data)
        }

        internal let source: Source
        public let isTemplate: Bool

        public init(systemName: String, isTemplate: Bool = true) {
            self.source = .systemName(systemName)
            self.isTemplate = isTemplate
        }

        public init(named name: String, isTemplate: Bool = false) {
            self.source = .named(name)
            self.isTemplate = isTemplate
        }

        public init(url: URL, isTemplate: Bool = false) {
            self.source = .url(url)
            self.isTemplate = isTemplate
        }

        public init(data: Data, isTemplate: Bool = false) {
            self.source = .data(data)
            self.isTemplate = isTemplate
        }
    }

    public var title: LocalizedStringResource
    public var subtitle: LocalizedStringResource?
    public var image: Image?
    public var synonyms: [LocalizedStringResource]

    public init(title: LocalizedStringResource, subtitle: LocalizedStringResource? = nil, image: Image? = nil) {
        self.init(title: title, subtitle: subtitle, image: image, synonyms: [])
    }

    public init(title: LocalizedStringResource, subtitle: LocalizedStringResource? = nil, image: Image? = nil, synonyms: [LocalizedStringResource] = []) {
        self.title = title
        self.subtitle = subtitle
        self.image = image
        self.synonyms = synonyms
    }

    public init(stringLiteral value: String) {
        self.init(title: LocalizedStringResource(stringLiteral: value))
    }
}

/// A type with a fixed set of values, each shown to the user its own way.
public protocol CaseDisplayRepresentable: CustomLocalizedStringResourceConvertible, CaseIterable, Hashable {
    static var caseDisplayRepresentations: [Self: DisplayRepresentation] { get }
}

extension CaseDisplayRepresentable {
    /// The title the value is shown with.
    public var localizedStringResource: LocalizedStringResource {
        Self.caseDisplayRepresentations[self]?.title ?? LocalizedStringResource(stringLiteral: String(describing: self))
    }
}

public protocol StaticDisplayRepresentable: CaseDisplayRepresentable, TypeDisplayRepresentable {
}

// MARK: - Values and resolvers

/// Something that turns the user's input into a value.
public protocol Resolver {
}

/// How the values of a type are resolved from the user's input.
public protocol ResolverSpecification: Hashable, Sendable, Sequence where Self.Element == any Resolver {
    associatedtype Output: _IntentValue
}

/// A type an intent's parameter or result can have.
@_alwaysEmitConformanceMetadata
public protocol _IntentValue {
    associatedtype ValueType: _IntentValue = Self
    associatedtype UnwrappedType: _IntentValue = Self
    associatedtype Specification: ResolverSpecification
    static var defaultResolverSpecification: Self.Specification { get }
}

/// A type of the app whose values intents take and return.
public protocol AppValue: PersistentlyIdentifiable, TypeDisplayRepresentable, _IntentValue, Sendable {
}

/// An enumeration of the app whose cases intents take and return.
public protocol AppEnum: AppValue, StaticDisplayRepresentable, RawRepresentable where Self.RawValue: LosslessStringConvertible {
}

/// The resolution of an app enum: its cases are the values; there is nothing to resolve them with in Darling.
internal struct _CaseResolverSpecification<Output: _IntentValue>: ResolverSpecification {
    func makeIterator() -> IndexingIterator<[any Resolver]> {
        return [any Resolver]().makeIterator()
    }
}

extension AppEnum {
    public static var defaultResolverSpecification: some ResolverSpecification {
        _CaseResolverSpecification<Self>()
    }
}

// MARK: - Intents

public protocol _SupportsAppDependencies {
}

/// The text that explains an intent to the user.
public struct IntentDescription: ExpressibleByStringLiteral {
    public var descriptionText: LocalizedStringResource
    public var categoryName: LocalizedStringResource?
    public var searchKeywords: [LocalizedStringResource]
    public var resultValueName: LocalizedStringResource?

    public init(_ descriptionText: LocalizedStringResource, categoryName: LocalizedStringResource? = nil, searchKeywords: [LocalizedStringResource] = []) {
        self.init(descriptionText, categoryName: categoryName, searchKeywords: searchKeywords, resultValueName: nil)
    }

    public init(_ descriptionText: LocalizedStringResource, categoryName: LocalizedStringResource? = nil, searchKeywords: [LocalizedStringResource] = [], resultValueName: LocalizedStringResource?) {
        self.descriptionText = descriptionText
        self.categoryName = categoryName
        self.searchKeywords = searchKeywords
        self.resultValueName = resultValueName
    }

    public init(stringLiteral value: String) {
        self.init(LocalizedStringResource(stringLiteral: value))
    }
}

/// Whether running an intent needs the device unlocked.
public enum IntentAuthenticationPolicy: Sendable {
    case alwaysAllowed
    case requiresAuthentication
    case requiresLocalDeviceAuthentication
}

/// Where an intent runs: in the background, or with the app in the foreground.
public struct IntentModes: OptionSet, Hashable, Equatable, Sendable {
    /// When the app comes to the foreground for an intent.
    public struct ForegroundMode: Hashable, Equatable, Sendable {
        internal let value: Int

        public static var immediate: ForegroundMode { ForegroundMode(value: 1 << 2) }
        public static var deferred: ForegroundMode { ForegroundMode(value: 1 << 3) }
        public static var dynamic: ForegroundMode { ForegroundMode(value: 1 << 4) }
    }

    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static var background: IntentModes { IntentModes(rawValue: 1 << 0) }
    public static var foreground: IntentModes { IntentModes(rawValue: 1 << 1) }

    public static func foreground(_ foregroundMode: ForegroundMode) -> IntentModes {
        IntentModes(rawValue: IntentModes.foreground.rawValue | foregroundMode.value)
    }
}

/// The summary an intent's parameters are shown with.
public protocol ParameterSummary {
    associatedtype Intent: AppIntent
}

/// An action of the app that the system (Siri, Shortcuts, Spotlight) can run.
@_alwaysEmitConformanceMetadata
public protocol AppIntent: PersistentlyIdentifiable, _SupportsAppDependencies, Sendable {
    associatedtype PerformResult: IntentResult
    static var title: LocalizedStringResource { get }
    static var openAppWhenRun: Bool { get }
    static var supportedModes: IntentModes { get }
    static var authenticationPolicy: IntentAuthenticationPolicy { get }
    static var isDiscoverable: Bool { get }
    associatedtype SummaryContent: ParameterSummary
    static var parameterSummary: Self.SummaryContent { get }
    static var description: IntentDescription? { get }
    func perform() async throws -> Self.PerformResult
    init()
}

extension AppIntent {
    public typealias Parameter = IntentParameter
    public typealias Summary = IntentParameterSummary<Self>

    public static var openAppWhenRun: Bool { false }
    public static var authenticationPolicy: IntentAuthenticationPolicy { .alwaysAllowed }
    public static var description: IntentDescription? { nil }
    public static var persistentIdentifier: String { String(reflecting: Self.self) }
    public static var isDiscoverable: Bool { true }
    public static var supportedModes: IntentModes { openAppWhenRun ? .foreground : .background }

    public static var parameterSummary: some ParameterSummary {
        IntentParameterSummary<Self>()
    }
}

// MARK: - Results

/// What running an intent gives back.
public protocol IntentResult: Sendable {
    associatedtype Value: _IntentValue = Never
    associatedtype Snippet = Never
    associatedtype Dialog = Never
    var value: Self.Value? { get }
    associatedtype OpensAppIntent: AppIntent = Never
}

/// The result of an intent: a value, a dialog, an intent to open, a snippet.
public struct IntentResultContainer<Value, OpensAppIntent, Snippet, Dialog>: IntentResult, @unchecked Sendable
    where Value: _IntentValue, OpensAppIntent: AppIntent {
    public var value: Value?
    public var dialog: IntentDialog?
    public var opensIntent: OpensAppIntent?
    public var activityIdentifier: String?

    internal init(value: Value? = nil, dialog: IntentDialog? = nil, opensIntent: OpensAppIntent? = nil) {
        self.value = value
        self.dialog = dialog
        self.opensIntent = opensIntent
        self.activityIdentifier = nil
    }
}

extension IntentResult {
    /// A result with nothing in it.
    public static func result() -> Self where Self == IntentResultContainer<Never, Never, Never, Never> {
        IntentResultContainer()
    }
}

// Never stands for "none" in the generic parameters of results and intents.
extension Never: _IntentValue {
    public typealias Specification = _CaseResolverSpecificationOfNever
    public static var defaultResolverSpecification: _CaseResolverSpecificationOfNever { _CaseResolverSpecificationOfNever() }
}

/// The resolution of `Never`, which has no values.
public struct _CaseResolverSpecificationOfNever: ResolverSpecification {
    public typealias Output = Never
    public func makeIterator() -> IndexingIterator<[any Resolver]> {
        return [any Resolver]().makeIterator()
    }
}

extension Never: ParameterSummary {
    public typealias Intent = Never
}

extension Never: AppIntent {
    public typealias PerformResult = IntentResultContainer<Never, Never, Never, Never>
    public typealias SummaryContent = Never
    public static var title: LocalizedStringResource { LocalizedStringResource(stringLiteral: "") }
    public static var parameterSummary: Never { fatalError("Never has no parameter summary") }
    public init() { fatalError("Never has no values") }
    public func perform() async throws -> IntentResultContainer<Never, Never, Never, Never> { switch self {} }
}

// MARK: - Parameters

/// What Siri says when it asks the user something.
public struct IntentDialog: ExpressibleByStringInterpolation, Sendable {
    public typealias StringInterpolation = String.LocalizationValue.StringInterpolation

    public let full: LocalizedStringResource
    public let supporting: LocalizedStringResource
    public let systemImageName: String?

    public init(_ string: LocalizedStringResource) {
        self.init(full: string, supporting: string)
    }

    public init(full: LocalizedStringResource, supporting: LocalizedStringResource) {
        self.full = full
        self.supporting = supporting
        self.systemImageName = nil
    }

    public init(full: LocalizedStringResource, systemImageName: String) {
        self.full = full
        self.supporting = full
        self.systemImageName = systemImageName
    }

    public init(full: LocalizedStringResource, supporting: LocalizedStringResource, systemImageName: String) {
        self.full = full
        self.supporting = supporting
        self.systemImageName = systemImageName
    }

    public init(stringLiteral value: String) {
        self.init(LocalizedStringResource(stringLiteral: value))
    }

    public init(stringInterpolation: String.LocalizationValue.StringInterpolation) {
        self.init(LocalizedStringResource(String.LocalizationValue(stringInterpolation: stringInterpolation)))
    }
}

/// Whether a parameter takes the result of the intent before it in a shortcut.
public enum InputConnectionBehavior {
    case `default`
    case never
    case connectToPreviousIntentResult
}

/// A parameter of an intent, as the property wrapper `@Parameter`.
@propertyWrapper
public final class IntentParameter<Value>: @unchecked Sendable where Value: _IntentValue, Value: Sendable {
    public let title: LocalizedStringResource
    public let description: LocalizedStringResource?
    internal let lock = NSLock()
    internal var storage: Any?

    internal init(title: LocalizedStringResource, description: LocalizedStringResource?, defaultValue: Any?) {
        self.title = title
        self.description = description
        self.storage = defaultValue
    }

    /// The parameter's value; reading a parameter that has none is a programming error unless it is optional.
    public final var wrappedValue: Value {
        get {
            lock.lock()
            let current = storage
            lock.unlock()
            if let value = current as? Value {
                return value
            }
            if let none = (Optional<Any>.none as Any) as? Value {
                return none
            }
            fatalError("The parameter \"\(String(localized: title))\" has no value")
        }
        set {
            lock.lock()
            storage = newValue
            lock.unlock()
        }
    }

    public final var projectedValue: IntentParameter<Value> {
        self
    }
}

extension IntentParameter where Value.ValueType: AppEnum {
    public convenience init(title: LocalizedStringResource, description: LocalizedStringResource? = nil,
                            default defaultValue: _const Value.UnwrappedType? = nil,
                            requestValueDialog: IntentDialog? = nil, requestDisambiguationDialog: IntentDialog? = nil,
                            inputConnectionBehavior: _const InputConnectionBehavior = .default,
                            supportedValues: [Value.ValueType] = Array(Value.ValueType.allCases)) {
        self.init(title: title, description: description, defaultValue: defaultValue)
    }
}

/// The summary of an intent's parameters, with the parameters in it.
public struct ParameterSummaryString<Intent>: ExpressibleByStringInterpolation where Intent: AppIntent {
    public struct StringInterpolation: StringInterpolationProtocol {
        internal var text = ""
        internal var parameters: [PartialKeyPath<Intent>] = []

        public init(literalCapacity: Int, interpolationCount: Int) {
            text.reserveCapacity(literalCapacity)
        }

        public mutating func appendLiteral(_ literal: String) {
            text += literal
        }

        public mutating func appendInterpolation<ValueType, Subject>(_ subject: Subject)
            where ValueType: _IntentValue, ValueType: Sendable, Subject: KeyPath<Intent, IntentParameter<ValueType>> {
            text += "${\(parameters.count)}"
            parameters.append(subject)
        }
    }

    internal let text: String
    internal let parameters: [PartialKeyPath<Intent>]

    public init(_ value: String) {
        self.text = value
        self.parameters = []
    }

    public init(stringLiteral value: String) {
        self.init(value)
    }

    public init(stringInterpolation: StringInterpolation) {
        self.text = stringInterpolation.text
        self.parameters = stringInterpolation.parameters
    }
}

/// An intent's parameter summary: the summary string and the table it is localized from.
public struct IntentParameterSummary<Intent>: ParameterSummary where Intent: AppIntent {
    internal let string: ParameterSummaryString<Intent>?
    internal let table: String?

    public init(_ string: ParameterSummaryString<Intent>, table: String? = nil) {
        self.string = string
        self.table = table
    }

    public init() {
        self.string = nil
        self.table = nil
    }
}

// MARK: - App shortcuts

/// A part of a shortcut's phrase that the system fills in.
public enum AppShortcutPhraseToken {
    case applicationName
}

/// A phrase the user says to run a shortcut; it names the app with `\(.applicationName)`.
public struct AppShortcutPhrase<Intent>: ExpressibleByStringInterpolation where Intent: AppIntent {
    public struct StringInterpolation: StringInterpolationProtocol {
        internal var text = ""

        public init(literalCapacity: Int, interpolationCount: Int) {
            text.reserveCapacity(literalCapacity)
        }

        public mutating func appendLiteral(_ literal: String) {
            text += literal
        }

        public mutating func appendInterpolation(_ token: AppShortcutPhraseToken) {
            switch token {
            case .applicationName:
                text += "${applicationName}"
            }
        }

        public mutating func appendInterpolation<Value, Subject>(_ subject: Subject)
            where Value: _IntentValue, Value: Sendable, Subject: KeyPath<Intent, IntentParameter<Value>> {
            text += "${parameter}"
        }
    }

    internal let text: String

    public init(_ value: String) {
        self.text = value
    }

    public init(stringLiteral value: String) {
        self.init(value)
    }

    public init(stringInterpolation: StringInterpolation) {
        self.text = stringInterpolation.text
    }
}

/// An intent the app offers as a shortcut, with the phrases that run it.
public struct AppShortcut {
    internal let intentType: Any.Type
    internal let phrases: [String]
    internal let shortTitle: LocalizedStringResource?
    internal let systemImageName: String?

    public init<Intent>(intent: Intent, phrases: [AppShortcutPhrase<Intent>], shortTitle: LocalizedStringResource? = nil,
                        systemImageName: _const String? = nil) where Intent: AppIntent {
        self.intentType = Intent.self
        self.phrases = phrases.map(\.text)
        self.shortTitle = shortTitle
        self.systemImageName = systemImageName
    }

    public init<Intent>(intent: Intent, phrases: [AppShortcutPhrase<Intent>], shortTitle: LocalizedStringResource,
                        systemImageName: _const String) where Intent: AppIntent {
        self.intentType = Intent.self
        self.phrases = phrases.map(\.text)
        self.shortTitle = shortTitle
        self.systemImageName = systemImageName
    }
}

/// The color of the app's shortcuts in the Shortcuts app.
public enum ShortcutTileColor {
    case red, orange, tangerine, yellow, lime, teal, lightBlue, blue, navy, grape, purple, pink
    case grayBlue, grayGreen, grayBrown
}

@resultBuilder
public enum AppShortcutsBuilder {
    public static func buildExpression(_ expression: AppShortcut) -> [AppShortcut] { [expression] }
    public static func buildBlock(_ components: [AppShortcut]...) -> [AppShortcut] { components.flatMap { $0 } }
    public static func buildOptional(_ component: [AppShortcut]?) -> [AppShortcut] { component ?? [] }
    public static func buildEither(first component: [AppShortcut]) -> [AppShortcut] { component }
    public static func buildEither(second component: [AppShortcut]) -> [AppShortcut] { component }
}

/// The type that lists the app's shortcuts.
public protocol AppShortcutsProvider: Sendable {
    @AppShortcutsBuilder static var appShortcuts: [AppShortcut] { get }
    static var shortcutTileColor: ShortcutTileColor { get }
}

extension AppShortcutsProvider {
    public static var shortcutTileColor: ShortcutTileColor { .navy }

    /// Tells the system that the parameters of the shortcuts changed. Darling has no Shortcuts to tell.
    public static func updateAppShortcutParameters() {
    }
}
