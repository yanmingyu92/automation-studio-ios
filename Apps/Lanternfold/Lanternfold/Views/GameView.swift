import StoreKit
import SwiftData
import SwiftUI

struct GameView: View {
    let source: PuzzleSource

    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Environment(Navigator.self) private var navigator
    @Environment(StoreManager.self) private var store
    @AppStorage(SettingKey.showTimer) private var showTimer = true
    @State private var session: GameSession?
    @State private var failure: String?
    @State private var canRetryFailure = true
    @State private var generationBatch = 0
    @State private var saveFailure: String?
    @State private var confirmingClear = false
    @State private var isPanningBoard = false
    @State private var hintRevealRequest = 0
    @ScaledMetric(relativeTo: .body) private var minimumCellSide = 44.0
    @State private var solvedAt: Date?
    @State private var reminderNote: String?
    @Query private var records: [PuzzleRecord]
    @Environment(\.requestReview) private var requestReview
    @AppStorage("lastReviewRequest") private var lastReviewRequest = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.displayScale) private var displayScale

    private enum ScrollTarget: Hashable {
        case board
    }

    private enum BoardViewport: Hashable {
        case coordinateSpace
    }

    var body: some View {
        Group {
            if let session {
                play(session)
            } else if let failure {
                ContentUnavailableView {
                    Label("This garden could not be opened", decorativeSymbol: "exclamationmark.triangle")
                } description: {
                    Text(failure)
                } actions: {
                    if canRetryFailure {
                        Button("Try again") {
                            self.failure = nil
                            Task { await load() }
                        }
                    }
                }
            } else {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("Laying out the garden…")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(Palette.background.ignoresSafeArea())
        .navigationTitle(source.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("How to play", systemImage: "questionmark.circle") { navigator.showingRules = true }
            }
        }
        .task { await load() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                if !navigator.showingRules && !navigator.showingPaywall { session?.resume() }
            } else {
                session?.pause()
                saveProgress()
            }
        }
        .onChange(of: navigator.showingRules || navigator.showingPaywall) { _, showing in
            if showing { session?.pause() } else if scenePhase == .active { session?.resume() }
        }
        .onDisappear {
            session?.pause()
            saveProgress()
        }
    }

    private func load() async {
        guard session == nil else {
            session?.resume()
            return
        }
        let key = source.key
        var descriptor = FetchDescriptor<PuzzleRecord>(predicate: #Predicate { $0.key == key })
        descriptor.fetchLimit = 1
        do {
            var corruptRecord: PuzzleRecord?
            if let existing = try context.fetch(descriptor).first {
                if let restored = GameSession(source: source, record: existing) {
                    start(restored)
                    return
                }
                corruptRecord = existing
            }
            let puzzle = try await PuzzleFactory.make(source, batch: generationBatch)
            guard !Task.isCancelled else { return }
            let record = try PuzzleRecord(source: source, puzzle: puzzle)
            if let corruptRecord {
                context.delete(corruptRecord)
            }
            context.insert(record)
            try context.save()
            guard let fresh = GameSession(source: source, record: record) else {
                failure = "The saved puzzle data is unreadable."
                return
            }
            start(fresh)
        } catch {
            guard !Task.isCancelled else { return }
            if let generationError = error as? PuzzleGenerator.GenerationError {
                switch generationError {
                case .unsupportedSize:
                    canRetryFailure = false
                case .constraintsUnsatisfied:
                    generationBatch += 1
                    canRetryFailure = true
                }
            } else {
                canRetryFailure = true
            }
            failure = error.localizedDescription
        }
    }

    private func start(_ session: GameSession) {
        session.onPersist = { saveProgress() }
        self.session = session
        if !navigator.showingRules && !navigator.showingPaywall {
            session.resume()
        }
    }

    @discardableResult
    private func saveProgress() -> Bool {
        do {
            try context.save()
            saveFailure = nil
            return true
        } catch {
            saveFailure = error.localizedDescription
            return false
        }
    }

    // MARK: Play

    private func play(_ session: GameSession) -> some View {
        GeometryReader { screen in
            let boardLimit = max(240, min(720, screen.size.height - 230, screen.size.width - 32))
            playContent(session, boardLimit: boardLimit)
        }
    }

    private func playContent(_ session: GameSession, boardLimit: CGFloat) -> some View {
        let boardSide = max(boardLimit, CGFloat(session.puzzle.size) * minimumCellSide)
        let needsPanning = boardSide > boardLimit + 1
        return ScrollViewReader { scroll in
            ScrollView {
                VStack(spacing: 14) {
                    if let saveFailure {
                        saveErrorCard(saveFailure)
                    }
                    GameStatusRow(session: session, showTimer: showTimer)
                    board(session, side: boardSide, viewport: boardLimit, needsPanning: needsPanning)
                        .id(ScrollTarget.board)
                    if needsPanning {
                        panningControl
                    }
                    if session.isComplete {
                        solvedCard(session)
                            .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                    } else {
                        if let hint = session.hint {
                            hintCard(hint, session: session)
                        }
                        controls(session)
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity)
                .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.5).delay(0.9), value: session.isComplete)
            }
            .onChange(of: hintRevealRequest) {
                guard let hint = session.hint else { return }
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                    scroll.scrollTo(ScrollTarget.board, anchor: .top)
                }
                AccessibilityNotification.Announcement(hint.message).post()
            }
        }
        .onChange(of: session.isComplete) { _, done in
            guard done else { return }
            solvedAt = .now
            if saveProgress() {
                afterSolve(session)
            }
        }
        .confirmationDialog("Clear every mark and lantern?", isPresented: $confirmingClear, titleVisibility: .visible) {
            Button("Clear the garden", role: .destructive) { session.clearBoard() }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func board(_ session: GameSession, side: CGFloat, viewport: CGFloat, needsPanning: Bool) -> some View {
        Group {
            if needsPanning {
                ScrollViewReader { scroll in
                    ScrollView([.horizontal, .vertical]) {
                        BoardView(session: session, interactive: !isPanningBoard)
                            .frame(width: side, height: side)
                            .background {
                                GeometryReader { geometry in
                                    Color.clear
                                        .onChange(of: hintRevealRequest, initial: true) {
                                            let frame = geometry.frame(in: .named(BoardViewport.coordinateSpace))
                                            revealHint(session, scroll: scroll, boardFrame: frame, viewport: viewport)
                                        }
                                }
                                .accessibilityHidden(true)
                                .allowsHitTesting(false)
                            }
                    }
                    .frame(width: viewport, height: viewport)
                    .coordinateSpace(name: BoardViewport.coordinateSpace)
                    .scrollDisabled(!isPanningBoard)
                    .scrollIndicators(.visible)
                }
            } else {
                BoardView(session: session)
                    .frame(maxWidth: viewport)
            }
        }
        .overlay {
            if let solvedAt, !reduceMotion {
                Fireflies(start: solvedAt)
            }
        }
    }

    private func revealHint(_ session: GameSession, scroll: ScrollViewProxy, boardFrame: CGRect, viewport: CGFloat) {
        guard let hint = session.hint, let first = hint.targets.min(), boardFrame.width > 0 else { return }
        let size = session.puzzle.size
        let step = boardFrame.width / CGFloat(size)
        var cells = hint.targets
        if let clueCell = hint.clueCell {
            cells.insert(clueCell)
        }
        let roundingTolerance = 0.5 / displayScale
        let visible = CGRect(x: 0, y: 0, width: viewport, height: viewport)
            .insetBy(dx: -roundingTolerance, dy: -roundingTolerance)
        let alreadyVisible = cells.allSatisfy { cell in
            visible.contains(CGRect(
                x: boardFrame.minX + CGFloat(cell % size) * step,
                y: boardFrame.minY + CGFloat(cell / size) * step,
                width: step,
                height: step
            ))
        }
        guard !alreadyVisible else { return }
        let rows = cells.map { $0 / size }
        let columns = cells.map { $0 % size }
        let row = hintAlignment(for: rows, fallback: first / size, viewport: viewport, step: step)
        let column = hintAlignment(for: columns, fallback: first % size, viewport: viewport, step: step)
        let focus = CellScrollTarget(index: row.index * size + column.index)
        let anchor = UnitPoint(x: column.anchor, y: row.anchor)
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
            scroll.scrollTo(focus, anchor: anchor)
        }
    }

    private func hintAlignment(
        for indices: [Int], fallback: Int, viewport: CGFloat, step: CGFloat
    ) -> (index: Int, anchor: CGFloat) {
        guard let first = indices.min(), let last = indices.max(),
              CGFloat(last - first + 1) * step <= viewport else {
            return (fallback, 0.5)
        }
        let center = (first + last) / 2
        guard !(first + last).isMultiple(of: 2) else { return (center, 0.5) }
        // Align the same fractional point in the reference cell and viewport.
        // Place their alignment point left of center to reveal a half cell more on the right.
        let halfCellShift = (step / 2) / (viewport - step)
        return (center, 0.5 - halfCellShift)
    }

    private var panningControl: some View {
        VStack(spacing: 8) {
            Text("The garden is enlarged for easier tapping and larger clue numbers. Use pan mode to reach every cell without changing your marks.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                isPanningBoard.toggle()
            } label: {
                Label(isPanningBoard ? "Resume playing" : "Pan board", decorativeSymbol: isPanningBoard ? "hand.tap" : "hand.draw")
            }
            .buttonStyle(.bordered)
        }
        .frame(maxWidth: 720)
    }

    private func saveErrorCard(_ message: String) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Label("Progress not saved", decorativeSymbol: "exclamationmark.triangle.fill")
                    .font(.headline)
                    .foregroundStyle(Palette.conflict)
                Text("Your latest progress has not been saved. Keep this garden open and retry. \(message)")
                    .font(.subheadline)
                Button("Retry saving") {
                    if saveProgress() {
                        AccessibilityNotification.Announcement("Progress saved.").post()
                    }
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .frame(maxWidth: 720)
        .onAppear {
            AccessibilityNotification.Announcement("Progress not saved. Retry saving.").post()
        }
    }

    private func controls(_ session: GameSession) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 10))
            : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            Button {
                session.undo()
            } label: {
                Label("Undo", decorativeSymbol: "arrow.uturn.backward").frame(maxWidth: .infinity)
            }
            .disabled(!session.canUndo)
            Button {
                confirmingClear = true
            } label: {
                Label("Clear", decorativeSymbol: "trash").frame(maxWidth: .infinity)
            }
            .disabled(!session.hasMarks)
            Button {
                session.requestHint()
                hintRevealRequest += 1
            } label: {
                Label("Hint", decorativeSymbol: "sparkles").frame(maxWidth: .infinity)
            }
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .frame(maxWidth: 720)
    }

    private func hintCard(_ hint: ActiveHint, session: GameSession) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Label(hint.message, decorativeSymbol: "sparkles")
                    .font(.body)
                    .foregroundStyle(Palette.ink)
                let layout = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                    : AnyLayout(HStackLayout())
                layout {
                    Button("Do it for me") {
                        session.applyHint()
                        if session.isComplete {
                            Haptics.solved(lanterns: session.puzzle.size)
                            AccessibilityNotification.Announcement("Garden lit. Puzzle solved.").post()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    Button("Dismiss") { session.hint = nil }
                        .buttonStyle(.bordered)
                }
            }
        }
        .frame(maxWidth: 720)
    }

    private var isOnDayDaily: Bool {
        if case .daily(let day) = source { return day == DayStamp.today }
        return false
    }

    /// Refreshes reminders and, at a rare and happy moment, asks for an App Store rating.
    private func afterSolve(_ session: GameSession) {
        if isOnDayDaily {
            Task { await ReminderScheduler.refresh(todaySolved: true) }
        }
        let summary = ProgressSummary(records: records)
        var finishedPack = false
        if case .journey(let pack, let level) = source, let item = JourneyPack.all.first(where: { $0.index == pack }) {
            finishedPack = level + 1 == item.levelCount
        }
        let goodMoment = (isOnDayDaily && summary.currentStreak >= 3) || finishedPack
        let sinceLast = Date.now.timeIntervalSince1970 - lastReviewRequest
        guard session.hintsUsed == 0, summary.solvedTotal >= 5, goodMoment, sinceLast > 60 * 86_400 else { return }
        lastReviewRequest = Date.now.timeIntervalSince1970
        Task {
            try? await Task.sleep(for: .seconds(2.5))
            requestReview()
        }
    }

    private func solvedCard(_ session: GameSession) -> some View {
        let summary = ProgressSummary(records: records)
        let hints = session.hintsUsed
        let hintText = hints == 0 ? "no hints" : (hints == 1 ? "1 hint" : "\(hints) hints")
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    LanternGlyph(glowing: true).frame(width: 40, height: 40)
                    Text("Garden lit")
                        .font(.title2.bold())
                        .accessibilityAddTraits(.isHeader)
                }
                Text("Solved in \(Clock.text(session.elapsed())) with \(hintText).")
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Solved in \(Clock.spoken(session.elapsed())) with \(hintText)")
                if case .daily = source, session.record.completedOnDay {
                    Label(
                        summary.currentStreak <= 1 ? "Your streak has begun" : "\(summary.currentStreak)-day streak · longest \(summary.longestStreak)",
                        decorativeSymbol: "flame.fill"
                    )
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                }
                // At accessibility sizes the two buttons share no row: each takes the full
                // card width so its label wraps only between words.
                let stacked = dynamicTypeSize.isAccessibilitySize
                let layout = stacked
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                    : AnyLayout(HStackLayout())
                layout {
                    if let next = source.next {
                        let open = next.isUnlocked(isPro: store.isPro)
                        Button {
                            navigator.play(next, isPro: store.isPro, replacingCurrent: true)
                        } label: {
                            Label(open ? "Next garden" : "More gardens · Full Garden", decorativeSymbol: open ? "arrow.right" : "lock.open.fill")
                                .fillsWidth(stacked)
                        }
                        .buttonStyle(.borderedProminent)
                    } else {
                        Button {
                            if !navigator.path.isEmpty { navigator.path.removeLast() }
                        } label: {
                            Label("Done", decorativeSymbol: "checkmark")
                                .fillsWidth(stacked)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    ShareLink(item: session.shareText(streak: isOnDayDaily ? summary.currentStreak : 0)) {
                        Label("Share", decorativeSymbol: "square.and.arrow.up")
                            .fillsWidth(stacked)
                    }
                    .buttonStyle(.bordered)
                }
                .buttonBorderShape(stacked ? .roundedRectangle : .automatic)
                if isOnDayDaily {
                    if let reminderNote {
                        Text(reminderNote).font(.footnote).foregroundStyle(.secondary)
                    } else if !ReminderScheduler.isEnabled {
                        Button {
                            Task {
                                let granted = await ReminderScheduler.enable()
                                await ReminderScheduler.refresh(todaySolved: true)
                                reminderNote = granted
                                    ? "You'll get a reminder when tomorrow's garden is ready."
                                    : "Notifications are off for Lanternfold. You can allow them in iOS Settings."
                            }
                        } label: {
                            Label("Remind me about tomorrow's garden", decorativeSymbol: "bell")
                        }
                        .font(.subheadline)
                    }
                    if !store.isPro {
                        Button {
                            navigator.showingPaywall = true
                        } label: {
                            Label("Want another? Endless is part of the Full Garden", decorativeSymbol: "infinity")
                        }
                        .font(.subheadline)
                    }
                }
            }
        }
        .frame(maxWidth: 720)
    }
}

private struct GameStatusRow: View {
    let session: GameSession
    let showTimer: Bool

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                indicators
                Spacer()
                timer
            }
            VStack(alignment: .leading, spacing: 8) {
                indicators
                timer
            }
        }
        .frame(maxWidth: 720, alignment: .leading)
    }

    private var indicators: some View {
        Group {
            Pill(text: "\(session.puzzle.size)×\(session.puzzle.size)")
            Pill(text: session.puzzle.difficulty.title)
            Pill(text: "\(session.lanternsPlaced)/\(session.puzzle.size)", systemImage: "lightbulb.fill")
                .accessibilityLabel("\(session.lanternsPlaced) of \(session.puzzle.size) lanterns placed")
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    @ViewBuilder
    private var timer: some View {
        if showTimer {
            TimelineView(.periodic(from: .now, by: 1)) { timeline in
                let seconds = session.elapsed(at: timeline.date)
                Text(Clock.text(seconds))
                    .font(.headline.monospacedDigit())
                    .accessibilityLabel("Time \(Clock.spoken(seconds))")
            }
            .fixedSize(horizontal: true, vertical: false)
        }
    }
}

private extension View {
    /// Stretches a stacked button's label across the row; leaves the view untouched otherwise.
    @ViewBuilder
    func fillsWidth(_ enabled: Bool) -> some View {
        if enabled {
            frame(maxWidth: .infinity, alignment: .leading)
        } else {
            self
        }
    }
}
