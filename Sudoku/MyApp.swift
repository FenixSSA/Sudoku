import SwiftUI

@main
struct MyApp: App {
    @State private var game = SudokuGame()

    var body: some Scene {
        Window("Sudoku", id: "sudoku") {
            ContentView(game: game)
                .modifier(GameAppearance())
        }
        .defaultSize(width: 1040, height: 820)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Новая игра…") { game.showsNewGame = true }
                    .keyboardShortcut("n")
                    .disabled(game.isLoading)
            }
            CommandGroup(replacing: .undoRedo) {
                Button("Отменить ход") { game.undo() }
                    .keyboardShortcut("z")
                    .disabled(!game.canUndo)
            }
            CommandMenu("Игра") {
                Button(game.isPaused ? "Продолжить" : "Пауза") { game.isPaused.toggle() }
                    .keyboardShortcut("p")
                    .disabled(game.snapshot == nil || game.isFinished || game.isLoading)
                Divider()
                Toggle("Режим заметок", isOn: $game.notesMode)
                    .keyboardShortcut("m")
                    .disabled(!game.canEdit)
                Button("Подсказка") { game.hint() }
                    .keyboardShortcut("h", modifiers: [.command, .shift])
                    .disabled(!game.canEdit)
                Button("Очистить клетку") { game.enter(0) }
                    .disabled(!game.canEdit || game.selected == nil)
            }
            CommandGroup(replacing: .help) {
                Button("Как играть в судоку") { game.showsHelp = true }
            }
        }
        Settings {
            GameSettings()
        }
    }
}
