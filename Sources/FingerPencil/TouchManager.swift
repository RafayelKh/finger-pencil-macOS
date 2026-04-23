import Foundation
import CoreGraphics
import AppKit

// MARK: - MultitouchSupport private API

struct MTPoint  { var x: Float; var y: Float }
struct MTVector { var pos: MTPoint; var vel: MTPoint }

struct MTTouch {
    var frame:      Int32
    var timestamp:  Double
    var identifier: Int32
    var state:      Int32
    var fingerID:   Int32
    var handID:     Int32
    var normalized: MTVector
    var zTotal:     Float
    var unkn1:      Int32
    var angle:      Float
    var majorAxis:  Float
    var minorAxis:  Float
    var mm:         MTVector
    var unkn2:      (Int32, Int32)
    var density:    Float
}

private typealias MTDeviceRef  = OpaquePointer
private typealias MTCallbackFn = @convention(c) (MTDeviceRef?, UnsafeMutableRawPointer?, Int32, Double, Int32) -> Void
private typealias MTCreateFn   = @convention(c) () -> MTDeviceRef?
private typealias MTListFn     = @convention(c) () -> CFArray?
private typealias MTRegisterFn = @convention(c) (MTDeviceRef, MTCallbackFn) -> Void
private typealias MTStartFn    = @convention(c) (MTDeviceRef, Int32) -> Void
private typealias MTStopFn     = @convention(c) (MTDeviceRef) -> Void
private typealias MTScheduleFn = @convention(c) (MTDeviceRef, CFRunLoop, CFString) -> Void

// MARK: - Callback

private var _activeManager: TouchManager?

private func _touchCallback(
    device: MTDeviceRef?,
    raw: UnsafeMutableRawPointer?,
    count: Int32,
    timestamp: Double,
    frame: Int32
) {
    guard let raw, count > 0 else {
        _activeManager?.liftIfNeeded()
        return
    }
    // Take the first touch unconditionally — no filtering
    let touch = raw.assumingMemoryBound(to: MTTouch.self)[0]
    _activeManager?.handleFinger(touch)
}

// MARK: -

final class TouchManager {
    private let device:       MTDeviceRef?
    private let registerFn:   MTRegisterFn?
    private let unregisterFn: MTRegisterFn?
    private let startFn:      MTStartFn?
    private let stopFn:       MTStopFn?
    private let scheduleFn:   MTScheduleFn?
    private(set) var isEnabled       = false
    private(set) var deviceFound     = false
    private(set) var scheduleAvailable = false
    private var mouseIsDown  = false
    private var lastPoint    = CGPoint.zero
    private var deviceRunLoop: CFRunLoop?

    init() {
        let lib = dlopen(
            "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport",
            RTLD_NOW
        )
        func resolve<T>(_ name: String) -> T? {
            dlsym(lib, name).map { unsafeBitCast($0, to: T.self) }
        }
        registerFn   = resolve("MTRegisterContactFrameCallback")
        unregisterFn = resolve("MTUnregisterContactFrameCallback")
        startFn      = resolve("MTDeviceStart")
        stopFn       = resolve("MTDeviceStop")
        scheduleFn   = resolve("MTDeviceScheduleWithRunLoop")

        let createFn: MTCreateFn? = resolve("MTDeviceCreateDefault")
        var dev: MTDeviceRef? = createFn?()
        if dev == nil {
            let listFn: MTListFn? = resolve("MTDeviceCreateList")
            if let list = listFn?(), CFArrayGetCount(list) > 0 {
                dev = unsafeBitCast(CFArrayGetValueAtIndex(list, 0), to: MTDeviceRef.self)
            }
        }
        device = dev
        deviceFound = dev != nil
        scheduleAvailable = scheduleFn != nil
        NSLog("FP init: device=\(dev != nil ? "OK" : "NIL")")
    }

    func enable() {
        guard let device else { return }
        _activeManager = self
        isEnabled = true

        Thread.detachNewThread { [weak self] in
            guard let self, let reg = self.registerFn, let start = self.startFn else { return }
            self.deviceRunLoop = CFRunLoopGetCurrent()
            reg(device, _touchCallback)
            start(device, 0)
            NSLog("FP thread running")
            CFRunLoopRun()
        }
        NSLog("FP enabled")
    }

    func disable() {
        guard let device else { return }
        liftIfNeeded()
        stopFn?(device)
        unregisterFn?(device, _touchCallback)
        if let rl = deviceRunLoop { CFRunLoopStop(rl); deviceRunLoop = nil }
        _activeManager = nil
        isEnabled = false
        NSLog("FP disabled")
    }

    func handleFinger(_ touch: MTTouch) {
        let pt = screenPoint(from: touch.normalized.pos)
        if mouseIsDown {
            sendMouse(.leftMouseDragged, at: pt)
        } else {
            sendMouse(.leftMouseDown, at: pt)
            mouseIsDown = true
        }
    }

    func liftIfNeeded(at point: CGPoint? = nil) {
        guard mouseIsDown else { return }
        sendMouse(.leftMouseUp, at: point ?? lastPoint)
        mouseIsDown = false
    }

    private func screenPoint(from pos: MTPoint) -> CGPoint {
        guard let screen = NSScreen.main else { return .zero }
        return CGPoint(
            x: CGFloat(pos.x) * screen.frame.width,
            y: (1.0 - CGFloat(pos.y)) * screen.frame.height
        )
    }

    private func sendMouse(_ type: CGEventType, at point: CGPoint) {
        CGWarpMouseCursorPosition(point)
        lastPoint = point
        CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left)?
            .post(tap: .cgSessionEventTap)
    }
}
