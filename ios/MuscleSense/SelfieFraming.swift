import Foundation

/// Compare the span at the same subject distance, not a lens name or a
/// resolution. A square sensor can keep more of a standing person's arms in
/// frame than a 16:9 crop at the same horizontal field of view.
nonisolated struct SelfieFraming {
    let width: Int
    let height: Int
    let horizontalDegrees: Double

    var compatible: Bool {
        // The capture writer encodes native buffers directly. Keep a bounded
        // 30 fps stream for simultaneous H.264 recording and Vision.
        min(width,height) >= 480 && max(width,height) <= 1920 &&
        width * height <= 1920 * 1080 && width.isMultiple(of:2) && height.isMultiple(of:2)
    }

    private var coverage: Double {
        guard horizontalDegrees > 0, horizontalDegrees < 180, compatible else { return 0 }
        let span = tan(horizontalDegrees * .pi / 360)
        return span * span * Double(height) / Double(width)
    }

    func expands(_ other: Self) -> Bool {
        coverage > other.coverage * 1.01
    }

    func preferred(over other: Self) -> Bool {
        if expands(other) { return true }
        if other.expands(self) { return false }
        // For equivalent coverage stay near 720p to reduce heat.
        return abs(max(width,height) - 1280) < abs(max(other.width,other.height) - 1280)
    }
}

#if os(iOS)
import AVFoundation

nonisolated struct SelfieLenses {
    struct Choice {
        let device: AVCaptureDevice
        let format: AVCaptureDevice.Format?
    }
    let standard: AVCaptureDevice?
    let wider: Choice?

    enum Options { case checking, unavailable, standard, widest, selectable }

    @concurrent static func options() async -> Options {
        let lenses = discover()
        switch (lenses.standard,lenses.wider) {
        case (nil,nil): return .unavailable
        case (nil,_): return .widest
        case (_,nil): return .standard
        default: return .selectable
        }
    }

    static func discover() -> Self {
        let devices = AVCaptureDevice.DiscoverySession(
            deviceTypes:[.builtInUltraWideCamera,.builtInWideAngleCamera,.builtInTrueDepthCamera],
            mediaType:.video,position:.front
        ).devices
        let ultra = devices.first { $0.deviceType == .builtInUltraWideCamera }
        let standard = devices.first { $0.deviceType == .builtInWideAngleCamera }
            ?? devices.first { $0.deviceType == .builtInTrueDepthCamera }
        if let ultra {
            return Self(standard:standard,wider:Choice(device:ultra,format:widestFormat(ultra)))
        }
        guard let standard,let best = widestFormat(standard) else {
            return Self(standard:standard,wider:nil)
        }
        let regular = standard.formats.first { format in
            let dimensions = format.formatDescription.dimensions
            return dimensions.width == 1280 && dimensions.height == 720 && supportsVideo(format)
        } ?? standard.activeFormat
        let wider = framing(best,standard).expands(framing(regular,standard))
        return Self(standard:standard,wider:wider ? Choice(device:standard,format:best) : nil)
    }

    private static func framing(_ format: AVCaptureDevice.Format,_ camera: AVCaptureDevice) -> SelfieFraming {
        let size = format.formatDescription.dimensions
        let corrected = camera.isGeometricDistortionCorrectionEnabled
        var field = corrected ? format.geometricDistortionCorrectedVideoFieldOfView : format.videoFieldOfView
        if #available(iOS 26.0,*), format.supportedDynamicAspectRatios.contains(.ratio1x1) {
            field = format.videoFieldOfView(for:.ratio1x1,geometricDistortionCorrected:corrected)
        }
        return SelfieFraming(width:Int(size.width),height:Int(size.height),horizontalDegrees:Double(field))
    }

    private static func supportsVideo(_ format: AVCaptureDevice.Format) -> Bool {
        let pixel = CMFormatDescriptionGetMediaSubType(format.formatDescription)
        return (pixel == kCVPixelFormatType_420YpCbCr8BiPlanarFullRange ||
                pixel == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange) &&
            !format.unsupportedCaptureOutputClasses.contains { $0 == AVCaptureVideoDataOutput.self } &&
            format.videoSupportedFrameRateRanges.contains { $0.minFrameRate <= 30 && $0.maxFrameRate >= 30 }
    }

    private static func widestFormat(_ device: AVCaptureDevice) -> AVCaptureDevice.Format? {
        var best: AVCaptureDevice.Format?
        for format in device.formats where supportsVideo(format) {
            let candidate = framing(format,device)
            guard candidate.compatible else { continue }
            if let current = best, !candidate.preferred(over:framing(current,device)) { continue }
            best = format
        }
        return best
    }

    static func configure(_ device: AVCaptureDevice, format: AVCaptureDevice.Format?) throws {
        try device.lockForConfiguration()
        defer { device.unlockForConfiguration() }
        if let format {
            device.activeFormat = format
            if #available(iOS 18.0,*), device.isAutoVideoFrameRateEnabled {
                device.isAutoVideoFrameRateEnabled = false
            }
            if #available(iOS 26.0,*), format.supportedDynamicAspectRatios.contains(.ratio1x1) {
                device.setDynamicAspectRatio(.ratio1x1,completionHandler:nil)
            }
            if !device.isCenterStageActive {
                let interval = CMTime(value:1,timescale:30)
                device.activeVideoMinFrameDuration = interval
                device.activeVideoMaxFrameDuration = interval
            }
        }
        // AVFoundation's raw zoom scale starts at 1, even on ultra-wide lenses.
        device.videoZoomFactor = max(1,device.minAvailableVideoZoomFactor)
    }
}
#endif
