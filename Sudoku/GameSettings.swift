import SwiftUI

enum GameAccent: String, CaseIterable, Identifiable {
    case indigo, ocean, forest, rose
    var id: String { rawValue }
    var title: String {
        switch self {
        case .indigo: "Индиго"
        case .ocean: "Океан"
        case .forest: "Лес"
        case .rose: "Роза"
        }
    }
    var color: Color {
        switch self {
        case .indigo: .indigo
        case .ocean: .blue
        case .forest: .teal
        case .rose: .pink
        }
    }
}

struct GameAppearance: ViewModifier {
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("accent") private var accent = GameAccent.indigo.rawValue

    func body(content: Content) -> some View {
        content
            .tint((GameAccent(rawValue: accent) ?? .indigo).color)
            .accentColor((GameAccent(rawValue: accent) ?? .indigo).color)
            .preferredColorScheme(appearance == "system" ? nil : appearance == "dark" ? .dark : .light)
    }
}

struct GameSettings: View {
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("accent") private var accent = GameAccent.indigo.rawValue
    @AppStorage("defaultDifficulty") private var difficulty = Difficulty.easy.rawValue
    @AppStorage("highlightPeers") private var highlightPeers = true
    @AppStorage("highlightMatches") private var highlightMatches = true
    @AppStorage("showConflicts") private var showConflicts = true
    @AppStorage("showTimer") private var showTimer = true
    @AppStorage("autoPause") private var autoPause = true
    @AppStorage("mistakeLimit") private var mistakeLimit = 3
    @AppStorage("animationsEnabled") private var animationsEnabled = true

    var body: some View {
        Form {
            Section("Оформление") {
                Picker("Тема", selection: $appearance) {
                    Text("Системная").tag("system")
                    Text("Светлая").tag("light")
                    Text("Тёмная").tag("dark")
                }
                Picker("Цвет акцента", selection: $accent) {
                    ForEach(GameAccent.allCases) { color in
                        Text(color.title).tag(color.rawValue)
                    }
                }
            }
            Section("Эффекты") {
                Toggle("Плавные анимации", isOn: $animationsEnabled)
                Text("Системная настройка уменьшения движения имеет приоритет.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Игровое поле") {
                Toggle("Подсвечивать строку, столбец и блок", isOn: $highlightPeers)
                Toggle("Выделять одинаковые числа", isOn: $highlightMatches)
                Toggle("Показывать конфликты чисел", isOn: $showConflicts)
                Text("Конфликт — повтор числа в строке, столбце или блоке 3 × 3. Подсветка не раскрывает решение.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Игра") {
                Picker("Сложность новой партии", selection: $difficulty) {
                    ForEach(Difficulty.allCases) { level in
                        Text(level.title).tag(level.rawValue)
                    }
                }
                Picker("Лимит ошибок", selection: $mistakeLimit) {
                    Text("Без ограничений").tag(0)
                    ForEach(1..<11) { limit in Text("\(limit)").tag(limit) }
                }
                Text("Лимит применяется к новой партии. При его достижении — проигрыш. Отмена хода не уменьшает счётчик.")
                    .font(.caption).foregroundStyle(.secondary)
                Toggle("Показывать таймер", isOn: $showTimer)
                Toggle("Пауза при переходе в другое приложение", isOn: $autoPause)
                Text("Партия сохраняется автоматически после каждого хода. Изменение сложности применяется к следующей игре.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 510, height: 650)
        .modifier(GameAppearance())
    }
}

#Preview {
    GameSettings()
}
