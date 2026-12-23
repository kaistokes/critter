// Records docs/showcase.gif: swift scripts/record-showcase.swift <Critter binary> <output.gif>
// Needs Screen Recording permission for the app you run it from. It captures only the scene, without your pointer.
import AppKit
import ScreenCaptureKit
import UniformTypeIdentifiers

let scene = Process(), pipe = Pipe()
scene.executableURL = URL(fileURLWithPath: CommandLine.arguments[1])
scene.arguments = ["--showcase"]
scene.standardOutput = pipe
try scene.run()
let numbers = String(decoding: pipe.fileHandleForReading.availableData, as: UTF8.self)
    .trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ",").compactMap { Double($0) }
let region = CGRect(x: numbers[0], y: numbers[1], width: numbers[2], height: numbers[3])

final class Recorder: NSObject, SCStreamOutput {
    private(set) var frames: [(image: CGImage, bytes: Data, at: Double)] = []
    private let context = CIContext()

    func stream(_ stream: SCStream, didOutputSampleBuffer buffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard let pixels = buffer.imageBuffer else { return }
        let picture = CIImage(cvPixelBuffer: pixels)
        guard let image = context.createCGImage(picture, from: picture.extent), let bytes = image.dataProvider?.data as Data?,
              bytes != frames.last?.bytes else { return }
        frames.append((image, bytes, buffer.presentationTimeStamp.seconds))
    }
}

let recorder = Recorder()
let display = try await SCShareableContent.current.displays.first { $0.frame.contains(region.origin) }!
let settings = SCStreamConfiguration()
settings.sourceRect = region.offsetBy(dx: -display.frame.minX, dy: -display.frame.minY)
(settings.width, settings.height) = (Int(region.width * 2), Int(region.height * 2))
settings.showsCursor = false
settings.minimumFrameInterval = CMTime(value: 1, timescale: 15)
let stream = SCStream(filter: SCContentFilter(display: display, excludingWindows: []), configuration: settings, delegate: nil)
try stream.addStreamOutput(recorder, type: .screen, sampleHandlerQueue: DispatchQueue(label: "frames"))
try await stream.startCapture()
try await Task.sleep(for: .seconds(11.5))
try await stream.stopCapture()
let end = CMClockGetTime(CMClockGetHostTimeClock()).seconds
scene.waitUntilExit()

// Still moments become one long frame, which keeps the file small.
let frames = recorder.frames
let output = URL(fileURLWithPath: CommandLine.arguments[2]) as CFURL
let gif = CGImageDestinationCreateWithURL(output, UTType.gif.identifier as CFString, frames.count, nil)!
CGImageDestinationSetProperties(gif, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
for (i, frame) in frames.enumerated() {
    let next = i + 1 < frames.count ? frames[i + 1].at : end
    let delay = [kCGImagePropertyGIFUnclampedDelayTime: max(0.04, next - frame.at)]
    CGImageDestinationAddImage(gif, frame.image, [kCGImagePropertyGIFDictionary: delay] as CFDictionary)
}
guard CGImageDestinationFinalize(gif) else { fatalError("Couldn't write the GIF") }
print("\(frames.count) frames")
