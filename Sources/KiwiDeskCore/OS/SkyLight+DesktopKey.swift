import CoreGraphics
import Foundation

/// A screen's desktop as a window that can hold the key (#3848):
/// Finder owns one per screen, shown on every Desktop, below layer 0.
/// Every status here was 0 where the key stayed put as well (macOS
/// 27.2), so a caller re-reads the key instead.
extension SkyLight {
    typealias RoleWindowsFn =
        @convention(c) (ConnectionID, CFArray, Int32) -> Unmanaged<
            CFArray
        >?
    typealias ProcessForPIDFn =
        @convention(c) (pid_t, UnsafeMutableRawPointer) -> Int32
    typealias SetFrontProcessFn =
        @convention(c) (UnsafeRawPointer, CGWindowID, UInt32) -> Int32
    typealias PostEventRecordFn =
        @convention(c) (UnsafeRawPointer, UnsafeRawPointer) -> Int32

    static let roleWindowsSymbol = symbol(
        "SLSManagedDisplaysCopyRoleWindows",
        as: RoleWindowsFn.self
    )
    static let processForPIDSymbol = NativeSpaces.globalSymbol(
        "GetProcessForPID",
        as: ProcessForPIDFn.self
    )
    static let setFrontProcessSymbol = symbol(
        "_SLPSSetFrontProcessWithOptions",
        as: SetFrontProcessFn.self
    )
    static let postEventRecordSymbol = symbol(
        "SLPSPostEventRecordTo",
        as: PostEventRecordFn.self
    )

    /// A process serial number, as the calls above take it.
    struct ProcessSerial: Equatable {
        var high: UInt32 = 0
        var low: UInt32 = 0
    }

    /// One record of the key hand-over, posted to the window's app.
    enum KeyRecord: Equatable {
        /// The app's key window gives the key up. An app in front
        /// keeps it on that window otherwise.
        case release
        case take
        /// The pair a front switch expects for the window it names.
        case becomeKey
        case becomeKeyDone

        static let size = 0x100

        /// Layout probed on macOS 27.2 (#3848).
        func bytes(for window: CGWindowID) -> [UInt8] {
            var record = [UInt8](repeating: 0, count: Self.size)
            record[0x04] = 0xf8
            switch self {
            case .release, .take:
                record[0x08] = 0x0d
                record[0x8a] = self == .release ? 2 : 1
            case .becomeKey, .becomeKeyDone:
                record[0x08] = self == .becomeKey ? 1 : 2
                record[0x3a] = 0x10
                record.replaceSubrange(
                    0x20..<0x30,
                    with: repeatElement(0xff, count: 0x10)
                )
            }
            withUnsafeBytes(of: window.littleEndian) {
                record.replaceSubrange(0x3c..<0x40, with: $0)
            }
            return record
        }
    }

    /// The desktop window of the screen `displayUUID` names.
    static func desktopWindow(displayUUID: String) -> CGWindowID? {
        guard let connection, let copy = roleWindowsSymbol.function,
            let ids = copy(connection, [displayUUID] as CFArray, 1)?
                .takeRetainedValue() as? [NSNumber]
        else { return nil }
        return ids.first?.uint32Value
    }

    static func processSerial(of pid: pid_t) -> ProcessSerial? {
        var serial = ProcessSerial()
        guard let read = processForPIDSymbol.function,
            read(pid, &serial) == 0
        else { return nil }
        return serial
    }

    /// Whether every write of the hand-over resolved.
    static var canHandKeyToDesktop: Bool {
        setFrontProcessSymbol.function != nil
            && postEventRecordSymbol.function != nil
    }

    static func post(
        _ record: KeyRecord,
        for window: CGWindowID,
        to serial: ProcessSerial
    ) {
        var serial = serial
        _ = postEventRecordSymbol.function?(
            &serial,
            record.bytes(for: window)
        )
    }

    /// Brings the app forward with `window` as its key window.
    static func bringForward(
        _ serial: ProcessSerial,
        keying window: CGWindowID
    ) {
        var target = serial
        // 0x200: the front switch is the user's own.
        _ = setFrontProcessSymbol.function?(&target, window, 0x200)
        post(.becomeKey, for: window, to: serial)
        post(.becomeKeyDone, for: window, to: serial)
    }
}
