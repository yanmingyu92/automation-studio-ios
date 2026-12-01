import UIKit

@MainActor
final class IdleTimerActivityCoordinator {
    static let shared = IdleTimerActivityCoordinator()

    private var activityIDs: Set<UUID> = []

    private init() {}

    func acquire() -> UUID {
        let id = UUID()
        activityIDs.insert(id)
        updateIdleTimer()
        return id
    }

    func release(_ id: UUID) {
        guard activityIDs.remove(id) != nil else { return }
        updateIdleTimer()
    }

    private func updateIdleTimer() {
        UIApplication.shared.isIdleTimerDisabled = !activityIDs.isEmpty
    }
}
