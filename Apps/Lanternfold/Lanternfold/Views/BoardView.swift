import SwiftUI

/// Thin lines between cells and heavy lines between plots.
private struct BoardLines: Shape {
    let size: Int
    let regions: [Int]
    let heavy: Bool

    func path(in rect: CGRect) -> Path {
        let step = rect.width / CGFloat(size)
        var path = Path()
        for row in 0..<size {
            for column in 0..<size {
                let cell = row * size + column
                if column + 1 < size, (regions[cell] != regions[cell + 1]) == heavy {
                    let x = rect.minX + CGFloat(column + 1) * step
                    path.move(to: CGPoint(x: x, y: rect.minY + CGFloat(row) * step))
                    path.addLine(to: CGPoint(x: x, y: rect.minY + CGFloat(row + 1) * step))
                }
                if row + 1 < size, (regions[cell] != regions[cell + size]) == heavy {
                    let y = rect.minY + CGFloat(row + 1) * step
                    path.move(to: CGPoint(x: rect.minX + CGFloat(column) * step, y: y))
                    path.addLine(to: CGPoint(x: rect.minX + CGFloat(column + 1) * step, y: y))
                }
            }
        }
        return path
    }
}

struct BoardView: View {
    let session: GameSession
    var interactive = true

    @AppStorage(SettingKey.showConflicts) private var showConflicts = true
    @AppStorage(SettingKey.dimBlocked) private var dimBlocked = true
    @AppStorage(SettingKey.lanternFirst) private var lanternFirst = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled

    private enum StrokeMode {
        case undecided, paint, erase, ignore
    }

    @State private var strokeStart: Int?
    @State private var strokeLast: Int?
    @State private var strokeMode = StrokeMode.undecided
    @GestureState private var touching = false
    /// Set when the garden is solved while on screen; drives the lighting-up sequence.
    @State private var celebrating = false
    @State private var hintPulse = false

    private var size: Int { session.puzzle.size }

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            let step = side / CGFloat(size)
            let corner = max(8, step * 0.18)
            ZStack(alignment: .topLeading) {
                VStack(spacing: 0) {
                    ForEach(0..<size, id: \.self) { row in
                        HStack(spacing: 0) {
                            ForEach(0..<size, id: \.self) { column in
                                let cell = row * size + column
                                cellView(cell, step: step)
                                    .frame(width: step, height: step)
                                    .id(CellScrollTarget(index: cell))
                            }
                        }
                    }
                }
                BoardLines(size: size, regions: session.puzzle.regions, heavy: false)
                    .stroke(Palette.boardLine.opacity(0.18), lineWidth: 1)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                BoardLines(size: size, regions: session.puzzle.regions, heavy: true)
                    .stroke(Palette.boardLine, style: StrokeStyle(lineWidth: max(2.5, step * 0.07), lineCap: .round))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .frame(width: side, height: side)
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .stroke(Palette.boardLine, lineWidth: max(3, step * 0.08))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
            .overlay {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(Palette.glow.opacity(celebrating ? 0.16 : 0))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            // VoiceOver explores and activates individual cells through their accessibility actions.
            .gesture(interactive && !voiceOverEnabled ? stroke(step: step) : nil)
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Garden, \(size) by \(size)")
        .onChange(of: session.isComplete) { _, done in
            guard done else { return }
            if reduceMotion {
                celebrating = true
            } else {
                withAnimation(.easeInOut(duration: 0.7).delay(0.3)) { celebrating = true }
            }
        }
        .onChange(of: touching) { _, active in
            // The system cancelled the touch (no end event): close the stroke so undo keeps working.
            if !active, strokeStart != nil {
                session.endGroup()
                strokeStart = nil
                strokeLast = nil
                strokeMode = .undecided
            }
        }
        .onChange(of: session.hint) { _, hint in
            hintPulse = false
            guard hint != nil, !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { hintPulse = true }
        }
    }

    // MARK: Cells

    @ViewBuilder
    private func cellView(_ cell: Int, step: CGFloat) -> some View {
        let mark = session.marks[cell]
        let isStone = session.isStone(cell)
        let inConflict = showConflicts && session.conflicts.contains(cell)
        let isTarget = session.hint?.targets.contains(cell) ?? false
        let inContext = session.hint?.context.contains(cell) ?? false
        let hintActive = session.hint != nil
        let still = reduceMotion

        ZStack {
            Palette.plot(session.puzzle.regions[cell])
            LinearGradient(colors: [.white.opacity(0.14), .clear], startPoint: .top, endPoint: .bottom)
            if hintActive && !inContext && !isTarget {
                Color.black.opacity(0.34)
            }
            if isStone {
                stoneView(cell, step: step, inConflict: inConflict)
            } else {
                switch mark {
                case .lantern:
                    LanternGlyph(glowing: session.isComplete)
                        .padding(step * 0.02)
                        .keyframeAnimator(initialValue: 1.0, trigger: celebrating) { content, scale in
                            content.scaleEffect(still ? 1 : scale)
                        } keyframes: { _ in
                            LinearKeyframe(1.0, duration: 0.02 + Double(cell / size) * 0.08)
                            SpringKeyframe(1.3, duration: 0.18)
                            SpringKeyframe(1.0, duration: 0.3)
                        }
                        .transition(reduceMotion ? .opacity : .scale(scale: 0.4).combined(with: .opacity))
                    if interactive && !reduceMotion && !session.isComplete {
                        LightRing()
                    }
                    if inConflict {
                        Circle()
                            .stroke(Palette.conflict, lineWidth: max(2, step * 0.06))
                            .padding(step * 0.1)
                    }
                case .cross:
                    CrossGlyph()
                        .stroke(Palette.ink.opacity(0.6), style: StrokeStyle(lineWidth: max(1.5, step * 0.045), lineCap: .round))
                        .opacity(session.isComplete ? 0.18 : 1)
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.5), value: session.isComplete)
                case .blank:
                    if dimBlocked && !session.isComplete && session.blocked.contains(cell) {
                        Circle()
                            .fill(Palette.ink.opacity(0.3))
                            .frame(width: step * 0.12, height: step * 0.12)
                    }
                }
            }
            if isTarget {
                RoundedRectangle(cornerRadius: step * 0.14, style: .continuous)
                    .stroke(Palette.glow, lineWidth: max(2.5, step * 0.06))
                    .padding(step * 0.07)
                    .shadow(color: Palette.glow.opacity(0.8), radius: 4)
                    .opacity(hintPulse ? 0.55 : 1)
            }
        }
        .animation(reduceMotion ? nil : .spring(duration: 0.22), value: mark)
        .contentShape(.interaction, Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(cellLabel(cell))
        .accessibilityValue(cellValue(cell, mark: mark, isStone: isStone, inConflict: inConflict, isTarget: isTarget))
        .accessibilityAddTraits(isStone || !interactive ? [] : .isButton)
        .modifier(CellActions(enabled: interactive && !isStone && !session.isComplete, session: session, cell: cell, lanternFirst: lanternFirst))
    }

    private func stoneView(_ cell: Int, step: CGFloat, inConflict: Bool) -> some View {
        let clue = session.puzzle.stones[cell] ?? 0
        return ZStack {
            Circle()
                .fill(inConflict ? Palette.conflict : Palette.stone)
                .padding(step * 0.14)
            Text("\(clue)")
                .font(.system(size: step * 0.4, weight: .heavy, design: .rounded))
                .foregroundStyle(Palette.stoneText)
        }
    }

    private func cellLabel(_ cell: Int) -> String {
        "Row \(cell / size + 1), column \(cell % size + 1), \(Palette.plotName(session.puzzle.regions[cell])) plot"
    }

    private func cellValue(_ cell: Int, mark: Mark, isStone: Bool, inConflict: Bool, isTarget: Bool) -> String {
        var parts = [String]()
        if isStone {
            let clue = session.puzzle.stones[cell] ?? 0
            parts.append("stone, \(clue) \(clue == 1 ? "lantern" : "lanterns") around it, \(session.lanternsAround(stoneAt: cell)) placed")
        } else {
            switch mark {
            case .lantern: parts.append("lantern")
            case .cross: parts.append("marked empty")
            case .blank: parts.append(session.blocked.contains(cell) ? "open, seen by a lantern" : "open")
            }
        }
        if inConflict { parts.append("conflict") }
        if isTarget { parts.append("hint") }
        return parts.joined(separator: ", ")
    }

    // MARK: Touch

    private func cell(at point: CGPoint, step: CGFloat) -> Int? {
        let column = Int(floor(point.x / step))
        let row = Int(floor(point.y / step))
        guard row >= 0, row < size, column >= 0, column < size else { return nil }
        return row * size + column
    }

    private func stroke(step: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .updating($touching) { _, state, _ in state = true }
            .onChanged { value in
                guard !session.isComplete, let cell = cell(at: value.location, step: step) else { return }
                guard let start = strokeStart else {
                    strokeStart = cell
                    strokeLast = cell
                    strokeMode = .undecided
                    return
                }
                guard cell != strokeLast else { return }
                if strokeMode == .undecided {
                    switch session.marks[start] {
                    case .blank: strokeMode = session.isStone(start) ? .ignore : .paint
                    case .cross: strokeMode = .erase
                    case .lantern: strokeMode = .ignore
                    }
                    if strokeMode != .ignore {
                        session.beginGroup()
                        paint(start)
                    }
                }
                paint(cell)
                strokeLast = cell
            }
            .onEnded { _ in
                if let start = strokeStart {
                    if strokeMode == .undecided {
                        session.tap(start, lanternFirst: lanternFirst)
                        feedback(for: start)
                    } else {
                        session.endGroup()
                    }
                }
                strokeStart = nil
                strokeLast = nil
                strokeMode = .undecided
            }
    }

    private func paint(_ cell: Int) {
        switch strokeMode {
        case .paint where session.marks[cell] == .blank:
            session.set(cell, to: .cross)
            Haptics.mark()
        case .erase where session.marks[cell] == .cross:
            session.set(cell, to: .blank)
            Haptics.mark()
        default:
            break
        }
    }

    private func feedback(for cell: Int) {
        if session.isComplete {
            Haptics.solved(lanterns: size)
        } else if session.marks[cell] == .lantern {
            Haptics.lantern(column: cell % size)
        } else {
            Haptics.mark()
        }
    }
}

struct CellScrollTarget: Hashable {
    let index: Int
}

/// VoiceOver actions for one cell; touch input is handled by the board's own gesture.
private struct CellActions: ViewModifier {
    let enabled: Bool
    let session: GameSession
    let cell: Int
    let lanternFirst: Bool

    func body(content: Content) -> some View {
        if enabled {
            content
                .accessibilityAction {
                    session.tap(cell, lanternFirst: lanternFirst)
                    announce()
                }
                .accessibilityAction(named: "Place lantern") {
                    session.set(cell, to: .lantern)
                    announce()
                }
                .accessibilityAction(named: "Mark empty") {
                    session.set(cell, to: .cross)
                }
                .accessibilityAction(named: "Clear") {
                    session.set(cell, to: .blank)
                }
        } else {
            content
        }
    }

    private func announce() {
        if session.isComplete {
            Haptics.solved(lanterns: session.puzzle.size)
            AccessibilityNotification.Announcement("Garden lit. Puzzle solved.").post()
        }
    }
}
