// Built on a Mac with Apple's SDK (xcrun swiftc -target x86_64-apple-macosx14.0) and run in the guest with
// darling shell, like mac_built_startup.swift: the Swift APIs Microsoft Teams binds to (DeveloperToolsSupport's
// resources, AppKit's NSMenuItem.sectionHeader(title:)), reached the way an app built by Xcode reaches them.
import AppKit
import DeveloperToolsSupport

var failures = 0
func check(_ condition: Bool, _ label: String) {
    print(condition ? "ok:" : "FAIL:", label)
    if !condition { failures += 1 }
}

let image = ImageResource(name: "Logo", bundle: .main)
check(image == ImageResource(name: "Logo", bundle: .main), "equal image resources compare equal")
check(image != ImageResource(name: "Other", bundle: .main), "image resources with other names differ")
check(Set([image, ImageResource(name: "Logo", bundle: .main)]).count == 1, "image resources hash by value")
let color = ColorResource(name: "Accent", bundle: .main)
check(color == ColorResource(name: "Accent", bundle: .main), "equal color resources compare equal")

let header = NSMenuItem.sectionHeader(title: "Section")
check(header.title == "Section", "a section header has its title")

print(failures == 0 ? "PASS" : "FAIL")
exit(failures == 0 ? 0 : 1)
