// Entry point. Turns a Wacom Intuos BT S (USB) into an absolute-positioning
// mouse spanning every connected display.
//
//   WacomDriver                 run the driver with its menu bar item
//   WacomDriver probe [secs]    print raw reports without posting any events
//   WacomDriver --no-tablet     run the menu bar item and settings only
//   WacomDriver start-at-login on|off|status
//                               write or remove the launch agent, then exit

import AppKit
import CoreGraphics
import Foundation
import IOKit.hid

let arguments = CommandLine.arguments.dropFirst()
let probing = arguments.first == "probe"
let useTablet = !arguments.contains("--no-tablet")
let appDelegate = AppDelegate()
// One output for both, so a modifier held with a tablet button also applies
// to the pen's clicks.
let systemOutput = SystemPointerOutput()
let pointer = Pointer(output: systemOutput)
let tabletButtons = TabletButtons(output: systemOutput) { action in
    switch action {
    case .openSettings:
        appDelegate.openSettings()
    case .nextDisplay:
        let store = SettingsStore.shared
        store.settings.mappedDisplay = Screens.mapping(after: store.settings.mappedDisplay)
    default:
        break
    }
}
var lastProbeLine = ""

/// The whole report: a Bluetooth report is longer than a USB one and its
/// layout is not known yet, so nothing is cut off.
func hex(_ b: UnsafeBufferPointer<UInt8>) -> String {
    "[\(b.count)] " + b.map { String(format: "%02x", $0) }.joined(separator: " ")
}

func deviceAttached(_ device: IOHIDDevice) {
    log("tablet attached")
    appDelegate.tabletConnected = true
    if probing {
        let product = IOHIDDeviceGetProperty(device, kIOHIDProductIDKey as CFString) as? Int ?? 0
        let name = IOHIDDeviceGetProperty(device, kIOHIDProductKey as CFString) as? String ?? "?"
        let transport = IOHIDDeviceGetProperty(device, kIOHIDTransportKey as CFString) as? String ?? "?"
        log("device: \(name), product ID \(String(format: "0x%04x", product)), over \(transport)")
        var buffer = [UInt8](repeating: 0, count: 2)
        var length = buffer.count
        let result = IOHIDDeviceGetReport(
            device, kIOHIDReportTypeFeature, Tablet.modeReportID, &buffer, &length)
        log(result == kIOReturnSuccess
            ? "current mode report: \(buffer.map { String(format: "%02x", $0) }.joined(separator: " "))"
            : "could not read mode report (\(String(format: "0x%08x", result)))")
    } else {
        let mode: [UInt8] = [UInt8(Tablet.modeReportID), Tablet.penMode]
        let result = IOHIDDeviceSetReport(
            device, kIOHIDReportTypeFeature, Tablet.modeReportID, mode, mode.count)
        if result != kIOReturnSuccess {
            log("could not set pen mode (\(String(format: "0x%08x", result)))")
        }
    }
}

func reportReceived(_ bytes: UnsafeBufferPointer<UInt8>) {
    if probing {
        var line = hex(bytes)
        if let pen = PenReport(bytes) {
            line += "  | x=\(Int(pen.x)) y=\(Int(pen.y)) tip=\(pen.tip) "
                + "lower=\(pen.lowerButton) upper=\(pen.upperButton) inRange=\(pen.inRange)"
        } else if let pad = PadReport(bytes) {
            let down = (0..<Tablet.buttonCount).filter { pad.buttons & (1 << $0) != 0 }.map { "\($0 + 1)" }
            line += "  | tablet buttons down: \(down.isEmpty ? "none" : down.joined(separator: ", "))"
        }
        if line != lastProbeLine { print(line); lastProbeLine = line }
    } else if let pen = PenReport(bytes) {
        pointer.handle(pen)
    } else if let pad = PadReport(bytes) {
        tabletButtons.handle(pad.buttons)
    }
}

let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))

func startTablet() {
    if !probing && !CGPreflightPostEventAccess() {
        log("Accessibility permission is needed to move the cursor; requesting it.")
        CGRequestPostEventAccess()
    }
    if IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) != kIOHIDAccessTypeGranted {
        log("Input Monitoring permission may be needed to read the tablet; requesting it.")
        IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
    }

    // The probe listens to any Wacom device, so it can show what another
    // tablet, or this one over Bluetooth, sends.
    var matching: [String: Any] = [kIOHIDVendorIDKey: Tablet.vendorID]
    if !probing { matching[kIOHIDProductIDKey] = Tablet.productID }
    IOHIDManagerSetDeviceMatching(manager, matching as CFDictionary)

    IOHIDManagerRegisterDeviceMatchingCallback(manager, { _, _, _, device in
        deviceAttached(device)
    }, nil)
    IOHIDManagerRegisterDeviceRemovalCallback(manager, { _, _, _, _ in
        log("tablet removed")
        appDelegate.tabletConnected = false
        pointer.releaseAll()
        tabletButtons.releaseAll()
    }, nil)
    IOHIDManagerRegisterInputReportCallback(manager, { _, _, _, _, _, report, length in
        reportReceived(UnsafeBufferPointer(start: report, count: length))
    }, nil)

    // Common modes, not just the default one: the pen has to keep working while
    // a menu is open or a slider is being dragged, which run their own loop modes.
    IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
    let opened = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
    if opened != kIOReturnSuccess {
        log("could not open the HID manager (\(String(format: "0x%08x", opened)))")
    }
}

/// `start-at-login on|off|status`: used by scripts/install.sh, so the launch
/// agent has one author, the same code as the settings switch.
func runStartAtLoginCommand(_ argument: String?) -> Never {
    let item = LoginItem()
    do {
        switch argument {
        case "on":
            try item.enable()
            print("Start at login is on: \(item.agentURL.path)")
        case "off":
            try item.disable()
            print("Start at login is off")
        case "status", nil:
            if item.isEnabled {
                print("on")
            } else if let other = item.registeredExecutable {
                print("on, for another copy: \(other)")
            } else {
                print("off")
            }
        default:
            log("usage: WacomDriver start-at-login on|off|status")
            exit(2)
        }
    } catch {
        log("start-at-login: \(error.localizedDescription)")
        exit(1)
    }
    exit(0)
}

/// Two copies would both move the cursor, and every click would happen twice.
func anotherCopyIsRunning() -> Bool {
    guard let bundleID = Bundle.main.bundleIdentifier else { return false }
    let me = ProcessInfo.processInfo.processIdentifier
    return NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
        .contains { $0.processIdentifier != me }
}

if arguments.first == "start-at-login" {
    runStartAtLoginCommand(arguments.dropFirst().first)
} else if probing {
    startTablet()
    let seconds = arguments.dropFirst().first.flatMap(Double.init) ?? 10
    log("probing for \(Int(seconds))s; move the pen over the tablet")
    DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { exit(0) }
    CFRunLoopRun()
} else if useTablet && anotherCopyIsRunning() {
    // Exit cleanly, so launchd does not start this copy again.
    log("WacomDriver is already running; not starting a second copy")
} else {
    if useTablet { startTablet() }
    log("WacomDriver running; settings are in the menu bar")
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    app.delegate = appDelegate
    // After the application object exists: asked for before it, the monitors
    // leave the menu bar item deaf to clicks.
    systemOutput.followKeyboard()
    app.run()
}
