import AVFoundation
import Foundation

/// Observable audio player that loads a local audio file, provides
/// play/pause/seek controls, and pre-computes a waveform for display.
@MainActor
@Observable
final class AudioPlayer: NSObject, AVAudioPlayerDelegate {
    var isPlaying = false
    var currentTime: TimeInterval = 0
    var duration: TimeInterval = 0
    
    /// Downsampled RMS waveform buckets (200 values, each in 0…1).
    var waveformSamples: [Float] = []
    
    private var player: AVAudioPlayer?
    private var displayTimer: Timer?
    
    // MARK: - Lifecycle
    override init() {
        super.init()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleOtherPlayerDidStart(_:)),
            name: NSNotification.Name("AudioPlayerDidStartPlaying"),
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleStopAll),
            name: NSNotification.Name("AudioPlayerStopAll"),
            object: nil
        )
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    @objc private func handleOtherPlayerDidStart(_ notification: Notification) {
        if let sender = notification.object as? AudioPlayer, sender !== self {
            pause()
        }
    }
    
    // Stop all current playing audio instance
    @objc private func handleStopAll() {
        pause()
        seek(to: 0)
    }
    
    static func stopAll() {
        NotificationCenter.default.post(name: NSNotification.Name("AudioPlayerStopAll"), object: nil)
    }
    
    // MARK: - Public API
    func load(url: URL) {
        cleanup()
        guard let p = try? AVAudioPlayer(contentsOf: url) else { return }
        p.delegate = self
        p.prepareToPlay()
        player = p
        duration = p.duration
        
        // Extract waveform on a background thread to avoid blocking the UI
        Task.detached(priority: .userInitiated) { [weak self] in
            let samples = Self.extractWaveform(url: url)
            await MainActor.run { [weak self] in
                self?.waveformSamples = samples
            }
        }
    }
    
    func playPause() {
        guard let player else { return }
        if player.isPlaying {
            pause()
        } else {
            // Restart from beginning if already at the end
            if currentTime >= duration - 0.1 {
                player.currentTime = 0
                currentTime = 0
            }
            NotificationCenter.default.post(name: NSNotification.Name("AudioPlayerDidStartPlaying"), object: self)
            player.play()
            isPlaying = true
            startTimer()
        }
    }
    
    func pause() {
        guard let player else { return }
        if isPlaying {
            player.pause()
            isPlaying = false
            stopTimer()
        }
    }
    
    func seek(to time: TimeInterval) {
        let clamped = max(0, min(time, duration))
        player?.currentTime = clamped
        currentTime = clamped
    }
    
    // MARK: - AVAudioPlayerDelegate
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            self?.isPlaying = false
            self?.currentTime = self?.duration ?? 0
            self?.stopTimer()
        }
    }
    
    // MARK: - Private
    private func cleanup() {
        stopTimer()
        player?.stop()
        player = nil
        isPlaying = false
        currentTime = 0
        duration = 0
        waveformSamples = []
    }
    
    private func startTimer() {
        stopTimer()
        displayTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            guard let self, let player = self.player else { return }
            self.currentTime = player.currentTime
        }
    }
    
    private func stopTimer() {
        displayTimer?.invalidate()
        displayTimer = nil
    }
    
    /// Reads the audio file in chunks and returns ~200 RMS amplitude buckets.
    /// Called off the main actor so it's safe to run on any thread.
    nonisolated static func extractWaveform(url: URL, buckets: Int = 200) -> [Float] {
        guard let file = try? AVAudioFile(forReading: url) else { return [] }
        let totalFrames = Int(file.length)
        guard totalFrames > 0 else { return [] }
        
        let framesPerBucket = max(1, totalFrames / buckets)
        let readFormat = file.processingFormat
        guard let buffer = AVAudioPCMBuffer(
            pcmFormat: readFormat,
            frameCapacity: AVAudioFrameCount(framesPerBucket)
        ) else { return [] }
        
        var samples: [Float] = []
        samples.reserveCapacity(buckets)
        
        for _ in 0 ..< buckets {
            guard (try? file.read(into: buffer, frameCount: AVAudioFrameCount(framesPerBucket))) != nil,
                  buffer.frameLength > 0 else { break }
            
            let frameLength = Int(buffer.frameLength)
            let channelCount = Int(readFormat.channelCount)
            var sumSq: Float = 0
            
            if let data = buffer.floatChannelData {
                for ch in 0 ..< channelCount {
                    for i in 0 ..< frameLength {
                        let s = data[ch][i]
                        sumSq += s * s
                    }
                }
            }
            
            let rms = (sumSq / Float(max(1, frameLength * channelCount))).squareRoot()
            samples.append(rms)
        }
        
        return samples
    }
}
