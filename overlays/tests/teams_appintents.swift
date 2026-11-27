// Built on a Mac with Apple's SDK (xcrun swiftc -target x86_64-apple-macosx26.0) and run in the guest with
// darling shell: AppIntents as Microsoft Teams uses it (an app enum, an intent with an enum parameter and a parameter
// summary, a shortcuts provider). Passes on macOS 27.2.1 and in Darling.
import AppIntents
import Foundation

var failures = 0
func check(_ condition: Bool, _ label: String) {
    print(condition ? "ok:" : "FAIL:", label)
    if !condition { failures += 1 }
}

enum Presence: String, AppEnum {
    case available, busy, away
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Presence"
    static var caseDisplayRepresentations: [Presence: DisplayRepresentation] = [
        .available: DisplayRepresentation(title: "Available"),
        .busy: DisplayRepresentation(title: "Busy", subtitle: "In a call"),
        .away: "Away",
    ]
}

struct SetPresence: AppIntent {
    static var title: LocalizedStringResource = "Set presence"
    static var openAppWhenRun: Bool = false
    static var supportedModes: IntentModes = .foreground(.immediate)

    @Parameter(title: "Presence", default: .available, inputConnectionBehavior: .default)
    var presence: Presence

    static var parameterSummary: some ParameterSummary {
        Summary("Set presence to \(\.$presence)")
    }

    func perform() async throws -> some IntentResult {
        return .result()
    }
}

struct Shortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: SetPresence(), phrases: ["Set my presence in \(.applicationName)"],
                    shortTitle: "Presence", systemImageName: "person")
    }
    static var shortcutTileColor: ShortcutTileColor = .navy
}

let intent = SetPresence()
check(intent.presence == .available, "a parameter starts with its default value")
intent.presence = .busy
check(intent.presence == .busy, "a parameter keeps the value it is given")
check(Presence.allCases.count == 3, "an app enum lists its cases")
check(SetPresence.description == nil, "an intent without a description has none")
check(SetPresence.isDiscoverable, "an intent is discoverable by default")
check(SetPresence.authenticationPolicy == .alwaysAllowed, "an intent runs without authentication by default")
check(!SetPresence.persistentIdentifier.isEmpty, "an intent has a persistent identifier")
check(Shortcuts.appShortcuts.count == 1, "the provider lists its shortcut")
Shortcuts.updateAppShortcutParameters()
check(IntentModes.foreground(.immediate).contains(.foreground), "foreground(.immediate) runs in the foreground")

let done = DispatchSemaphore(value: 0)
Task {
    let result = try await intent.perform()
    check(String(describing: type(of: result)).contains("IntentResultContainer"), "perform gives an IntentResultContainer")
    done.signal()
}
done.wait()

print(failures == 0 ? "PASS" : "FAIL")
exit(failures == 0 ? 0 : 1)
