import Foundation
import JavaScriptCore

/// Unified Cyberdeck Fantasy OS runtime executing EITHER Lua 5.4 (C bridge) or JavaScript (JavaScriptCore).
/// Works smoothly in JIT-less LiveContainer AND automatically detects/benefits from StikDebug JIT (CS_DEBUGGED).
final class CyberRuntime: ObservableObject {
    @Published var activeApplet: CyberApplet?
    @Published var isRunning: Bool = false
    @Published var lastError: String?
    @Published var consoleLines: [String] = []
    @Published var fps: Double = 60.0
    @Published var jitEnabled: Bool = false
    @Published var csFlags: UInt32 = 0

    let framebuffer = CyberFramebuffer()
    private weak var storage: AppletStorage?
    private let sensors = HardwareSensorBridge.shared

    private let vmLock = NSLock()
    private var luaVM: OpaquePointer?
    private var jsContext: JSContext?
    private var currentLanguage: AppletLanguage = .lua
    private var currentAppletID: String = ""

    private var elapsedTime: Double = 0
    private var currentFPS: Double = 60.0
    private var fpsFrameAccum: Int = 0
    private var fpsTimeAccum: Double = 0

    // Input state (accessed on render/script thread)
    private let inputLock = NSLock()
    private var buttonStates: [Bool] = Array(repeating: false, count: 6)
    private var touchXVal: Int32 = 0
    private var touchYVal: Int32 = 0
    private var touchDownVal: Bool = false

    init() {
        refreshJITStatus()
        drawBootSplash()
    }

    deinit {
        stop()
    }

    @MainActor
    func attachStorage(_ store: AppletStorage) {
        self.storage = store
        framebuffer.setTheme(store.theme)
    }

    func refreshJITStatus() {
        let flags = cyber_get_cs_flags()
        let jit = cyber_is_jit_enabled()
        DispatchQueue.main.async {
            self.csFlags = flags
            self.jitEnabled = jit
        }
    }

    func applyTheme(_ theme: CyberTheme) {
        framebuffer.setTheme(theme)
    }

    func setButton(_ index: Int, pressed: Bool) {
        guard index >= 0 && index < 6 else { return }
        inputLock.lock()
        buttonStates[index] = pressed
        inputLock.unlock()
    }

    func setTouch(x: Int32, y: Int32, down: Bool) {
        inputLock.lock()
        touchXVal = max(0, min(Int32(CyberFramebuffer.width - 1), x))
        touchYVal = max(0, min(Int32(CyberFramebuffer.height - 1), y))
        touchDownVal = down
        inputLock.unlock()
    }

    func launch(_ applet: CyberApplet) {
        stop()
        refreshJITStatus()
        RetroSynthEngine.shared.ensureStarted()

        vmLock.lock()
        currentLanguage = applet.language
        currentAppletID = applet.id
        elapsedTime = 0
        fpsFrameAccum = 0
        fpsTimeAccum = 0

        DispatchQueue.main.async {
            self.activeApplet = applet
            self.lastError = nil
            self.consoleLines = ["> BOOTING \(applet.title) [\(applet.language.badgeText)]"]
        }

        let success: Bool
        var errorMsg: String?

        switch applet.language {
        case .lua:
            let result = bootLua(source: applet.code)
            success = result.0
            errorMsg = result.1
        case .javascript:
            let result = bootJavaScript(source: applet.code)
            success = result.0
            errorMsg = result.1
        }
        vmLock.unlock()

        DispatchQueue.main.async {
            self.isRunning = success
            if let err = errorMsg {
                self.lastError = err
                self.appendConsole("ERR: \(err)")
            }
        }
    }

    func stop() {
        vmLock.lock()
        if let vm = luaVM {
            cyber_lua_destroy(vm)
            luaVM = nil
        }
        jsContext = nil
        vmLock.unlock()
        RetroSynthEngine.shared.silenceAll()
        DispatchQueue.main.async {
            self.isRunning = false
        }
    }

    func tickFrame(dt: Double) {
        vmLock.lock()
        let hasLua = luaVM != nil
        let hasJS = jsContext != nil
        if !hasLua && !hasJS {
            vmLock.unlock()
            return
        }

        elapsedTime += dt
        fpsFrameAccum += 1
        fpsTimeAccum += dt
        if fpsTimeAccum >= 0.4 {
            let computed = Double(fpsFrameAccum) / fpsTimeAccum
            currentFPS = computed
            fpsFrameAccum = 0
            fpsTimeAccum = 0
            DispatchQueue.main.async {
                self.fps = computed
            }
        }

        var errText: String?
        if currentLanguage == .lua, let vm = luaVM {
            var buf = [CChar](repeating: 0, count: 512)
            if !cyber_lua_update(vm, dt, &buf, Int32(buf.count)) {
                errText = String(cString: buf)
            } else if !cyber_lua_draw(vm, &buf, Int32(buf.count)) {
                errText = String(cString: buf)
            }
        } else if currentLanguage == .javascript, let ctx = jsContext {
            if let updateFn = ctx.objectForKeyedSubscript("update"), !updateFn.isUndefined {
                updateFn.call(withArguments: [dt])
            }
            if let exc = ctx.exception {
                errText = exc.toString()
                ctx.exception = nil
            } else if let drawFn = ctx.objectForKeyedSubscript("draw"), !drawFn.isUndefined {
                drawFn.call(withArguments: [])
                if let exc = ctx.exception {
                    errText = exc.toString()
                    ctx.exception = nil
                }
            }
        }

        if let err = errText {
            if let vm = luaVM {
                cyber_lua_destroy(vm)
                luaVM = nil
            }
            jsContext = nil
            vmLock.unlock()
            DispatchQueue.main.async {
                self.isRunning = false
                self.lastError = err
                self.appendConsole("ERR: \(err)")
            }
            return
        }
        vmLock.unlock()
    }

    private func drawBootSplash() {
        framebuffer.cls(0)
        framebuffer.rect(4, 4, 152, 152, 15)
        framebuffer.text("CYBERDECK OS v1.0", 24, 52, 15)
        framebuffer.text("LUA 5.4 + JS ENGINE", 18, 68, 7)
        framebuffer.text("SELECT CARTRIDGE", 28, 92, 11)
        framebuffer.text("FROM DECK LAUNCHER", 22, 104, 10)
    }

    private func appendConsole(_ line: String) {
        DispatchQueue.main.async {
            self.consoleLines.append(line)
            if self.consoleLines.count > 80 {
                self.consoleLines.removeFirst(self.consoleLines.count - 80)
            }
        }
    }

    // MARK: - Lua 5.4 VM Boot & C Callbacks

    private func bootLua(source: String) -> (Bool, String?) {
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        var cb = CyberHostCallbacks()
        cb.ctx = selfPtr

        cb.cls = { ctx, col in
            guard let ctx = ctx else { return }
            Unmanaged<CyberRuntime>.fromOpaque(ctx).takeUnretainedValue().framebuffer.cls(col)
        }
        cb.pix = { ctx, x, y, col in
            guard let ctx = ctx else { return }
            Unmanaged<CyberRuntime>.fromOpaque(ctx).takeUnretainedValue().framebuffer.pix(x, y, col)
        }
        cb.line = { ctx, x0, y0, x1, y1, col in
            guard let ctx = ctx else { return }
            Unmanaged<CyberRuntime>.fromOpaque(ctx).takeUnretainedValue().framebuffer.line(x0, y0, x1, y1, col)
        }
        cb.rect = { ctx, x, y, w, h, col in
            guard let ctx = ctx else { return }
            Unmanaged<CyberRuntime>.fromOpaque(ctx).takeUnretainedValue().framebuffer.rect(x, y, w, h, col)
        }
        cb.rectf = { ctx, x, y, w, h, col in
            guard let ctx = ctx else { return }
            Unmanaged<CyberRuntime>.fromOpaque(ctx).takeUnretainedValue().framebuffer.rectf(x, y, w, h, col)
        }
        cb.circ = { ctx, cx, cy, r, col in
            guard let ctx = ctx else { return }
            Unmanaged<CyberRuntime>.fromOpaque(ctx).takeUnretainedValue().framebuffer.circ(cx, cy, r, col)
        }
        cb.circf = { ctx, cx, cy, r, col in
            guard let ctx = ctx else { return }
            Unmanaged<CyberRuntime>.fromOpaque(ctx).takeUnretainedValue().framebuffer.circf(cx, cy, r, col)
        }
        cb.text = { ctx, cstr, x, y, col in
            guard let ctx = ctx, let cstr = cstr else { return }
            Unmanaged<CyberRuntime>.fromOpaque(ctx).takeUnretainedValue().framebuffer.text(String(cString: cstr), x, y, col)
        }
        cb.spr = { ctx, hex, x, y, scale in
            guard let ctx = ctx, let hex = hex else { return }
            Unmanaged<CyberRuntime>.fromOpaque(ctx).takeUnretainedValue().framebuffer.spr(String(cString: hex), x, y, scale)
        }
        cb.btn = { ctx, idx in
            guard let ctx = ctx else { return false }
            return Unmanaged<CyberRuntime>.fromOpaque(ctx).takeUnretainedValue().readButton(idx)
        }
        cb.touch_x = { ctx in
            guard let ctx = ctx else { return 0 }
            return Unmanaged<CyberRuntime>.fromOpaque(ctx).takeUnretainedValue().readTouchX()
        }
        cb.touch_y = { ctx in
            guard let ctx = ctx else { return 0 }
            return Unmanaged<CyberRuntime>.fromOpaque(ctx).takeUnretainedValue().readTouchY()
        }
        cb.touch_down = { ctx in
            guard let ctx = ctx else { return false }
            return Unmanaged<CyberRuntime>.fromOpaque(ctx).takeUnretainedValue().readTouchDown()
        }
        cb.sfx = { _, freq, dur, wave, vol in
            RetroSynthEngine.shared.playSFX(freq: freq, duration: dur, wave: wave, volume: vol)
        }
        cb.sensor_ax = { _ in HardwareSensorBridge.shared.getAX() }
        cb.sensor_ay = { _ in HardwareSensorBridge.shared.getAY() }
        cb.sensor_az = { _ in HardwareSensorBridge.shared.getAZ() }
        cb.sensor_pitch = { _ in HardwareSensorBridge.shared.getPitch() }
        cb.sensor_roll = { _ in HardwareSensorBridge.shared.getRoll() }
        cb.sensor_emf = { _ in HardwareSensorBridge.shared.getEMF() }
        cb.sensor_pressure = { _ in HardwareSensorBridge.shared.getPressure() }
        cb.sensor_lidar = { _, gx, gy in HardwareSensorBridge.shared.getLiDARDepth(gx: gx, gy: gy) }
        cb.sensor_lidar_active = { _ in HardwareSensorBridge.shared.isLiDARLive() }

        cb.store_get = { ctx, keyPtr, outBuf, bufSize in
            guard let ctx = ctx, let keyPtr = keyPtr, let outBuf = outBuf, bufSize > 1 else { return -1 }
            let rt = Unmanaged<CyberRuntime>.fromOpaque(ctx).takeUnretainedValue()
            let key = String(cString: keyPtr)
            guard let val = rt.storage?.getValue(appletID: rt.currentAppletID, key: key) else { return -1 }
            let utf8 = Array(val.utf8)
            let count = min(utf8.count, Int(bufSize) - 1)
            utf8.withUnsafeBytes { raw in
                if let base = raw.baseAddress, count > 0 {
                    memcpy(outBuf, base, count)
                }
            }
            outBuf[count] = 0
            return Int32(count)
        }
        cb.store_set = { ctx, keyPtr, valPtr in
            guard let ctx = ctx, let keyPtr = keyPtr, let valPtr = valPtr else { return }
            let rt = Unmanaged<CyberRuntime>.fromOpaque(ctx).takeUnretainedValue()
            rt.storage?.setValue(appletID: rt.currentAppletID, key: String(cString: keyPtr), value: String(cString: valPtr))
        }
        cb.sys_time = { ctx in
            guard let ctx = ctx else { return 0 }
            return Unmanaged<CyberRuntime>.fromOpaque(ctx).takeUnretainedValue().elapsedTime
        }
        cb.sys_fps = { ctx in
            guard let ctx = ctx else { return 60 }
            return Unmanaged<CyberRuntime>.fromOpaque(ctx).takeUnretainedValue().currentFPS
        }
        cb.sys_jit = { _ in cyber_is_jit_enabled() }
        cb.sys_battery = { _ in HardwareSensorBridge.shared.getBattery() }
        cb.log_msg = { ctx, msgPtr in
            guard let ctx = ctx, let msgPtr = msgPtr else { return }
            Unmanaged<CyberRuntime>.fromOpaque(ctx).takeUnretainedValue().appendConsole(String(cString: msgPtr))
        }

        // Higher instruction budget when JIT/StikDebug is active
        let budget: Int32 = cyber_is_jit_enabled() ? 500_000 : 250_000
        guard let vm = cyber_lua_create(cb, budget) else {
            return (false, "Failed to allocate Lua 5.4 VM")
        }

        var errBuf = [CChar](repeating: 0, count: 512)
        let ok = source.withCString { cstr in
            cyber_lua_load(vm, cstr, &errBuf, Int32(errBuf.count))
        }
        if !ok {
            let err = String(cString: errBuf)
            cyber_lua_destroy(vm)
            return (false, err)
        }

        self.luaVM = vm
        return (true, nil)
    }

    // MARK: - JavaScriptCore Boot & Bindings

    private func bootJavaScript(source: String) -> (Bool, String?) {
        guard let ctx = JSContext() else {
            return (false, "Failed to initialize JavaScriptCore context")
        }

        var capturedErr: String?
        ctx.exceptionHandler = { _, value in
            capturedErr = value?.toString() ?? "Unknown JS error"
        }

        let clsBlock: @convention(block) (Int32) -> Void = { [weak self] col in
            self?.framebuffer.cls(col)
        }
        let pixBlock: @convention(block) (Double, Double, Int32) -> Void = { [weak self] x, y, col in
            self?.framebuffer.pix(Int32(x), Int32(y), col)
        }
        let lineBlock: @convention(block) (Double, Double, Double, Double, Int32) -> Void = { [weak self] x0, y0, x1, y1, col in
            self?.framebuffer.line(Int32(x0), Int32(y0), Int32(x1), Int32(y1), col)
        }
        let rectBlock: @convention(block) (Double, Double, Double, Double, Int32) -> Void = { [weak self] x, y, w, h, col in
            self?.framebuffer.rect(Int32(x), Int32(y), Int32(w), Int32(h), col)
        }
        let rectfBlock: @convention(block) (Double, Double, Double, Double, Int32) -> Void = { [weak self] x, y, w, h, col in
            self?.framebuffer.rectf(Int32(x), Int32(y), Int32(w), Int32(h), col)
        }
        let circBlock: @convention(block) (Double, Double, Double, Int32) -> Void = { [weak self] cx, cy, r, col in
            self?.framebuffer.circ(Int32(cx), Int32(cy), Int32(r), col)
        }
        let circfBlock: @convention(block) (Double, Double, Double, Int32) -> Void = { [weak self] cx, cy, r, col in
            self?.framebuffer.circf(Int32(cx), Int32(cy), Int32(r), col)
        }
        let textBlock: @convention(block) (String, Double, Double, Int32) -> Void = { [weak self] str, x, y, col in
            self?.framebuffer.text(str, Int32(x), Int32(y), col)
        }
        let sprBlock: @convention(block) (String, Double, Double, Int32) -> Void = { [weak self] hex, x, y, scale in
            self?.framebuffer.spr(hex, Int32(x), Int32(y), scale > 0 ? scale : 1)
        }
        let btnBlock: @convention(block) (Int32) -> Bool = { [weak self] idx in
            self?.readButton(idx) ?? false
        }
        let touchXBlock: @convention(block) () -> Int32 = { [weak self] in
            self?.readTouchX() ?? 0
        }
        let touchYBlock: @convention(block) () -> Int32 = { [weak self] in
            self?.readTouchY() ?? 0
        }
        let touchDownBlock: @convention(block) () -> Bool = { [weak self] in
            self?.readTouchDown() ?? false
        }
        let sfxBlock: @convention(block) (Double, Double, Int32, Double) -> Void = { freq, dur, wave, vol in
            RetroSynthEngine.shared.playSFX(freq: freq, duration: dur, wave: wave, volume: vol)
        }
        let axBlock: @convention(block) () -> Double = { HardwareSensorBridge.shared.getAX() }
        let ayBlock: @convention(block) () -> Double = { HardwareSensorBridge.shared.getAY() }
        let azBlock: @convention(block) () -> Double = { HardwareSensorBridge.shared.getAZ() }
        let pitchBlock: @convention(block) () -> Double = { HardwareSensorBridge.shared.getPitch() }
        let rollBlock: @convention(block) () -> Double = { HardwareSensorBridge.shared.getRoll() }
        let emfBlock: @convention(block) () -> Double = { HardwareSensorBridge.shared.getEMF() }
        let pressBlock: @convention(block) () -> Double = { HardwareSensorBridge.shared.getPressure() }
        let lidarBlock: @convention(block) (Int32, Int32) -> Double = { gx, gy in
            HardwareSensorBridge.shared.getLiDARDepth(gx: gx, gy: gy)
        }
        let lidarActiveBlock: @convention(block) () -> Bool = { HardwareSensorBridge.shared.isLiDARLive() }

        let storeGetBlock: @convention(block) (String) -> Any = { [weak self] key in
            guard let self = self,
                  let val = self.storage?.getValue(appletID: self.currentAppletID, key: key) else {
                return NSNull()
            }
            return val
        }
        let storeSetBlock: @convention(block) (String, String) -> Void = { [weak self] key, val in
            guard let self = self else { return }
            self.storage?.setValue(appletID: self.currentAppletID, key: key, value: val)
        }
        let timeBlock: @convention(block) () -> Double = { [weak self] in self?.elapsedTime ?? 0 }
        let fpsBlock: @convention(block) () -> Double = { [weak self] in self?.currentFPS ?? 60 }
        let jitBlock: @convention(block) () -> Bool = { cyber_is_jit_enabled() }
        let batBlock: @convention(block) () -> Double = { HardwareSensorBridge.shared.getBattery() }
        let logBlock: @convention(block) (String) -> Void = { [weak self] msg in
            self?.appendConsole(msg)
        }

        ctx.setObject(clsBlock, forKeyedSubscript: "cls" as NSString)
        ctx.setObject(pixBlock, forKeyedSubscript: "pix" as NSString)
        ctx.setObject(lineBlock, forKeyedSubscript: "line" as NSString)
        ctx.setObject(rectBlock, forKeyedSubscript: "rect" as NSString)
        ctx.setObject(rectfBlock, forKeyedSubscript: "rectf" as NSString)
        ctx.setObject(circBlock, forKeyedSubscript: "circ" as NSString)
        ctx.setObject(circfBlock, forKeyedSubscript: "circf" as NSString)
        ctx.setObject(textBlock, forKeyedSubscript: "text" as NSString)
        ctx.setObject(sprBlock, forKeyedSubscript: "spr" as NSString)
        ctx.setObject(btnBlock, forKeyedSubscript: "btn" as NSString)
        ctx.setObject(touchXBlock, forKeyedSubscript: "touch_x" as NSString)
        ctx.setObject(touchYBlock, forKeyedSubscript: "touch_y" as NSString)
        ctx.setObject(touchDownBlock, forKeyedSubscript: "touch_down" as NSString)
        ctx.setObject(sfxBlock, forKeyedSubscript: "sfx" as NSString)
        ctx.setObject(axBlock, forKeyedSubscript: "sensor_ax" as NSString)
        ctx.setObject(ayBlock, forKeyedSubscript: "sensor_ay" as NSString)
        ctx.setObject(azBlock, forKeyedSubscript: "sensor_az" as NSString)
        ctx.setObject(pitchBlock, forKeyedSubscript: "sensor_pitch" as NSString)
        ctx.setObject(rollBlock, forKeyedSubscript: "sensor_roll" as NSString)
        ctx.setObject(emfBlock, forKeyedSubscript: "sensor_emf" as NSString)
        ctx.setObject(pressBlock, forKeyedSubscript: "sensor_pressure" as NSString)
        ctx.setObject(lidarBlock, forKeyedSubscript: "sensor_lidar" as NSString)
        ctx.setObject(lidarActiveBlock, forKeyedSubscript: "sensor_lidar_active" as NSString)
        ctx.setObject(storeGetBlock, forKeyedSubscript: "store_get" as NSString)
        ctx.setObject(storeSetBlock, forKeyedSubscript: "store_set" as NSString)
        ctx.setObject(timeBlock, forKeyedSubscript: "sys_time" as NSString)
        ctx.setObject(fpsBlock, forKeyedSubscript: "sys_fps" as NSString)
        ctx.setObject(jitBlock, forKeyedSubscript: "sys_jit" as NSString)
        ctx.setObject(batBlock, forKeyedSubscript: "sys_battery" as NSString)
        ctx.setObject(logBlock, forKeyedSubscript: "log" as NSString)

        ctx.evaluateScript(source)
        if let err = capturedErr {
            return (false, err)
        }
        if let initFn = ctx.objectForKeyedSubscript("init"), !initFn.isUndefined {
            initFn.call(withArguments: [])
            if let err = capturedErr {
                return (false, err)
            }
        }
        self.jsContext = ctx
        return (true, nil)
    }

    // MARK: - Input Helpers

    private func readButton(_ idx: Int32) -> Bool {
        guard idx >= 0 && idx < 6 else { return false }
        inputLock.lock()
        let v = buttonStates[Int(idx)]
        inputLock.unlock()
        return v
    }

    private func readTouchX() -> Int32 {
        inputLock.lock(); defer { inputLock.unlock() }
        return touchXVal
    }

    private func readTouchY() -> Int32 {
        inputLock.lock(); defer { inputLock.unlock() }
        return touchYVal
    }

    private func readTouchDown() -> Bool {
        inputLock.lock(); defer { inputLock.unlock() }
        return touchDownVal
    }
}
