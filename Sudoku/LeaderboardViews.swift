import SwiftUI

struct VictorySheet: View {
    let game: SudokuGame
    @State private var playerName: String
    @FocusState private var nameFocused: Bool

    init(game: SudokuGame) {
        self.game = game
        _playerName = State(initialValue: game.lastPlayerName)
    }

    private var validName: Bool {
        !playerName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "trophy.fill")
                .font(.largeTitle)
                .foregroundStyle(.tint)
            Text("Победа!").font(.largeTitle.bold())
            Text("\(game.scoreBreakdown.total) очков")
                .font(.title.bold()).monospacedDigit()
            Text("\(game.snapshot?.difficulty.title ?? "") · \(game.time)")
                .foregroundStyle(.secondary)
            VStack(spacing: 8) {
                LabeledContent("Верные ходы", value: "+\(game.scoreBreakdown.base)")
                LabeledContent("Бонус за время", value: "+\(game.scoreBreakdown.timeBonus)")
                LabeledContent("Бонус за серии", value: "+\(game.scoreBreakdown.streakBonus)")
            }
            .font(.callout)
            Divider()
            VStack(alignment: .leading, spacing: 8) {
                Text("Ваше имя в рейтинге").font(.headline)
                TextField("Имя", text: $playerName)
                    .textFieldStyle(.roundedBorder)
                    .focused($nameFocused)
                    .onSubmit(save)
                    .onChange(of: playerName) { _, value in
                        if value.count > 30 { playerName = String(value.prefix(30)) }
                    }
                Text("До 30 символов. Запомним имя для следующей победы.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Button("Сохранить результат", action: save)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
                .disabled(!validName)
        }
        .padding(32)
        .frame(width: 420)
        .interactiveDismissDisabled()
        .onAppear { nameFocused = true }
    }

    private func save() {
        guard validName else { return }
        game.recordVictory(name: playerName)
    }
}

struct LeaderboardSheet: View {
    let entries: [LeaderboardEntry]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label("Локальный топ", systemImage: "trophy.fill").font(.title2.bold())
                Spacer()
                Button("Готово") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
            Text("100 лучших партий на этом Mac. При равных очках выше более быстрое решение.")
                .font(.callout).foregroundStyle(.secondary)
            if entries.isEmpty {
                ContentUnavailableView("Пока нет результатов", systemImage: "trophy",
                                       description: Text("Решите судоку и сохраните своё имя после победы."))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(Array(entries.enumerated()), id: \.element.id) { index, entry in
                    LeaderboardRow(rank: index + 1, entry: entry)
                }
                .listStyle(.inset)
            }
            Divider()
            Text("Как считаются очки").font(.headline)
            Text("Верное число: +100. Ход за 15 секунд: ещё +50, за 30 секунд: +25. Каждый пятый верный ход в серии: +100. Всё умножается на сложность: ×1, ×2 или ×3. Ошибки и подсказки прерывают серию и убирают бонус скорости следующего хода, но не отнимают очки. За клетку награда даётся один раз; за подсказки и заметки — 0. Пауза не учитывается.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(24)
        .frame(width: 620, height: 580)
    }
}

private struct LeaderboardRow: View {
    let rank: Int
    let entry: LeaderboardEntry

    var body: some View {
        HStack(spacing: 14) {
            Text("\(rank)")
                .font(.title3.bold()).monospacedDigit()
                .foregroundStyle(rank <= 3 ? Color.accentColor : Color.secondary)
                .frame(width: 34)
            VStack(alignment: .leading, spacing: 5) {
                Text(entry.name).font(.headline).lineLimit(1)
                Text("\(entry.difficulty.title) · \(entry.seconds / 60) мин \(entry.seconds % 60) с · Ошибок: \(entry.mistakes) · Подсказок: \(entry.hints)")
                    .font(.caption).foregroundStyle(.secondary)
                Text(entry.date, format: .dateTime.day().month().year())
                    .font(.caption2).foregroundStyle(.secondary)
            }
            Spacer()
            Text("\(entry.score) очков").font(.headline).monospacedDigit()
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}
