import MetalKit
import QuartzCore
import SwiftUI

struct CRTUniformsSwift {
    var time: Float
    var scanlineStrength: Float
    var mode: Int32
    var padding: Float = 0
}

final class MetalCRTRenderer: NSObject, MTKViewDelegate {
    private let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private let pipelineState: MTLRenderPipelineState
    private let texture: MTLTexture
    private let stagingBuffer: UnsafeMutableRawPointer
    private let byteCount = CyberFramebuffer.pixelCount * MemoryLayout<UInt32>.size

    weak var runtime: CyberRuntime?
    var shaderMode: Int32 = 0
    var scanlineStrength: Float = 0.22
    private var lastFrameTimestamp: CFTimeInterval = CACurrentMediaTime()

    init?(mtkView: MTKView) {
        guard let dev = mtkView.device ?? MTLCreateSystemDefaultDevice(),
              let queue = dev.makeCommandQueue(),
              let library = dev.makeDefaultLibrary(),
              let vert = library.makeFunction(name: "crtVertexShader"),
              let frag = library.makeFunction(name: "crtFragmentShader") else {
            return nil
        }

        let desc = MTLRenderPipelineDescriptor()
        desc.vertexFunction = vert
        desc.fragmentFunction = frag
        desc.colorAttachments[0].pixelFormat = mtkView.colorPixelFormat

        guard let pipeline = try? dev.makeRenderPipelineState(descriptor: desc) else {
            return nil
        }

        let texDesc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba8Unorm,
            width: CyberFramebuffer.width,
            height: CyberFramebuffer.height,
            mipmapped: false
        )
        texDesc.usage = [.shaderRead]
        guard let tex = dev.makeTexture(descriptor: texDesc) else {
            return nil
        }

        self.device = dev
        self.commandQueue = queue
        self.pipelineState = pipeline
        self.texture = tex
        self.stagingBuffer = UnsafeMutableRawPointer.allocate(byteCount: byteCount, alignment: 16)
        memset(self.stagingBuffer, 0, byteCount)
        super.init()
    }

    deinit {
        stagingBuffer.deallocate()
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        let now = CACurrentMediaTime()
        let dt = min(0.05, max(0.001, now - lastFrameTimestamp))
        lastFrameTimestamp = now

        if let rt = runtime {
            rt.tickFrame(dt: dt)
            rt.framebuffer.copyPixels(into: stagingBuffer)
            let region = MTLRegionMake2D(0, 0, CyberFramebuffer.width, CyberFramebuffer.height)
            texture.replace(
                region: region,
                mipmapLevel: 0,
                withBytes: stagingBuffer,
                bytesPerRow: CyberFramebuffer.width * MemoryLayout<UInt32>.size
            )
        }

        guard let drawable = view.currentDrawable,
              let rpd = view.currentRenderPassDescriptor,
              let cmdBuf = commandQueue.makeCommandBuffer(),
              let encoder = cmdBuf.makeRenderCommandEncoder(descriptor: rpd) else {
            return
        }

        var uniforms = CRTUniformsSwift(
            time: Float(now.truncatingRemainder(dividingBy: 10000.0)),
            scanlineStrength: scanlineStrength,
            mode: shaderMode
        )

        encoder.setRenderPipelineState(pipelineState)
        encoder.setFragmentTexture(texture, index: 0)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<CRTUniformsSwift>.stride, index: 0)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        encoder.endEncoding()

        cmdBuf.present(drawable)
        cmdBuf.commit()
    }
}

struct MetalCRTView: UIViewRepresentable {
    @ObservedObject var runtime: CyberRuntime
    var theme: CyberTheme
    var scanlinesEnabled: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: MTLCreateSystemDefaultDevice())
        view.preferredFramesPerSecond = 60
        view.colorPixelFormat = .bgra8Unorm
        view.enableSetNeedsDisplay = false
        view.isPaused = false
        view.framebufferOnly = true
        view.backgroundColor = .black

        if let renderer = MetalCRTRenderer(mtkView: view) {
            renderer.runtime = runtime
            renderer.shaderMode = theme.metalShaderMode
            renderer.scanlineStrength = scanlinesEnabled ? 0.22 : 0.0
            context.coordinator.renderer = renderer
            view.delegate = renderer
        }
        return view
    }

    func updateUIView(_ uiView: MTKView, context: Context) {
        context.coordinator.renderer?.runtime = runtime
        context.coordinator.renderer?.shaderMode = theme.metalShaderMode
        context.coordinator.renderer?.scanlineStrength = scanlinesEnabled ? 0.22 : 0.0
    }

    final class Coordinator {
        var renderer: MetalCRTRenderer?
    }
}
