// 녹화에서 일정한 간격으로 그림을 뽑는다: swift frames.swift 녹화.mp4 폴더 간격(초)
import AVFoundation
import AppKit

let args = CommandLine.arguments, asset = AVURLAsset(url: URL(fileURLWithPath: args[1])), step = Double(args[3])!
let make = AVAssetImageGenerator(asset: asset)
make.requestedTimeToleranceBefore = .zero; make.requestedTimeToleranceAfter = .zero; make.maximumSize = CGSize(width: 400, height: 900)
let end = try await asset.load(.duration).seconds
var t = 0.0, n = 0
while t < end {
    if let image = try? await make.image(at: CMTime(seconds: t, preferredTimescale: 600)).image {
        try NSBitmapImageRep(cgImage: image).representation(using: .jpeg, properties: [.compressionFactor: 0.7])!.write(to: URL(fileURLWithPath: String(format: "%@/%04d.jpg", args[2], n)))
    }
    t += step; n += 1
}
print("\(n)장, \(end)초")
