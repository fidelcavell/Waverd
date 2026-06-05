import AVFoundation
import Foundation

enum AudioTrimmer {
    /// Trims an audio file to the specified time range and returns the URL of the new file.
    static func trim(sourceURL: URL, start: TimeInterval, end: TimeInterval) async throws -> URL {
        let asset = AVURLAsset(url: sourceURL)
        guard let exportSession = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
            throw NSError(domain: "AudioTrimmer", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to create AVAssetExportSession"])
        }
        
        let documentsDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let destURL = documentsDir.appendingPathComponent("topic-\(UUID().uuidString).m4a")
        
        exportSession.outputURL = destURL
        exportSession.outputFileType = .m4a
        
        let startTime = CMTime(seconds: start, preferredTimescale: 600)
        let endTime = CMTime(seconds: end, preferredTimescale: 600)
        exportSession.timeRange = CMTimeRange(start: startTime, end: endTime)
        
        return try await withCheckedThrowingContinuation { continuation in
            exportSession.exportAsynchronously {
                switch exportSession.status {
                case .completed:
                    continuation.resume(returning: destURL)
                case .failed:
                    continuation.resume(throwing: exportSession.error ?? NSError(domain: "AudioTrimmer", code: 2, userInfo: nil))
                case .cancelled:
                    continuation.resume(throwing: NSError(domain: "AudioTrimmer", code: 3, userInfo: [NSLocalizedDescriptionKey: "Export cancelled"]))
                default:
                    continuation.resume(throwing: NSError(domain: "AudioTrimmer", code: 4, userInfo: [NSLocalizedDescriptionKey: "Unknown export error"]))
                }
            }
        }
    }
}
