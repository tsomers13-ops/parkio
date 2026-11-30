// Cuts the full take into per-scene clips from the timestamps the demo test wrote.
//   swift cut-clips.swift <full.mp4> <marks.txt> <record-start-file> <output-dir> [suffix]
// Each scene's clip runs from half a second before "begin" to half a second after "end".
import AVFoundation
import Foundation

let args = CommandLine.arguments
guard args.count >= 5 else { print("usage: cut-clips.swift full.mp4 marks.txt record-start out-dir [suffix]"); exit(2) }
let full = URL(fileURLWithPath: args[1])
let startEpoch = Double(try String(contentsOfFile: args[3], encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines))!
let outDir = args[4]
let suffix = args.count > 5 ? args[5] : ""

var begins: [String: Double] = [:], ends: [String: Double] = [:]
for line in try String(contentsOfFile: args[2], encoding: .utf8).split(separator: "\n") {
    let parts = line.split(separator: " ")
    guard parts.count == 3, let time = Double(parts[2]) else { continue }
    if parts[1] == "begin" { begins[String(parts[0])] = time } else { ends[String(parts[0])] = time }
}

let asset = AVURLAsset(url: full)
let total = try await asset.load(.duration).seconds
let titles = ["scene-01": "home", "scene-02": "map", "scene-03": "festival-chip", "scene-04": "booth-menu",
              "scene-05": "tracker", "scene-06": "festival-list", "scene-07": "my-day", "scene-08": "festival-off"]
for name in begins.keys.sorted() {
    guard let end = ends[name] else { continue }
    let from = max(0, begins[name]! - startEpoch - 0.5)
    let to = min(total, end - startEpoch + 0.5)
    let out = URL(fileURLWithPath: outDir).appendingPathComponent("\(name)-\(titles[name] ?? "scene")\(suffix).mp4")
    try? FileManager.default.removeItem(at: out)
    let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality)!
    session.timeRange = CMTimeRange(start: CMTime(seconds: from, preferredTimescale: 600),
                                    end: CMTime(seconds: to, preferredTimescale: 600))
    try await session.export(to: out, as: .mp4)
    print(String(format: "%@  %.1f s", out.lastPathComponent, to - from))
}
