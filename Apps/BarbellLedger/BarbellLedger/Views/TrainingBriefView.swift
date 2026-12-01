import SwiftData
import SwiftUI

private struct CachedTrainingBrief: Codable {
    let version: Int
    let fingerprint: String
    let brief: TrainingBrief
}

struct TrainingBriefView: View {
    let autoGenerate: Bool
    let requestID: UUID

    @Environment(StoreManager.self) private var store
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @AppStorage("defaultWeightUnit") private var unit: WeightUnit = .kilograms
    @AppStorage("trainingBriefCache") private var cachedBriefData: Data?
    @Query(sort: \Workout.startedAt, order: .reverse) private var workouts: [Workout]
    @Query(sort: \Exercise.name) private var exercises: [Exercise]
    @State private var brief: TrainingBrief?
    @State private var briefFingerprint: String?
    @State private var isGenerating = false
    @State private var showingPaywall = false
    @State private var generationTask: Task<Void, Never>?
    @State private var activeGenerationID: UUID?
    @State private var handledAutoGenerateRequestID: UUID?

    init(autoGenerate: Bool, requestID: UUID = UUID()) {
        self.autoGenerate = autoGenerate
        self.requestID = requestID
    }

    private var completedWorkouts: [Workout] { workouts.filter { $0.completedAt != nil } }

    var body: some View {
        let fingerprint = TrainingBriefService.inputFingerprint(workouts: completedWorkouts, exercises: exercises, includeTargets: store.isPro)
        List {
            Section {
                if isGenerating {
                    if dynamicTypeSize.isAccessibilitySize {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(alignment: .top) {
                                ProgressView()
                                Text("Analyzing your log…")
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Button("Cancel", role: .cancel) { cancelGeneration() }
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                    } else {
                        HStack {
                            ProgressView()
                            Text("Analyzing your log…")
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer()
                            Button("Cancel", role: .cancel) { cancelGeneration() }
                        }
                    }
                } else {
                    Button {
                        generateBrief()
                    } label: {
                        if dynamicTypeSize.isAccessibilitySize {
                            Image(systemName: "sparkles")
                                .frame(maxWidth: .infinity, minHeight: 44)
                        } else {
                            Label(brief == nil ? "Generate" : "Refresh", systemImage: "sparkles")
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(completedWorkouts.isEmpty)
                    .accessibilityLabel(brief == nil ? "Generate Training Brief" : "Refresh Training Brief")
                }
            } footer: {
                if completedWorkouts.isEmpty {
                    Text("Finish a workout or import your FitNotes history before generating a brief.")
                } else {
                    Text("Analysis covers the last six weeks and compares them with the previous six weeks.")
                }
            }

            Section {
                Text("Turn your actual workout history into a concise review of consistency, volume, records, and exercise trends.")
                    .foregroundStyle(.secondary)
                Text("Nothing is uploaded to a developer or third-party AI server.")
                    .foregroundStyle(.secondary)
                Label(TrainingBriefService.availabilityMessage, systemImage: "sparkles")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let brief, briefFingerprint == fingerprint {
                Section {
                    Text(brief.summary)
                    ForEach(brief.highlights, id: \.self) { highlight in
                        Label(highlight, systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.primary)
                    }
                    Text("\(brief.source == .appleIntelligence ? "Apple Intelligence narration" : "Computed on-device analysis") · \(brief.generatedAt.dayAndTime)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    if let notice = brief.notice {
                        Text(notice)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text(brief.title)
                }

                Section("Next-session targets") {
                    if store.isPro {
                        if brief.targets.isEmpty {
                            Text("Enable periodized progression on an exercise with completed history to receive deterministic targets here.")
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(brief.targets, id: \.exerciseName) { target in
                                Label(target.isDeload ? "Deload target" : "Progression target", systemImage: target.isDeload ? "arrow.down.right.circle" : "arrow.up.right.circle")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(target.isDeload ? .blue : .orange)
                                    .padding(.top, 3)
                                Text(target.exerciseName)
                                    .font(.headline)
                                Text("\(unit.fromKilograms(target.weightKilograms).cleanString) \(unit.label) × \(target.reps)")
                                    .font(.title3.weight(.semibold))
                                Text(target.reason)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .padding(.bottom, 3)
                            }
                        }
                    } else {
                        Button { showingPaywall = true } label: {
                            Label("Unlock deterministic next-session targets", systemImage: "lock.open.fill")
                        }
                        Text("Pro adds configurable progression, deloads, and deeper analytics. The training brief above stays free.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("How to read this") {
                Text("Volume excludes warm-ups.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("Estimated one-rep max uses the Epley equation and is a logging metric, not a direct measurement.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("AI narration and computed analysis can miss context; verify anything that matters before changing your training.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("No medical advice, diagnosis, recovery assessment, or guaranteed coaching outcome is provided.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Training Brief")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingPaywall) { PaywallView() }
        .task {
            restoreCachedBrief(for: fingerprint)
            handleAutoGenerateRequest()
        }
        .onChange(of: requestID) { _, _ in
            handleAutoGenerateRequest()
        }
        .onChange(of: fingerprint) { _, newFingerprint in
            let shouldRestart = isGenerating
            cancelGeneration()
            brief = nil
            briefFingerprint = nil
            restoreCachedBrief(for: newFingerprint)
            if shouldRestart, !completedWorkouts.isEmpty {
                generateBrief()
            }
        }
        .onDisappear { cancelGeneration() }
    }

    private func handleAutoGenerateRequest() {
        guard autoGenerate, handledAutoGenerateRequestID != requestID, !completedWorkouts.isEmpty else { return }
        handledAutoGenerateRequestID = requestID
        generateBrief()
    }

    private func restoreCachedBrief(for fingerprint: String) {
        guard brief == nil, let cachedBriefData,
              let cache = try? JSONDecoder().decode(CachedTrainingBrief.self, from: cachedBriefData) else { return }
        guard cache.version == 1, cache.fingerprint == fingerprint else {
            self.cachedBriefData = nil
            return
        }
        brief = cache.brief
        briefFingerprint = cache.fingerprint
    }

    private func generateBrief() {
        generationTask?.cancel()
        let generationID = UUID()
        let generationDate = Date.now
        let generationWorkouts = completedWorkouts
        let generationExercises = exercises
        let includeTargets = store.isPro
        let fingerprint = TrainingBriefService.inputFingerprint(
            workouts: generationWorkouts,
            exercises: generationExercises,
            includeTargets: includeTargets,
            now: generationDate
        )
        activeGenerationID = generationID
        isGenerating = true
        generationTask = Task { @MainActor in
            defer {
                if activeGenerationID == generationID {
                    generationTask = nil
                    isGenerating = false
                }
            }
            do {
                let result = try await TrainingBriefService.makeBrief(
                    workouts: generationWorkouts,
                    exercises: generationExercises,
                    includeTargets: includeTargets,
                    now: generationDate
                )
                let currentFingerprint = TrainingBriefService.inputFingerprint(workouts: completedWorkouts, exercises: exercises, includeTargets: store.isPro)
                guard !Task.isCancelled, activeGenerationID == generationID, currentFingerprint == fingerprint else { return }
                let cache = CachedTrainingBrief(version: 1, fingerprint: fingerprint, brief: result)
                brief = result
                briefFingerprint = fingerprint
                cachedBriefData = try? JSONEncoder().encode(cache)
            } catch is CancellationError {
                return
            } catch {
                guard activeGenerationID == generationID else { return }
                brief = nil
                briefFingerprint = nil
                cachedBriefData = nil
            }
        }
    }

    private func cancelGeneration() {
        activeGenerationID = UUID()
        generationTask?.cancel()
        generationTask = nil
        isGenerating = false
    }
}
