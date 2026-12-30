import SwiftUI

struct ContentView: View {
    @Bindable var game: SudokuGame
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("defaultDifficulty") private var defaultDifficulty = Difficulty.easy.rawValue
    @AppStorage("autoPause") private var autoPause = true
    @AppStorage("showTimer") private var showTimer = true

    var body: some View {
        NavigationSplitView {
            GameSidebar(game: game)
                .navigationSplitViewColumnWidth(min: 220, ideal: 235, max: 270)
        } detail: {
            GeometryReader { geometry in
                let boardSide = SudokuLayout.boardSide(in: geometry.size)
                ScrollView {
                    VStack(spacing: 22) {
                        GameHeader(game: game, showTimer: showTimer)
                        SudokuBoard(game: game)
                            .frame(width: boardSide, height: boardSide)
                        GameControls(game: game)
                            .frame(maxWidth: 540)
                        Label(game.message, systemImage: game.isComplete ? "checkmark.seal" : "sparkle")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .frame(minHeight: 34)
                            .contentTransition(.opacity)
                            .modifier(GameMotion(value: game.message))
                        Text("1–9  числа     ↑ ↓ ← →  навигация     Delete  стереть")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(32)
                    .frame(maxWidth: 720)
                    .frame(maxWidth: .infinity)
                }
            }
            .background(Color(nsColor: .windowBackgroundColor))
            .navigationTitle("Sudoku")
            .toolbar {
                ToolbarItemGroup {
                    Button {
                        game.isPaused.toggle()
                    } label: {
                        Label(game.isPaused ? "Продолжить" : "Пауза",
                              systemImage: game.isPaused ? "play" : "pause")
                    }
                    .help("Пауза / продолжить · ⌘P")
                    .disabled(game.snapshot == nil || game.isFinished || game.isLoading)
                    Button { game.showsNewGame = true } label: {
                        Label("Новая игра", systemImage: "plus")
                    }
                    .help("Новая игра · ⌘N")
                    .disabled(game.isLoading)
                }
            }
        }
        .frame(minWidth: 860, minHeight: 740)
        .sheet(isPresented: $game.showsNewGame) {
            NewGameSheet(game: game, initialDifficulty: Difficulty(rawValue: defaultDifficulty) ?? .easy)
        }
        .sheet(isPresented: $game.showsHelp) {
            HelpSheet()
        }
        .sheet(isPresented: $game.showsVictory) {
            VictorySheet(game: game)
        }
        .sheet(isPresented: $game.showsLeaderboard) {
            LeaderboardSheet(entries: game.leaderboard)
        }
        .task {
            if game.snapshot == nil {
                await game.newGame(Difficulty(rawValue: defaultDifficulty) ?? .easy)
            }
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            await runGameClock()
        }
        .onChange(of: scenePhase) { _, phase in
            if autoPause && phase != .active && game.canEdit {
                game.isPaused = true
            }
        }
    }
    // The scene-phase task restarts on activation and cancels on deactivation.
    // Reading scenePhase inside a long-lived task would retain its initial value.
    @MainActor
    private func runGameClock() async {
        while !Task.isCancelled {
            do { try await Task.sleep(for: .seconds(1)) } catch { return }
            guard !Task.isCancelled else { return }
            game.tick()
        }
    }
}

private struct SecondaryClickGesture: NSGestureRecognizerRepresentable {
    let action: () -> Void

    func makeNSGestureRecognizer(context: Context) -> NSClickGestureRecognizer {
        let recognizer = NSClickGestureRecognizer()
        recognizer.buttonMask = 0x2
        return recognizer
    }

    func updateNSGestureRecognizer(_ recognizer: NSClickGestureRecognizer, context: Context) {}

    func handleNSGestureRecognizerAction(_ recognizer: NSClickGestureRecognizer, context: Context) {
        if recognizer.state == .ended { action() }
    }
}

private struct CellNumberPicker: View {
    let notesMode: Bool
    let value: Int
    let notes: Set<Int>
    let onSelect: (Int) -> Void

    var body: some View {
        VStack(spacing: 12) {
            Label(notesMode ? "Заметки" : "Выберите число",
                  systemImage: notesMode ? "pencil" : "number")
                .font(.callout.weight(.semibold))
                .foregroundStyle(.secondary)

            Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                ForEach(0..<3) { row in
                    GridRow {
                        ForEach(0..<3) { column in
                            let digit = row * 3 + column + 1
                            let marked = notesMode ? notes.contains(digit) : value == digit
                            Button {
                                onSelect(digit)
                            } label: {
                                Text(digit, format: .number)
                                    .font(.system(.title2, design: .rounded, weight: .medium))
                                    .frame(width: 32, height: 38)
                                    .overlay(alignment: .bottom) {
                                        if marked {
                                            Circle()
                                                .fill(Color.accentColor)
                                                .frame(width: 4, height: 4)
                                        }
                                    }
                            }
                            .buttonStyle(.glass)
                            .buttonBorderShape(.roundedRectangle(radius: 10))
                            .tint(marked ? Color.accentColor : nil)
                            .accessibilityLabel(notesMode ? "Заметка \\(digit)" : "Число \\(digit)")
                            .accessibilityAddTraits(marked ? [.isSelected] : [])
                            .disabled(notesMode && value != 0)
                        }
                    }
                }
            }

            if notesMode {
                Text(value == 0 ? "Нажмите ещё раз, чтобы убрать" : "Сначала очистите клетку")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .fixedSize()
    }
}

private struct GameSidebar: View {
    let game: SudokuGame

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            HStack(spacing: 12) {
                Image(systemName: "square.grid.3x3")
                    .font(.system(size: 25, weight: .medium))
                    .foregroundStyle(.tint)
                    .frame(width: 48, height: 48)
                    .background(.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 13))
                VStack(alignment: .leading, spacing: 3) {
                    Text("Sudoku").font(.title2.bold())
                    Text("Время для ясности").font(.caption).foregroundStyle(.secondary)
                }
            }
            VStack(alignment: .leading, spacing: 12) {
                Text("ВАША ПАРТИЯ").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Label("Классическое судоку", systemImage: "square.grid.3x3.fill")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.tint)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.tint.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
                HStack {
                    Text("Сложность").foregroundStyle(.secondary)
                    Spacer()
                    Text(game.snapshot?.difficulty.title ?? "—")
                }
                .font(.callout)
                .padding(.horizontal, 4)
            }
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Прогресс").font(.callout.weight(.medium))
                    Spacer()
                    Text("\(game.filled) / 81").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
                ProgressView(value: Double(game.filled), total: 81)
                    .modifier(GameMotion(value: game.filled, animation: .smooth(duration: 0.35)))
                Label("Ошибки: \(game.mistakeSummary)", systemImage: "heart")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(game.mistakes > 0 ? Color.red : Color.secondary)
                    .modifier(GameMotion(value: game.mistakes))
                Label("Подсказок: \(game.snapshot?.hints ?? 0)", systemImage: "lightbulb")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: "leaf").font(.title2).foregroundStyle(.tint)
                Text("Немного тишины.\nНемного логики.")
                    .font(.title3.weight(.medium))
                Text("Заполните поле числами от 1 до 9 без повторений в строках, столбцах и блоках.")
                    .font(.callout).foregroundStyle(.secondary).lineSpacing(4)
            }
            Spacer()
            VStack(alignment: .leading, spacing: 14) {
                Button { game.showsLeaderboard = true } label: {
                    Label("Локальный топ", systemImage: "trophy")
                }
                Button { game.showsHelp = true } label: {
                    Label("Как играть", systemImage: "questionmark.circle")
                }
                SettingsLink {
                    Label("Настройки", systemImage: "gearshape")
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            Label("Партия сохраняется", systemImage: "checkmark.icloud")
                .font(.caption2).foregroundStyle(.secondary)
        }
        .padding(20)
    }
}

private struct GameScorePanel: View {
    let score: ScoreBreakdown
    let isComplete: Bool
    @State private var showsDetails = false

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "trophy")
                .foregroundStyle(.tint)
            Text(score.total, format: .number)
                .font(.system(.headline, design: .rounded))
                .monospacedDigit()
            Button {
                showsDetails.toggle()
            } label: {
                Image(systemName: "info.circle")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .accessibilityLabel("Как считаются очки")
            .help("Как считаются очки")
            .popover(isPresented: $showsDetails, arrowEdge: .bottom) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(isComplete ? "Итоговый счёт" : "Ваши очки")
                        .font(.headline)
                    LabeledContent("Верные ходы", value: score.base.formatted())
                    LabeledContent("Бонус за время", value: "+" + score.timeBonus.formatted())
                    LabeledContent("Бонус за серии", value: "+" + score.streakBonus.formatted())
                    LabeledContent("Текущая серия", value: score.streak.formatted())
                    Divider()
                    Text("Верное число: +100. Быстрый ход за 15 секунд: ещё +50, за 30 секунд: +25. Каждый пятый ход в серии: +100. Всё умножается на сложность: ×1, ×2 или ×3.")
                    Text("Ошибки и подсказки прерывают серию и убирают бонус скорости следующего хода. Накопленные очки сохраняются. За раскрытую подсказкой клетку очков нет.")
                    Text("Награда за клетку даётся один раз. Заметки не приносят очков. Отсчёт скорости начинается с первого ввода; паузы не учитываются.")
                    Text("Очки записываются в топ после победы.")
                        .foregroundStyle(.secondary)
                }
                .font(.callout)
                .padding(18)
                .frame(width: 290)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(isComplete ? "Итоговый счёт" : "Ваши очки")
    }
}

private struct ScoreFeedback: View {
    let award: ScoreAward?
    let fallback: String
    @State private var visible = false

    var body: some View {
        Group {
            if visible, let award {
                Text("+\(award.points) · \(award.streakBonus > 0 ? "серия!" : award.speedBonus > 0 ? "быстрый ход" : "верный ход")")
                    .foregroundStyle(.tint)
            } else {
                Text(fallback)
                    .foregroundStyle(.secondary)
            }
        }
        .font(.callout)
        .lineLimit(1)
        .task(id: award?.id) {
            visible = award != nil
            guard award != nil else { return }
            do { try await Task.sleep(for: .seconds(3)) } catch { return }
            visible = false
        }
    }
}

private struct GameHeader: View {
    let game: SudokuGame
    let showTimer: Bool

    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 7) {
                Text(game.isLost ? "Попробуем ещё?" : game.isComplete ? "Красиво решено." : "Только вы и числа.")
                    .font(.system(size: 29, weight: .semibold, design: .rounded))
                ScoreFeedback(award: game.lastScoreAward,
                              fallback: game.isComplete ? "Можно выдохнуть. Или начать ещё одну." :
                                game.snapshot?.difficulty.subtitle ?? "Готовим вашу головоломку")
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 8) {
                if game.snapshot != nil {
                    GameScorePanel(score: game.scoreBreakdown, isComplete: game.isComplete)
                }
                if showTimer {
                    Label(game.time, systemImage: "clock")
                        .font(.callout.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .fixedSize()
        }
        .frame(maxWidth: 540)
    }
}

private struct SudokuBoard: View {
    let game: SudokuGame
    @FocusState private var hasFocus: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @AppStorage("animationsEnabled") private var animationsEnabled = true
    @State private var numberPickerCell: Int?
    @State private var hoveredCell: Int?
    @State private var hintCell: Int?
    private var motion: Bool { animationsEnabled && !reduceMotion }
    @AppStorage("highlightPeers") private var highlightPeers = true
    @AppStorage("highlightMatches") private var highlightMatches = true
    @AppStorage("showConflicts") private var showConflicts = true

    var body: some View {
        GeometryReader { geometry in
            let side = geometry.size.width
            ZStack {
                VStack(spacing: 0) {
                    ForEach(0..<9) { row in
                        HStack(spacing: 0) {
                            ForEach(0..<9) { column in
                                cell(row * 9 + column, side: side / 9)
                            }
                        }
                    }
                }
                .background(Color(nsColor: .controlBackgroundColor))
                gridLines(side: side)
                    .allowsHitTesting(false)
                if let selected = game.selected {
                    // Outer cells follow the board contour instead of clipping a square stroke.
                    UnevenRoundedRectangle(
                        topLeadingRadius: selected == 0 ? 14 : 0,
                        bottomLeadingRadius: selected == 72 ? 14 : 0,
                        bottomTrailingRadius: selected == 80 ? 14 : 0,
                        topTrailingRadius: selected == 8 ? 14 : 0
                    )
                        .inset(by: 1)
                        .strokeBorder(Color.accentColor, lineWidth: 2.5)
                        .frame(width: side / 9, height: side / 9)
                        .position(x: (CGFloat(selected % 9) + 0.5) * side / 9,
                                  y: (CGFloat(selected / 9) + 0.5) * side / 9)
                        .modifier(GameMotion(value: selected, animation: .smooth(duration: 0.18)))
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                if game.isPaused || game.isLoading || game.isFinished {
                    boardOverlay
                        .transition(.opacity)
                        .zIndex(1)
                }
            }
            .modifier(GameMotion(value: game.isPaused))
            .modifier(GameMotion(value: game.isLoading))
            .modifier(GameMotion(value: game.isFinished, animation: .easeInOut(duration: 0.3)))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(.primary.opacity(0.16), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.06), radius: 20, y: 8)
        }
        .focusable()
        .focused($hasFocus)
        .focusEffectDisabled()
        .onKeyPress { key in
            guard game.canEdit, !key.modifiers.contains(.command) else { return .ignored }
            if let digit = Int(key.characters), (1...9).contains(digit) {
                game.enter(digit)
                return .handled
            }
            switch key.key {
            case .leftArrow: game.moveSelection(row: 0, column: -1)
            case .rightArrow: game.moveSelection(row: 0, column: 1)
            case .upArrow: game.moveSelection(row: -1, column: 0)
            case .downArrow: game.moveSelection(row: 1, column: 0)
            case .delete, .deleteForward: game.enter(0)
            default: return .ignored
            }
            return .handled
        }
        .onAppear { hasFocus = true }
        .onChange(of: game.canEdit) { _, canEdit in
            if !canEdit { numberPickerCell = nil }
        }
        .onChange(of: game.selected) { _, selected in
            if numberPickerCell != selected { numberPickerCell = nil }
        }
        .onChange(of: numberPickerCell) { _, cell in
            if cell == nil { hasFocus = true }
        }
        .task(id: game.snapshot?.hints ?? 0) {
            guard (game.snapshot?.hints ?? 0) > 0, motion, game.canEdit else { return }
            hintCell = game.selected
            do { try await Task.sleep(for: .milliseconds(750)) } catch { hintCell = nil; return }
            hintCell = nil
        }
    }

    private func cell(_ index: Int, side: CGFloat) -> some View {
        let value = game.snapshot?.values[index] ?? 0
        let given = (game.snapshot?.puzzle.givens[index] ?? 0) != 0
        let conflict = game.isIncorrect(index) || (showConflicts && game.conflicts(index))
        let selected = game.selected == index
        return Button {
            game.selected = index
            hasFocus = true
        } label: {
            ZStack {
                background(index)
                if hoveredCell == index && !selected {
                    Color.accentColor.opacity(0.06)
                }
                if hintCell == index {
                    Color.accentColor.opacity(0.22)
                        .transition(.opacity)
                }
                if value != 0 {
                    Text("\(value)")
                        .font(.system(size: side * 0.43, weight: given ? .medium : .regular, design: .rounded))
                        .foregroundStyle(conflict ? Color.red : Color.primary)
                        .fontWeight(given ? .semibold : .regular)
                        .id(value)
                        .transition(motion ? .scale(scale: 0.82).combined(with: .opacity) : .identity)
                    if !given {
                        Capsule().fill(Color.accentColor)
                            .frame(width: 12, height: 2)
                            .offset(y: side * 0.34)
                    }
                } else {
                    VStack(spacing: 0) {
                        ForEach(0..<3) { row in
                            HStack(spacing: 0) {
                                ForEach(0..<3) { column in
                                    let digit = row * 3 + column + 1
                                    Text(game.snapshot?.notes[index].contains(digit) == true ? "\(digit)" : " ")
                                        .font(.system(size: max(10, side * 0.2), weight: .medium))
                                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                                }
                            }
                        }
                    }
                    .foregroundStyle(.secondary)
                    .padding(5)
                }
                if conflict {
                    Circle().fill(.red).frame(width: 4, height: 4)
                        .offset(y: side * 0.36)
                }
            }
            .frame(width: side, height: side)
            .contentShape(Rectangle())
            .modifier(GameMotion(value: value, animation: .smooth(duration: 0.2)))
            .modifier(GameMotion(value: game.selected, animation: .easeOut(duration: 0.15)))
            .modifier(GameMotion(value: hoveredCell))
            .modifier(GameMotion(value: hintCell, animation: .easeInOut(duration: 0.3)))
            .modifier(GameMotion(value: game.snapshot?.notes[index]))
        }
        .buttonStyle(.plain)
        .gesture(SecondaryClickGesture {
            guard game.canEdit, !given else { return }
            game.selected = index
            numberPickerCell = index
        })
        .popover(isPresented: Binding(
            get: { numberPickerCell == index },
            set: { if !$0 && numberPickerCell == index { numberPickerCell = nil } }
        ), arrowEdge: .trailing) {
            CellNumberPicker(
                notesMode: game.notesMode,
                value: value,
                notes: game.snapshot?.notes[index] ?? []
            ) { digit in
                guard game.canEdit else { numberPickerCell = nil; return }
                game.selected = index
                game.enter(digit)
                if !game.notesMode { numberPickerCell = nil }
            }
        }
        .accessibilityAction(named: Text("Выбрать число")) {
            guard game.canEdit, !given else { return }
            game.selected = index
            numberPickerCell = index
        }
        .onHover { hoveredCell = $0 ? index : (hoveredCell == index ? nil : hoveredCell) }
        .disabled(!game.canEdit)
        .accessibilityLabel("Строка \(index / 9 + 1), столбец \(index % 9 + 1)")
        .accessibilityValue(value == 0 ? "Пусто" : "\(value)\(given ? ", задано" : "")\(conflict ? ", конфликт" : "")")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private func background(_ index: Int) -> Color {
        guard let selected = game.selected else { return .clear }
        if selected == index { return Color.accentColor.opacity(0.19) }
        if highlightMatches, let values = game.snapshot?.values,
           values[selected] != 0, values[index] == values[selected] {
            return Color.accentColor.opacity(0.15)
        }
        if highlightPeers && SudokuGenerator.peers(index, selected) {
            return Color.accentColor.opacity(0.055)
        }
        return .clear
    }

    private func gridLines(side: CGFloat) -> some View {
        Canvas { context, _ in
            for line in 1..<9 {
                let position = CGFloat(line) * side / 9
                var path = Path()
                path.move(to: CGPoint(x: position, y: 0))
                path.addLine(to: CGPoint(x: position, y: side))
                path.move(to: CGPoint(x: 0, y: position))
                path.addLine(to: CGPoint(x: side, y: position))
                context.stroke(path, with: .color(.primary.opacity(line % 3 == 0 ? 0.55 : (contrast == .increased ? 0.5 : 0.2))),
                               lineWidth: line % 3 == 0 ? 1.5 : 0.75)
            }
        }
    }

    private var boardOverlay: some View {
        VStack(spacing: 16) {
            if game.isLoading {
                ProgressView()
                Text("Собираем головоломку…").font(.headline)
            } else if game.isLost {
                Image(systemName: "heart.slash.fill")
                    .font(.system(size: 46))
                    .foregroundStyle(.red)
                Text("Партия окончена").font(.title.bold())
                Text("Ошибки: \(game.mistakeSummary)")
                    .foregroundStyle(.secondary)
                Text("Каждая попытка делает вас опытнее.")
                    .font(.callout).foregroundStyle(.secondary)
                Button("Новая игра") { game.showsNewGame = true }
                    .buttonStyle(.borderedProminent).controlSize(.large)
            } else if game.isComplete {
                VictoryEmblem()
                Text("Судоку решено!").font(.largeTitle.bold())
                Text("\(game.scoreBreakdown.total) очков").font(.title2.bold())
                Button("Локальный топ") { game.showsLeaderboard = true }
                Text("\(game.time) · Подсказок: \(game.snapshot?.hints ?? 0)")
                    .foregroundStyle(.secondary)
                Button("Ещё одна партия") { game.showsNewGame = true }
                    .buttonStyle(.borderedProminent).controlSize(.large)
            } else {
                Image(systemName: "pause.circle").font(.system(size: 46)).foregroundStyle(.secondary)
                Text("Небольшой перерыв").font(.title2.weight(.semibold))
                Button("Продолжить") { game.isPaused = false; hasFocus = true }
                    .buttonStyle(.borderedProminent).controlSize(.large)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.regularMaterial)
    }
}

private struct GameControls: View {
    @Bindable var game: SudokuGame
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("animationsEnabled") private var animationsEnabled = true

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 8) {
                ForEach(1..<10) { digit in
                    Button { game.enter(digit) } label: {
                        Text("\(digit)")
                            .font(.system(size: 23, weight: .medium, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .frame(height: 42)
                    }
                    .buttonStyle(NumberKeyStyle())
                    .disabled(!game.canEdit || game.selected == nil)
                }
            }
            HStack(spacing: 12) {
                Button { game.undo() } label: { Label("Отмена", systemImage: "arrow.uturn.backward") }
                    .disabled(!game.canUndo)
                    .help("Отменить ход · ⌘Z")
                Toggle(isOn: $game.notesMode) { Label("Заметки", systemImage: "pencil.tip") }
                    .toggleStyle(.button)
                    .disabled(!game.canEdit)
                    .help("Режим заметок · ⌘M")
                Button { game.enter(0) } label: { Image(systemName: "eraser") }
                    .help("Очистить клетку · Delete")
                    .accessibilityLabel("Очистить клетку")
                    .disabled(!game.canEdit || game.selected == nil)
                Spacer(minLength: 0)
                Button { game.hint() } label: {
                    Label("Подсказка", systemImage: "lightbulb")
                        .symbolEffect(.bounce, value: game.snapshot?.hints ?? 0)
                        .symbolEffectsRemoved(reduceMotion || !animationsEnabled)
                }
                    .buttonStyle(.borderedProminent)
                    .disabled(!game.canEdit)
                    .help("Открыть число · ⇧⌘H")
            }
            .controlSize(.large)
            .modifier(GameMotion(value: game.notesMode))
        }
    }
}

private struct NewGameSheet: View {
    let game: SudokuGame
    @Environment(\.dismiss) private var dismiss
    @State private var difficulty: Difficulty

    init(game: SudokuGame, initialDifficulty: Difficulty) {
        self.game = game
        _difficulty = State(initialValue: initialDifficulty)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Image(systemName: "square.grid.3x3").font(.largeTitle).foregroundStyle(.tint)
            Text("Новая игра").font(.largeTitle.bold())
            Text("Выберите свой ритм.").foregroundStyle(.secondary)
            Picker("Сложность", selection: $difficulty) {
                ForEach(Difficulty.allCases) { level in Text(level.title).tag(level) }
            }
            .pickerStyle(.segmented)
            Text(difficulty.subtitle).font(.callout).foregroundStyle(.secondary)
            Text("Уровни отличаются количеством открытых клеток. Каждая головоломка имеет единственное решение.")
                .font(.caption).foregroundStyle(.secondary)
            if game.snapshot != nil && !game.isFinished {
                Label("Текущая партия будет заменена.", systemImage: "info.circle")
                    .font(.callout).foregroundStyle(.secondary)
            }
            HStack {
                Button("Отмена") { dismiss() }.keyboardShortcut(.cancelAction)
                Spacer()
                Button("Начать игру") {
                    dismiss()
                    Task { await game.newGame(difficulty) }
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(30)
        .frame(width: 420)
    }
}

private struct HelpSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Label("Искусство судоку", systemImage: "square.grid.3x3")
                .font(.title.bold())
            Text("Заполните все 81 клетку числами от 1 до 9. В каждой строке, столбце и блоке 3 × 3 каждое число встречается ровно один раз.")
            Text("Заданные числа менять нельзя. Выберите пустую клетку мышью или стрелками и введите число с клавиатуры либо кнопками под полем.")
            Divider()
            Text("Неверное число считается ошибкой, даже если оно не создаёт повторов. Лимит по умолчанию — 3; изменить его можно в настройках для следующей партии. Заметки и подсказки не расходуют попытки, отмена хода не возвращает их.")
                .font(.callout).foregroundStyle(.secondary)
            Label("Заметки · ⌘M", systemImage: "pencil.tip").font(.headline)
            Text("Записывайте несколько возможных чисел в пустой клетке. Повторный ввод убирает заметку.")
            Label("Подсказка · ⇧⌘H", systemImage: "lightbulb").font(.headline)
            Text("Открывает верное число в выбранной клетке. Если она уже заполнена верно, подсказка выбирает следующую нерешённую клетку.")
            Divider()
            Text("⌘N — новая игра     ⌘Z — отмена хода\n⌘P — пауза     ⌘, — настройки     Delete — стереть")
                .font(.callout).foregroundStyle(.secondary).lineSpacing(8)
            HStack {
                Spacer()
                Button("Понятно") { dismiss() }
                    .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            }
        }
        .padding(30)
        .frame(width: 470)
    }
}

#Preview {
    ContentView(game: SudokuGame())
        .modifier(GameAppearance())
}

#Preview("Проигрыш") {
    let game: SudokuGame = {
        let suite = "sudoku.preview.loss"
        guard let defaults = UserDefaults(suiteName: suite) else { return SudokuGame() }
        defer { defaults.removePersistentDomain(forName: suite) }
        let puzzle = SudokuGenerator.make(clues: 44)
        let state = GameSnapshot(puzzle: puzzle, difficulty: .easy,
                                 values: puzzle.givens, notes: Array(repeating: [], count: 81),
                                 seconds: 125, hints: 1, mistakeCount: 3, mistakeLimit: 3)
        if let data = try? JSONEncoder().encode(state) {
            defaults.set(data, forKey: "sudoku.savedGame.v1")
        }
        return SudokuGame(defaults: defaults)
    }()
    ContentView(game: game)
        .modifier(GameAppearance())
}

#Preview("Рамка в углу") {
    let game: SudokuGame = {
        let game = SudokuGame()
        game.selected = 0
        return game
    }()
    SudokuBoard(game: game)
        .frame(width: 360, height: 360)
        .padding(24)
        .modifier(GameAppearance())
}
