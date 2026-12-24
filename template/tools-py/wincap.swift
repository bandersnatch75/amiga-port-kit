import ScreenCaptureKit
import CoreImage
import Foundation
// wcap PID SECONDS OUTDIR : the window of that process only; each frame's mean; frames that jump saved
import AppKit
setbuf(stdout, nil)
_ = NSApplication.shared
let pid = Int32(CommandLine.arguments[1])!, secs = Double(CommandLine.arguments[2])!, dir = CommandLine.arguments[3]
final class Out: NSObject, SCStreamOutput, SCStreamDelegate {
  var raw = 0
  func stream(_ s: SCStream, didStopWithError e: Error) { print("stopped", e) }
  var last = -1.0, n = 0, saved = 0, keep = 0
  let ctx = CIContext()
  func stream(_ s: SCStream, didOutputSampleBuffer b: CMSampleBuffer, of t: SCStreamOutputType) {
    raw += 1
    guard let p = CMSampleBufferGetImageBuffer(b) else { return }
    CVPixelBufferLockBaseAddress(p, .readOnly)
    let w = CVPixelBufferGetWidth(p), h = CVPixelBufferGetHeight(p), r = CVPixelBufferGetBytesPerRow(p)
    let q = CVPixelBufferGetBaseAddress(p)!.assumingMemoryBound(to: UInt8.self)
    var sum = 0, c = 0
    for y in stride(from: 40, to: h, by: 4) { for x in stride(from: 0, to: w, by: 4) { let o = y*r+x*4; sum += Int(q[o])+Int(q[o+1])+Int(q[o+2]); c += 3 } }
    CVPixelBufferUnlockBaseAddress(p, .readOnly)
    let m = Double(sum)/Double(c); let ts = CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(b))
    if last >= 0 && abs(m-last) > 1.0 { print(String(format: "%d t=%.3f %.1f -> %.1f", n, ts, last, m)); keep = 2 }
    if keep > 0 && saved < 60 { keep -= 1; saved += 1
      let im = CIImage(cvPixelBuffer: p)
      try? ctx.writePNGRepresentation(of: im, to: URL(fileURLWithPath: "\(dir)/f\(String(format: "%05d", n)).png"), format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB()) }
    last = m; n += 1
  }
}
let o = Out()
let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
guard let w = content.windows.filter({ $0.owningApplication?.processID == pid && $0.frame.height > 400 }).first else { print("no window"); exit(1) }
let c = SCStreamConfiguration(); c.width = 480; c.height = 314; c.minimumFrameInterval = CMTime(value: 1, timescale: 120); c.pixelFormat = kCVPixelFormatType_32BGRA; c.showsCursor = false
let st = SCStream(filter: SCContentFilter(desktopIndependentWindow: w), configuration: c, delegate: o)
try st.addStreamOutput(o, type: .screen, sampleHandlerQueue: DispatchQueue(label: "q"))
try await st.startCapture()
try await Task.sleep(nanoseconds: UInt64(secs*1e9))
try await st.stopCapture()
print("frames", o.n, "raw", o.raw, w.frame, w.isOnScreen)
