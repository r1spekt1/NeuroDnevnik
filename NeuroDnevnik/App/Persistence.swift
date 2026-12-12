import Foundation
import SwiftData

enum Persistence {
    static let schema = Schema([Attack.self, MedicationIntake.self, DailyContext.self, TherapyPlan.self])

    /// On-disk store with iOS Data Protection `.complete` on the store files.
    static func makeContainer() -> ModelContainer {
        let dir = URL.applicationSupportDirectory
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appending(path: "NeuroDnevnik.store")
        do {
            let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
            protect(directory: dir)
            return container
        } catch {
            // A broken store must not block the app during the demo: fall back to memory.
            print("SwiftData store failed (\(error)); using in-memory store")
            return makeInMemory()
        }
    }

    static func makeInMemory() -> ModelContainer {
        try! ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true))
    }

    private static func protect(directory: URL) {
        let fm = FileManager.default
        let files = (try? fm.contentsOfDirectory(atPath: directory.path)) ?? []
        for f in files where f.hasPrefix("NeuroDnevnik.store") {
            try? fm.setAttributes([.protectionKey: FileProtectionType.complete],
                                  ofItemAtPath: directory.appending(path: f).path)
        }
    }
}
