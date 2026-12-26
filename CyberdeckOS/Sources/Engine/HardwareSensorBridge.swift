import ARKit
import CoreMotion
import CoreVideo
import Foundation
import QuartzCore
import UIKit

/// Exposes real iPhone 12 Pro Max hardware telemetry (CoreMotion, Magnetometer EMF, Barometer, Battery, ARKit LiDAR depth)
/// to both SwiftUI Hardware Lab views and Lua/JS applets.
final class HardwareSensorBridge: NSObject, ObservableObject, ARSessionDelegate {
    static let shared = HardwareSensorBridge()
    static let lidarCols = 16
    static let lidarRows = 12

    @Published var isLiDARSupported: Bool = false
    @Published var isLiDARRunning: Bool = false
    @Published var accelX: Double = 0
    @Published var accelY: Double = 0
    @Published var accelZ: Double = -1
    @Published var pitch: Double = 0
    @Published var roll: Double = 0
    @Published var emfMicroTesla: Double = 42.0
    @Published var pressureKPa: Double = 101.3
    @Published var batteryLevel: Double = 1.0
    @Published var lidarGridSnapshot: [Float] = Array(repeating: 2.5, count: lidarCols * lidarRows)

    private let motionManager = CMMotionManager()
    private let altimeter = CMAltimeter()
    private var arSession: ARSession?
    private let sensorLock = NSLock()

    private var rawAX: Double = 0
    private var rawAY: Double = 0
    private var rawAZ: Double = -1
    private var rawPitch: Double = 0
    private var rawRoll: Double = 0
    private var rawEMF: Double = 42.0
    private var rawPressure: Double = 101.3
    private var rawLidarGrid: [Float] = Array(repeating: 2.5, count: lidarCols * lidarRows)
    private var rawLidarActive: Bool = false
    private var simStartTime: CFTimeInterval = CACurrentMediaTime()

    private override init() {
        super.init()
        UIDevice.current.isBatteryMonitoringEnabled = true
        self.batteryLevel = readBattery()
        self.isLiDARSupported = ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth)
        startMotionSensors()
    }

    func startMotionSensors() {
        if motionManager.isDeviceMotionAvailable && !motionManager.isDeviceMotionActive {
            motionManager.deviceMotionUpdateInterval = 1.0 / 30.0
            motionManager.startDeviceMotionUpdates(using: .xMagneticNorthZVertical, to: .main) { [weak self] data, _ in
                guard let self = self, let d = data else { return }
                let ax = d.userAcceleration.x + d.gravity.x
                let ay = d.userAcceleration.y + d.gravity.y
                let az = d.userAcceleration.z + d.gravity.z
                let p = d.attitude.pitch
                let r = d.attitude.roll
                let mf = d.magneticField.field
                let mag = sqrt(mf.x * mf.x + mf.y * mf.y + mf.z * mf.z)

                self.sensorLock.lock()
                self.rawAX = ax
                self.rawAY = ay
                self.rawAZ = az
                self.rawPitch = p
                self.rawRoll = r
                if mag > 0.1 {
                    self.rawEMF = mag
                }
                self.sensorLock.unlock()

                self.accelX = ax
                self.accelY = ay
                self.accelZ = az
                self.pitch = p
                self.roll = r
                if mag > 0.1 {
                    self.emfMicroTesla = mag
                }
                self.batteryLevel = self.readBattery()
            }
        }

        if CMAltimeter.isRelativeAltitudeAvailable() {
            altimeter.startRelativeAltitudeUpdates(to: .main) { [weak self] data, _ in
                guard let self = self, let d = data else { return }
                let kpa = d.pressure.doubleValue
                self.sensorLock.lock()
                self.rawPressure = kpa
                self.sensorLock.unlock()
                self.pressureKPa = kpa
            }
        }
    }

    func startLiDAR() {
        guard isLiDARSupported else { return }
        if arSession == nil {
            let session = ARSession()
            session.delegate = self
            arSession = session
        }
        let config = ARWorldTrackingConfiguration()
        config.frameSemantics.insert(.sceneDepth)
        arSession?.run(config, options: [.resetTracking])
        sensorLock.lock()
        rawLidarActive = true
        sensorLock.unlock()
        DispatchQueue.main.async {
            self.isLiDARRunning = true
        }
    }

    func stopLiDAR() {
        arSession?.pause()
        sensorLock.lock()
        rawLidarActive = false
        sensorLock.unlock()
        DispatchQueue.main.async {
            self.isLiDARRunning = false
        }
    }

    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        guard let depthMap = frame.sceneDepth?.depthMap else { return }
        CVPixelBufferLockBaseAddress(depthMap, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(depthMap, .readOnly) }

        let width = CVPixelBufferGetWidth(depthMap)
        let height = CVPixelBufferGetHeight(depthMap)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(depthMap)
        guard let base = CVPixelBufferGetBaseAddress(depthMap), width > 0, height > 0 else { return }

        var sampled = Array(repeating: Float(4.0), count: Self.lidarCols * Self.lidarRows)
        for gy in 0..<Self.lidarRows {
            let sy = min(height - 1, (gy * height) / Self.lidarRows)
            let rowPtr = base.advanced(by: sy * bytesPerRow).assumingMemoryBound(to: Float32.self)
            for gx in 0..<Self.lidarCols {
                let sx = min(width - 1, (gx * width) / Self.lidarCols)
                let val = rowPtr[sx]
                sampled[gy * Self.lidarCols + gx] = val.isFinite && val > 0.05 ? min(8.0, val) : 5.0
            }
        }

        sensorLock.lock()
        rawLidarGrid = sampled
        rawLidarActive = true
        sensorLock.unlock()

        DispatchQueue.main.async {
            self.lidarGridSnapshot = sampled
        }
    }

    // MARK: - Thread-safe getters for Lua/JS script runtime

    func getAX() -> Double { sensorLock.lock(); defer { sensorLock.unlock() }; return rawAX }
    func getAY() -> Double { sensorLock.lock(); defer { sensorLock.unlock() }; return rawAY }
    func getAZ() -> Double { sensorLock.lock(); defer { sensorLock.unlock() }; return rawAZ }
    func getPitch() -> Double { sensorLock.lock(); defer { sensorLock.unlock() }; return rawPitch }
    func getRoll() -> Double { sensorLock.lock(); defer { sensorLock.unlock() }; return rawRoll }
    func getEMF() -> Double { sensorLock.lock(); defer { sensorLock.unlock() }; return rawEMF }
    func getPressure() -> Double { sensorLock.lock(); defer { sensorLock.unlock() }; return rawPressure }
    func isLiDARLive() -> Bool { sensorLock.lock(); defer { sensorLock.unlock() }; return rawLidarActive }

    func getBattery() -> Double {
        readBattery()
    }

    func getLiDARDepth(gx: Int32, gy: Int32) -> Double {
        let cx = max(0, min(Self.lidarCols - 1, Int(gx)))
        let cy = max(0, min(Self.lidarRows - 1, Int(gy)))
        sensorLock.lock()
        let active = rawLidarActive
        let val = rawLidarGrid[cy * Self.lidarCols + cx]
        sensorLock.unlock()

        if active {
            return Double(val)
        }
        // Smooth procedural sonar wave when LiDAR camera is paused
        let t = CACurrentMediaTime() - simStartTime
        let dx = Double(cx) - 7.5
        let dy = Double(cy) - 5.5
        let dist = sqrt(dx * dx + dy * dy)
        let wave = 2.4 + sin(dist * 0.65 - t * 2.4) * 1.4
        return max(0.3, min(5.0, wave))
    }

    private func readBattery() -> Double {
        let lvl = UIDevice.current.batteryLevel
        return lvl < 0 ? 1.0 : Double(lvl)
    }
}
