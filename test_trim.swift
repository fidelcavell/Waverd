import AVFoundation
import Foundation

func trimAudio(sourceURL: URL, startTime: TimeInterval, endTime: TimeInterval) async throws -> URL {
    let asset = AVURLAsset(url: sourceURL)
    let exportSession = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A)!
    
    let destURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".m4a")
    exportSession.outputURL = destURL
    exportSession.outputFileType = .m4a
    
    let start = CMTime(seconds: startTime, preferredTimescale: 600)
    let end = CMTime(seconds: endTime, preferredTimescale: 600)
    exportSession.timeRange = CMTimeRange(start: start, end: end)
    
    await exportSession.export()
    
    if let error = exportSession.error {
        throw error
    }
    return destURL
}
