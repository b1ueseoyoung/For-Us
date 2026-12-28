// 녹화에서 일정한 간격으로 그림을 뽑고, 앞과 같은 그림은 건너뛴다: swift frames.swift 녹화.mp4 폴더 간격(초)
import AVFoundation
import AppKit

let args = CommandLine.arguments, asset = AVURLAsset(url: URL(fileURLWithPath: args[1])), step = Double(args[3])!
let make = AVAssetImageGenerator(asset: asset)
make.requestedTimeToleranceBefore = .zero; make.requestedTimeToleranceAfter = .zero; make.maximumSize = CGSize(width: 400, height: 900)
let end = try await asset.load(.duration).seconds
var t = 0.0, n = 0, saved = 0, last = Data()
while t < end {
    if let image = try? await make.image(at: CMTime(seconds: t, preferredTimescale: 600)).image {
        let data = NSBitmapImageRep(cgImage: image).representation(using: .jpeg, properties: [.compressionFactor: 0.7])!
        if data != last { try data.write(to: URL(fileURLWithPath: String(format: "%@/%04d.jpg", args[2], n))); last = data; saved += 1 }
    }
    t += step; n += 1
}
print("\(saved)장, \(end)초")
