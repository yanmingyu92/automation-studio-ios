import Foundation
import PDFKit
import UIKit

enum DocumentFileStoreError: LocalizedError {
    case emptyScan
    case invalidImage
    case invalidPDF
    case invalidPath
    case missingPDF
    case restorationConflict

    var errorDescription: String? {
        switch self {
        case .emptyScan: "The scan did not contain any pages."
        case .invalidImage: "The selected image could not be read."
        case .invalidPDF: "The selected file is not a readable PDF."
        case .invalidPath: "The document path is invalid."
        case .missingPDF: "The local PDF is missing. Your metadata is still available."
        case .restorationConflict: "A replacement file already exists at the original PDF path."
        }
    }
}

enum DocumentFileStore {
    static let deletionCleanupFailedNotification = Notification.Name("DocKeeper.DocumentDeletionCleanupFailed")

    struct PendingPDFDeletion {
        let originalURL: URL
        let tombstoneURL: URL?
    }

    static func documentsDirectory() throws -> URL {
        let manager = FileManager.default
        let url = try manager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        ).appendingPathComponent("DocKeeper/Documents", isDirectory: true)
        try manager.createDirectory(at: url, withIntermediateDirectories: true)
        try migrateLegacyPDFs(to: url)
        return url
    }

    private static func migrateLegacyPDFs(to destination: URL) throws {
        let manager = FileManager.default
        guard let legacy = manager.urls(for: .documentDirectory, in: .userDomainMask).first?
            .appendingPathComponent("Documents", isDirectory: true),
              manager.fileExists(atPath: legacy.path) else { return }

        let files = try manager.contentsOfDirectory(
            at: legacy,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        )
        for source in files where source.pathExtension.lowercased() == "pdf" {
            guard try source.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else { continue }
            let target = destination.appendingPathComponent(source.lastPathComponent)
            guard !manager.fileExists(atPath: target.path) else { continue }
            try manager.moveItem(at: source, to: target)
        }
    }

    static func url(forRelativePath path: String) throws -> URL {
        guard !path.isEmpty, URL(fileURLWithPath: path).lastPathComponent == path else {
            throw DocumentFileStoreError.invalidPath
        }
        return try documentsDirectory().appendingPathComponent(path)
    }

    @discardableResult
    static func savePDF(_ data: Data) throws -> String {
        guard PDFDocument(data: data) != nil else {
            throw DocumentFileStoreError.invalidPDF
        }
        let name = "\(UUID().uuidString).pdf"
        let destination = try documentsDirectory().appendingPathComponent(name)
        try data.write(to: destination, options: .atomic)
        return name
    }

    static func pdfData(forRelativePath path: String) throws -> Data {
        let url = try url(forRelativePath: path)
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw DocumentFileStoreError.missingPDF
        }
        return try Data(contentsOf: url)
    }

    static func deletePDF(forRelativePath path: String) throws {
        let url = try url(forRelativePath: path)
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }

    static func makeTemporaryPDFShare(forRelativePath path: String, title: String, documentID: UUID) throws -> URL {
        let originalURL = try url(forRelativePath: path)
        let manager = FileManager.default
        guard manager.fileExists(atPath: originalURL.path) else {
            throw DocumentFileStoreError.missingPDF
        }

        let invalidCharacters = CharacterSet(charactersIn: "/\\").union(.controlCharacters)
        var filename = title.components(separatedBy: invalidCharacters).joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        filename = String(filename.prefix(80)).trimmingCharacters(in: .whitespacesAndNewlines)
        if filename.isEmpty || filename == "." || filename == ".." {
            filename = "Document"
        }

        let directory = manager.temporaryDirectory
            .appendingPathComponent("DocKeeper-PDF-Shares", isDirectory: true)
            .appendingPathComponent(documentID.uuidString, isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        let shareURL = directory.appendingPathComponent("\(filename).pdf")
        try manager.copyItem(at: originalURL, to: shareURL)
        return shareURL
    }

    static func removeTemporaryPDFShare(at url: URL) {
        try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
    }

    // Unsaved drafts exist only in memory, so a draft PDF would be orphaned if the app
    // is terminated while the editor is open. Their file names are recorded here so the
    // next launch can remove any that never became a saved document.
    private static let pendingDraftsKey = "documents.pendingDraftPDFs"

    static var registeredDraftPDFs: [String] {
        UserDefaults.standard.stringArray(forKey: pendingDraftsKey) ?? []
    }

    static func registerDraftPDF(_ path: String) {
        var paths = registeredDraftPDFs
        guard !paths.contains(path) else { return }
        paths.append(path)
        UserDefaults.standard.set(paths, forKey: pendingDraftsKey)
    }

    static func unregisterDraftPDF(_ path: String) {
        let paths = registeredDraftPDFs.filter { $0 != path }
        if paths.isEmpty {
            UserDefaults.standard.removeObject(forKey: pendingDraftsKey)
        } else {
            UserDefaults.standard.set(paths, forKey: pendingDraftsKey)
        }
    }

    private struct PendingPDFDeletionRecord: Codable {
        let originalPath: String
        let tombstoneName: String
    }

    private static let pendingDeletionsKey = "documents.pendingPDFDeletions"

    private static var pendingDeletionRecords: [PendingPDFDeletionRecord] {
        guard let data = UserDefaults.standard.data(forKey: pendingDeletionsKey) else { return [] }
        return (try? JSONDecoder().decode([PendingPDFDeletionRecord].self, from: data)) ?? []
    }

    private static func registerPDFDeletion(_ pending: PendingPDFDeletion, originalPath: String) {
        guard let tombstoneURL = pending.tombstoneURL else { return }
        var records = pendingDeletionRecords
        let record = PendingPDFDeletionRecord(
            originalPath: originalPath,
            tombstoneName: tombstoneURL.lastPathComponent
        )
        guard !records.contains(where: { $0.tombstoneName == record.tombstoneName }) else { return }
        records.append(record)
        let data = try? JSONEncoder().encode(records)
        UserDefaults.standard.set(data, forKey: pendingDeletionsKey)
    }

    private static func unregisterPDFDeletion(_ pending: PendingPDFDeletion) {
        guard let tombstoneName = pending.tombstoneURL?.lastPathComponent else { return }
        let records = pendingDeletionRecords.filter { $0.tombstoneName != tombstoneName }
        if records.isEmpty {
            UserDefaults.standard.removeObject(forKey: pendingDeletionsKey)
        } else {
            let data = try? JSONEncoder().encode(records)
            UserDefaults.standard.set(data, forKey: pendingDeletionsKey)
        }
    }

    static func beginPDFDeletion(forRelativePath path: String) throws -> PendingPDFDeletion {
        let originalURL = try url(forRelativePath: path)
        let manager = FileManager.default
        guard manager.fileExists(atPath: originalURL.path) else {
            return PendingPDFDeletion(originalURL: originalURL, tombstoneURL: nil)
        }
        let tombstoneURL = try documentsDirectory()
            .appendingPathComponent(".pending-delete-\(UUID().uuidString)")
        let pending = PendingPDFDeletion(originalURL: originalURL, tombstoneURL: tombstoneURL)
        // Register before moving so even termination between the two operations is recoverable.
        registerPDFDeletion(pending, originalPath: path)
        do {
            try manager.moveItem(at: originalURL, to: tombstoneURL)
        } catch {
            unregisterPDFDeletion(pending)
            throw error
        }
        return pending
    }

    static func rollbackPDFDeletion(_ pending: PendingPDFDeletion) throws {
        guard let tombstoneURL = pending.tombstoneURL,
              FileManager.default.fileExists(atPath: tombstoneURL.path) else {
            unregisterPDFDeletion(pending)
            return
        }
        guard !FileManager.default.fileExists(atPath: pending.originalURL.path) else {
            throw DocumentFileStoreError.restorationConflict
        }
        try FileManager.default.moveItem(at: tombstoneURL, to: pending.originalURL)
        unregisterPDFDeletion(pending)
    }

    static func finishPDFDeletion(_ pending: PendingPDFDeletion) throws {
        if let tombstoneURL = pending.tombstoneURL,
           FileManager.default.fileExists(atPath: tombstoneURL.path) {
            try FileManager.default.removeItem(at: tombstoneURL)
        }
        unregisterPDFDeletion(pending)
    }

    /// Restores interrupted deletions for saved records and purges only unreferenced tombstones.
    /// If both files exist, the tombstone remains available as a conflict recovery copy.
    static func retryPendingPDFDeletions(keepingReferencedPDFPaths referencedPaths: Set<String>) throws {
        let directory = try documentsDirectory()
        let manager = FileManager.default
        var firstError: Error?

        for record in pendingDeletionRecords {
            let pending = PendingPDFDeletion(
                originalURL: directory.appendingPathComponent(record.originalPath),
                tombstoneURL: directory.appendingPathComponent(record.tombstoneName)
            )
            let tombstoneExists = manager.fileExists(atPath: pending.tombstoneURL?.path ?? "")
            if tombstoneExists && referencedPaths.contains(record.originalPath) {
                if manager.fileExists(atPath: pending.originalURL.path) { continue }
                do {
                    try rollbackPDFDeletion(pending)
                } catch {
                    if firstError == nil { firstError = error }
                }
                continue
            }
            do {
                try finishPDFDeletion(pending)
            } catch {
                if firstError == nil { firstError = error }
            }
        }

        if let firstError { throw firstError }
    }

    static func makePDF(from images: [UIImage]) throws -> Data {
        guard !images.isEmpty else { throw DocumentFileStoreError.emptyScan }
        let firstBounds = CGRect(origin: .zero, size: images[0].size)
        let renderer = UIGraphicsPDFRenderer(bounds: firstBounds)
        let data = renderer.pdfData { context in
            for image in images {
                let bounds = CGRect(origin: .zero, size: image.size)
                context.beginPage(withBounds: bounds, pageInfo: [:])
                image.draw(in: bounds)
            }
        }
        guard PDFDocument(data: data) != nil else { throw DocumentFileStoreError.invalidPDF }
        return data
    }

    static func thumbnail(forPDFData data: Data) -> Data? {
        guard let page = PDFDocument(data: data)?.page(at: 0) else { return nil }
        let image = page.thumbnail(of: CGSize(width: 360, height: 480), for: .cropBox)
        return image.jpegData(compressionQuality: 0.82)
    }
}
