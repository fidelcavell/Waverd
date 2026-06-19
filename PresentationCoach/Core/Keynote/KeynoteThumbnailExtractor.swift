import Foundation
import AppKit

final class KeynoteThumbnailExtractor {
    static let shared = KeynoteThumbnailExtractor()
    
    private init() {}
    
    /// Extracts thumbnails for the given presentation ID.
    /// It saves the thumbnails as 1.jpg, 2.jpg... in Application Support/PresentationCoach/Thumbnails/{presentationID}/
    func extractThumbnails(for presentationID: UUID, keynotePath: String) async {
        let fileManager = FileManager.default
        guard let appSupportURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return }
        
        let thumbnailsDir = appSupportURL.appendingPathComponent("PresentationCoach/Thumbnails/\(presentationID.uuidString)", isDirectory: true)
        
        // Check if we already have thumbnails (avoid re-exporting if they exist)
        if fileManager.fileExists(atPath: thumbnailsDir.path) {
            let existingFiles = try? fileManager.contentsOfDirectory(atPath: thumbnailsDir.path)
            if let count = existingFiles?.count, count > 0 {
                print("DEBUG: Thumbnails already exist for \(presentationID). Skipping extraction.")
                return
            }
        }
        
        do {
            try fileManager.createDirectory(at: thumbnailsDir, withIntermediateDirectories: true, attributes: nil)
            
            // Create a temporary folder for AppleScript to export to
            let tempDirName = "KeynoteExport_\(UUID().uuidString)"
            let tempExportDir = fileManager.temporaryDirectory.appendingPathComponent(tempDirName)
            try fileManager.createDirectory(at: tempExportDir, withIntermediateDirectories: true, attributes: nil)
            
            print("DEBUG: Extracting Keynote thumbnails to \(tempExportDir.path)")
            
            // Note: AppleScript needs an HFS path (Macintosh HD:...) or a POSIX file wrapper.
            // Since macOS Sierra, POSIX file works fine.
            let appleScript = """
            tell application "Keynote"
                set docPath to "\(keynotePath)"
                set targetDoc to missing value
                
                -- Try to find the document by path
                repeat with d in documents
                    try
                        if POSIX path of (file of d as alias) is docPath then
                            set targetDoc to d
                            exit repeat
                        end if
                    end try
                end repeat
                
                -- Fallback to front document if not found by path
                if targetDoc is missing value then
                    set targetDoc to front document
                end if
                
                set targetFolder to POSIX file "\(tempExportDir.path)" as alias
                export targetDoc as slide images to file targetFolder with properties {image format:JPEG, compression factor:0.5}
            end tell
            """
            
            var error: NSDictionary?
            if let scriptObject = NSAppleScript(source: appleScript) {
                // Execute AppleScript on main thread as it interacts with another GUI app
                await MainActor.run {
                    scriptObject.executeAndReturnError(&error)
                }
                if let err = error {
                    print("DEBUG: AppleScript error exporting thumbnails: \(err)")
                    // Even if there's an error, maybe some files were exported. We'll proceed to check.
                }
            }
            
            // After export, Keynote creates files like DocumentName.001.jpeg.
            // We need to read the contents of tempExportDir, sort alphabetically, and rename to 1.jpg, 2.jpg.
            let exportedFiles = try fileManager.contentsOfDirectory(atPath: tempExportDir.path)
                .filter { $0.lowercased().hasSuffix(".jpeg") || $0.lowercased().hasSuffix(".jpg") }
                .sorted()
            
            for (index, fileName) in exportedFiles.enumerated() {
                let slideNumber = index + 1
                let sourceURL = tempExportDir.appendingPathComponent(fileName)
                let destURL = thumbnailsDir.appendingPathComponent("\(slideNumber).jpg")
                
                // If destination exists, remove it
                if fileManager.fileExists(atPath: destURL.path) {
                    try fileManager.removeItem(at: destURL)
                }
                
                try fileManager.moveItem(at: sourceURL, to: destURL)
            }
            
            // Cleanup temp dir
            try fileManager.removeItem(at: tempExportDir)
            print("DEBUG: Successfully extracted \(exportedFiles.count) thumbnails for \(presentationID)")
            
        } catch {
            print("DEBUG: Failed to extract thumbnails: \(error)")
        }
    }
    
    func getThumbnailURL(for presentationID: UUID, slideNumber: Int) -> URL? {
        let fileManager = FileManager.default
        guard let appSupportURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        
        let destURL = appSupportURL.appendingPathComponent("PresentationCoach/Thumbnails/\(presentationID.uuidString)/\(slideNumber).jpg")
        if fileManager.fileExists(atPath: destURL.path) {
            return destURL
        }
        return nil
    }
}
