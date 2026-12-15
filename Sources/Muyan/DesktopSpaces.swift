import AppKit
import Darwin
import Foundation

/// Read-only + move helpers for Mission Control desktops ("Spaces") on the
/// active display set. macOS has no public API to enumerate or assign a
/// window to a specific Space, so this uses the same SkyLight symbols that
/// tools like yabai rely on. Everything is resolved with dlsym; if a symbol
/// is missing the calls degrade to an empty list / no-op.
@MainActor
enum DesktopSpaces {
    struct Space: Identifiable {
        let id: UInt64
        let label: String
        let isCurrent: Bool
    }

    struct Display: Identifiable {
        let id: UInt32
        let label: String
        let isCurrent: Bool
        let isEditorScreen: Bool
    }

    static func displayID(of screen: NSScreen) -> UInt32 {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
    }

    /// The physical displays currently attached, marking where the audience
    /// window and the editor live.
    static func displays(audienceScreen: NSScreen?, editorScreen: NSScreen?) -> [Display] {
        NSScreen.screens.map { s in
            Display(id: displayID(of: s), label: s.localizedName,
                    isCurrent: s === audienceScreen, isEditorScreen: s === editorScreen)
        }
    }

    static func screen(forDisplayID id: UInt32) -> NSScreen? {
        NSScreen.screens.first(where: { displayID(of: $0) == id })
    }

    private typealias MainConnectionIDFn = @convention(c) () -> UInt32
    private typealias CopyDisplaySpacesFn = @convention(c) (UInt32) -> Unmanaged<CFArray>?
    private typealias MoveWindowsFn = @convention(c) (UInt32, CFArray, UInt64) -> Void
    private typealias SpacesForWindowsFn = @convention(c) (UInt32, UInt32, CFArray) -> Unmanaged<CFArray>?

    private static let handle: UnsafeMutableRawPointer? = dlopen(
        "/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY)

    private static func symbol<T>(_ name: String, as type: T.Type) -> T? {
        guard let handle, let ptr = dlsym(handle, name) else { return nil }
        return unsafeBitCast(ptr, to: T.self)
    }

    private static var connectionID: UInt32 {
        guard let fn = symbol("CGSMainConnectionID", as: MainConnectionIDFn.self) else { return 0 }
        return fn()
    }

    /// All regular desktops (skips fullscreen apps), in Mission Control order.
    static func list() -> [Space] {
        guard connectionID != 0,
              let copyFn = symbol("CGSCopyManagedDisplaySpaces", as: CopyDisplaySpacesFn.self),
              let array = copyFn(connectionID)?.takeRetainedValue(),
              let displays = array as? [[String: Any]] else { return [] }

        var result: [Space] = []
        let multipleDisplays = displays.count > 1
        for (di, display) in displays.enumerated() {
            let rawSpaces = (display["Spaces"] as? [[String: Any]]) ?? []
            let currentID = (display["Current Space"] as? [String: Any])?["ManagedSpaceID"] as? NSNumber
            var desktopIndex = 0
            for raw in rawSpaces {
                // type 0 = normal desktop; other types are fullscreen/tile apps.
                let type = (raw["type"] as? NSNumber)?.intValue ?? 0
                if type != 0 { continue }
                desktopIndex += 1
                guard let sid = raw["ManagedSpaceID"] as? NSNumber else { continue }
                let name = multipleDisplays
                    ? L10n.t("显示器 \(di + 1) · 桌面 \(desktopIndex)", "Display \(di + 1) · Desktop \(desktopIndex)")
                    : L10n.t("桌面 \(desktopIndex)", "Desktop \(desktopIndex)")
                result.append(Space(id: sid.uint64Value, label: name,
                                    isCurrent: sid == currentID))
            }
        }
        return result
    }

    /// Assign a window to the given Mission Control desktop.
    @discardableResult
    static func move(_ window: NSWindow, toSpaceID id: UInt64) -> Bool {
        guard connectionID != 0,
              let moveFn = symbol("CGSMoveWindowsToManagedSpace", as: MoveWindowsFn.self) else { return false }
        window.collectionBehavior = [.managed]
        let windows = [NSNumber(value: window.windowNumber)] as CFArray
        moveFn(connectionID, windows, id)
        return true
    }

    /// Space IDs the window currently appears on (for verification).
    static func spaces(for window: NSWindow) -> [UInt64] {
        guard connectionID != 0,
              let fn = symbol("CGSCopySpacesForWindows", as: SpacesForWindowsFn.self) else { return [] }
        let windows = [NSNumber(value: window.windowNumber)] as CFArray
        guard let arr = fn(connectionID, 0x7, windows)?.takeRetainedValue() as? [NSNumber] else { return [] }
        return arr.map { $0.uint64Value }
    }
}
