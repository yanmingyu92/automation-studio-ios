import Foundation

struct DocumentExportSnapshot: Sendable {
    let id: UUID
    let title: String
    let merchant: String
    let category: String
    let purchaseDate: Date?
    let expiryDate: Date?
    let renewalDate: Date?
    let notes: String
    let tags: [String]
    let ocrText: String
    let originalPDFFilename: String
    let thumbnailData: Data?
    let remindersEnabled: Bool
    let reminderLeadDays: Int
    let createdAt: Date
    let updatedAt: Date
    let paperlessStatus: String
    let paperlessTaskID: String?
    let lastPaperlessAttempt: Date?
}

struct DocumentExportArchive: Codable {
    struct ExportedDocument: Codable {
        let id: UUID
        let title: String
        let merchant: String
        let category: String
        let purchaseDate: Date?
        let expiryDate: Date?
        let renewalDate: Date?
        let notes: String
        let tags: [String]
        let ocrText: String
        let originalPDFFilename: String
        let pdfData: Data
        let thumbnailData: Data?
        let remindersEnabled: Bool
        let reminderLeadDays: Int
        let createdAt: Date
        let updatedAt: Date
        let paperlessStatus: String
        let paperlessTaskID: String?
        let lastPaperlessAttempt: Date?
    }

    let format: String
    let version: Int
    let exportedAt: Date
    let documents: [ExportedDocument]
}

enum DocumentExportService {
    static func makeArchive(for snapshots: [DocumentExportSnapshot]) async throws -> URL {
        try await Task.detached(priority: .userInitiated) {
            try makeArchiveInBackground(for: snapshots)
        }.value
    }

    private static func makeArchiveInBackground(for snapshots: [DocumentExportSnapshot]) throws -> URL {
        let exported = try snapshots.map { snapshot in
            try Task.checkCancellation()
            return DocumentExportArchive.ExportedDocument(
                id: snapshot.id,
                title: snapshot.title,
                merchant: snapshot.merchant,
                category: snapshot.category,
                purchaseDate: snapshot.purchaseDate,
                expiryDate: snapshot.expiryDate,
                renewalDate: snapshot.renewalDate,
                notes: snapshot.notes,
                tags: snapshot.tags,
                ocrText: snapshot.ocrText,
                originalPDFFilename: snapshot.originalPDFFilename,
                pdfData: try DocumentFileStore.pdfData(forRelativePath: snapshot.originalPDFFilename),
                thumbnailData: snapshot.thumbnailData,
                remindersEnabled: snapshot.remindersEnabled,
                reminderLeadDays: snapshot.reminderLeadDays,
                createdAt: snapshot.createdAt,
                updatedAt: snapshot.updatedAt,
                paperlessStatus: snapshot.paperlessStatus,
                paperlessTaskID: snapshot.paperlessTaskID,
                lastPaperlessAttempt: snapshot.lastPaperlessAttempt
            )
        }
        try Task.checkCancellation()
        let archive = DocumentExportArchive(
            format: "DocKeeper portable document archive",
            version: 1,
            exportedAt: .now,
            documents: exported
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(archive)
        try Task.checkCancellation()
        let name = "DocKeeper-Export-\(ISO8601DateFormatter().string(from: .now))-\(UUID().uuidString).json"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try data.write(to: url, options: .atomic)
        return url
    }
}
