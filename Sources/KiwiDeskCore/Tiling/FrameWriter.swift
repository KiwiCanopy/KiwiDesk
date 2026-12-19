import ApplicationServices
import CoreGraphics
import Foundation

/// The AX writes the frame queues perform. Live by default; a
/// test swaps it to count the calls a pass costs (#1508).
struct FrameWriter: Sendable {
    var setFrame: @Sendable (CGRect, AXUIElement) -> Void
    var setPosition: @Sendable (CGPoint, AXUIElement) -> Void
    var writeEUI: @Sendable (pid_t, Bool) -> Void
    /// The window's current frame, read for every sized write
    /// ending near an edge with a band (#2894, #2966): one AX
    /// message on the app's queue beside the write's three, per
    /// animation frame of such a window and per such window a
    /// Space switch shows. One read measured 0.4–2.7 ms median,
    /// 109 ms worst (macOS 27, 2026-11-01); nil leaves the write
    /// as is.
    var frame: @Sendable (AXUIElement) -> CGRect? = { _ in nil }
    /// The size alone, for a floating resize's write (#2981).
    var setSize: @Sendable (CGSize, AXUIElement) -> Void = { _, _ in }
    /// Whether the window's size can be written at all. False on a
    /// fixed-size window (Calculator, Digital Color Meter), true on
    /// one that only keeps an axis or a ratio.
    var sizeSettable: @Sendable (AXUIElement) -> Bool = { _ in true }
    /// The window an element names: synchronous IPC into its app, so
    /// it belongs on the app's queue.
    var windowID: @Sendable (AXUIElement) -> WindowID? = { _ in nil }
    /// The meter a live writer counts into (#4060). Non-nil marks a
    /// writer the engine rebuilds whole when its meter changes, so
    /// a test stub, or a live writer with a closure swapped, sets
    /// it nil.
    var meter: WorkMeter? = nil

    /// The production writer, counting into `.shared`.
    static let live = live(meter: .shared)

    /// The AX writer whose frame writes and reads count into
    /// `meter` (`frame_ax_*` in `get_work_counters`, #1508).
    static func live(meter: WorkMeter) -> FrameWriter {
        let position: @Sendable (CGPoint, AXUIElement) -> Void = {
            point,
            element in
            meter.frameAX(\.frameWrites) {
                WindowControl.setPosition(point, of: element)
            }
        }
        let size: @Sendable (CGSize, AXUIElement) -> Void = {
            box,
            element in
            meter.frameAX(\.frameWrites) {
                WindowControl.setSize(box, of: element)
            }
        }
        return FrameWriter(
            setFrame: { frame, element in
                WindowControl.setFrame(
                    frame,
                    of: element,
                    size: size,
                    position: position
                )
            },
            setPosition: position,
            writeEUI: { pid, on in
                meter.add(\.frameEnhancedUIWrites)
                AXHelper.setEnhancedUserInterface(pid: pid, enabled: on)
            },
            frame: { element in
                let frame = meter.frameAX(\.frameReads) {
                    AXHelper.frame(of: element)
                }
                return frame.size == .zero ? nil : frame
            },
            setSize: size,
            sizeSettable: { element in
                meter.frameAX(\.frameReads) {
                    AXHelper.isSizeSettable(element)
                }
            },
            windowID: { element in
                meter.frameAX(\.frameReads) {
                    AXHelper.windowID(of: element)
                }
            },
            meter: meter
        )
    }
}
