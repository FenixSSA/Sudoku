import Foundation
import Observation

enum Difficulty: String, CaseIterable, Codable, Identifiable, Sendable {
    case easy, medium, hard
    var id: String { rawValue }
    var title: String {
        switch self {
        case .easy: "Лёгкая"
        case .medium: "Средняя"
        case .hard: "Сложная"
        }
    }
    var subtitle: String {
        switch self {
        case .easy: "Для неспешного начала"
        case .medium: "Время сосредоточиться"
        case .hard: "Для любителей вызова"
        }
    }
    var clues: Int {
        switch self {
        case .easy: 44
        case .medium: 35
        case .hard: 28
        }
    }
}

struct Puzzle: Codable, Sendable {
    let givens: [Int]
    let solution: [Int]
}

enum SudokuGenerator {
    // Permuting rows within bands, bands, columns and symbols preserves Sudoku rules.
    nonisolated static func make(clues: Int) -> Puzzle {
        let rows = (0..<3).shuffled().flatMap { band in
            (0..<3).shuffled().map { band * 3 + $0 }
        }
        let columns = (0..<3).shuffled().flatMap { stack in
            (0..<3).shuffled().map { stack * 3 + $0 }
        }
        let symbols = Array(1...9).shuffled()
        let solution = rows.flatMap { row in
            columns.map { column in symbols[(row * 3 + row / 3 + column) % 9] }
        }
        var givens = solution
        var remaining = 81
        for index in (0..<81).shuffled() {
            guard remaining > clues else { break }
            let previous = givens[index]
            givens[index] = 0
            if solutionCount(givens) == 1 {
                remaining -= 1
            } else {
                givens[index] = previous
            }
        }
        return Puzzle(givens: givens, solution: solution)
    }

    // Minimum remaining values keeps the uniqueness check small. Stop after two solutions.
    nonisolated static func solutionCount(_ input: [Int]) -> Int {
        var board = input
        func search() -> Int {
            var bestIndex: Int?
            var bestCandidates = [Int]()
            for index in 0..<81 where board[index] == 0 {
                let candidates = (1...9).filter { digit in
                    !(0..<81).contains { other in
                        board[other] == digit && peers(index, other)
                    }
                }
                if candidates.isEmpty { return 0 }
                if bestIndex == nil || candidates.count < bestCandidates.count {
                    bestIndex = index
                    bestCandidates = candidates
                    if candidates.count == 1 { break }
                }
            }
            guard let index = bestIndex else { return 1 }
            var count = 0
            for digit in bestCandidates {
                board[index] = digit
                count += search()
                if count >= 2 { break }
            }
            board[index] = 0
            return count
        }
        return search()
    }

    nonisolated static func peers(_ first: Int, _ second: Int) -> Bool {
        first / 9 == second / 9 || first % 9 == second % 9 ||
        (first / 27 == second / 27 && first % 9 / 3 == second % 9 / 3)
    }
}

struct GameSnapshot: Codable {
    let puzzle: Puzzle
    let difficulty: Difficulty
    var values: [Int]
    var notes: [Set<Int>]
    var seconds: Int
    var hints: Int
    // Optional fields preserve compatibility with previously saved games.
    var mistakeCount: Int? = nil
    var mistakeLimit: Int? = nil
    var gameID: UUID? = nil
    var resultRecorded: Bool? = nil
    var scoring: ScoreBreakdown? = nil
}

struct Move {
    let values: [Int]
    let notes: [Set<Int>]
}

@MainActor @Observable
final class SudokuGame {
    private(set) var snapshot: GameSnapshot?
    private(set) var history: [Move] = []
    private(set) var isLoading = false
    private(set) var lastScoreAward: ScoreAward?
    var selected: Int?
    var showsNewGame = false
    var showsHelp = false
    var showsVictory = false
    var showsLeaderboard = false
    private(set) var leaderboard: [LeaderboardEntry] = []
    private(set) var lastPlayerName = ""
    private let leaderboardKey = "sudoku.leaderboard.v1"
    private let playerNameKey = "sudoku.lastPlayerName.v1"
    var notesMode = false
    var isPaused = false
    var message = "Выберите клетку и впишите число."
    private let saveKey = "sudoku.savedGame.v1"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        lastPlayerName = defaults.string(forKey: playerNameKey) ?? ""
        if let data = defaults.data(forKey: leaderboardKey),
           let entries = try? JSONDecoder().decode([LeaderboardEntry].self, from: data) {
            leaderboard = Array(entries.sorted(by: LeaderboardEntry.ranksBefore).prefix(100))
        }
        if let data = defaults.data(forKey: saveKey),
           let saved = try? JSONDecoder().decode(GameSnapshot.self, from: data),
           saved.values.count == 81, saved.notes.count == 81,
           saved.puzzle.givens.count == 81, saved.puzzle.solution.count == 81 {
            snapshot = saved
            if snapshot?.scoring == nil {
                // Existing filled cells have no reliable move history; do not award them retroactively.
                let claimed = Set((0..<81).filter { saved.values[$0] != 0 })
                snapshot?.scoring = ScoreBreakdown(claimedCells: claimed)
            }
            selected = saved.values.firstIndex(of: 0)
            if snapshot?.gameID == nil { snapshot?.gameID = UUID() }
            save()
            if isLost {
                message = "Лимит ошибок исчерпан. Попробуйте новую партию."
            } else if isComplete {
                message = "Прекрасная работа — судоку решено!"
            }
        }
    }

    var isComplete: Bool {
        guard let snapshot else { return false }
        return snapshot.values == snapshot.puzzle.solution
    }
    var mistakes: Int { snapshot?.mistakeCount ?? 0 }
    var mistakeLimit: Int { snapshot?.mistakeLimit ?? 3 }
    var isLost: Bool { snapshot != nil && mistakeLimit > 0 && mistakes >= mistakeLimit }
    var isFinished: Bool { isComplete || isLost }
    var canEdit: Bool { snapshot != nil && !isPaused && !isLoading && !isFinished }
    var canUndo: Bool { !history.isEmpty && !isPaused && !isLoading && !isFinished }
    var mistakeSummary: String { mistakeLimit == 0 ? "\(mistakes) · без лимита" : "\(mistakes) / \(mistakeLimit)" }
    var filled: Int { snapshot?.values.filter { $0 != 0 }.count ?? 0 }
    var time: String {
        let seconds = snapshot?.seconds ?? 0
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    func newGame(_ difficulty: Difficulty) async {
        guard !isLoading, !showsVictory else { return }
        isLoading = true
        let configuredLimit = defaults.object(forKey: "mistakeLimit") as? Int ?? 3
        let limit = (0...10).contains(configuredLimit) ? configuredLimit : 3
        let clues = difficulty.clues
        let puzzle = await Task.detached(priority: .userInitiated) {
            SudokuGenerator.make(clues: clues)
        }.value
        snapshot = GameSnapshot(puzzle: puzzle, difficulty: difficulty,
                                values: puzzle.givens, notes: Array(repeating: [], count: 81),
                                seconds: 0, hints: 0, mistakeCount: 0, mistakeLimit: limit,
                                gameID: UUID(), resultRecorded: false, scoring: ScoreBreakdown())
        history = []
        lastScoreAward = nil
        selected = puzzle.givens.firstIndex(of: 0)
        isPaused = false
        notesMode = false
        message = "Новая головоломка. Не торопитесь."
        isLoading = false
        save()
    }

    func enter(_ digit: Int) {
        guard canEdit, let index = selected, var state = snapshot,
              state.puzzle.givens[index] == 0, (0...9).contains(digit) else { return }
        let isNote = notesMode && digit != 0
        // Holding a key or clicking the current number again is not another attempt.
        guard !isNote || state.values[index] == 0 else { return }
        guard isNote || state.values[index] != digit || !state.notes[index].isEmpty else { return }
        let isMistake = !isNote && digit != 0 && digit != state.puzzle.solution[index] && digit != state.values[index]
        history.append(Move(values: state.values, notes: state.notes))
        if isNote {
            if state.notes[index].contains(digit) {
                state.notes[index].remove(digit)
            } else {
                state.notes[index].insert(digit)
            }
        } else {
            state.values[index] = digit
            state.notes[index] = []
            if digit != 0 {
                for other in 0..<81 where SudokuGenerator.peers(index, other) {
                    state.notes[other].remove(digit)
                }
            }
        }
        var scoring = state.scoring ?? ScoreBreakdown()
        scoring.start(at: state.seconds)
        lastScoreAward = nil
        if isMistake {
            state.mistakeCount = (state.mistakeCount ?? 0) + 1
            scoring.interrupt()
        } else if !isNote && digit != 0 {
            lastScoreAward = scoring.award(index, at: state.seconds, difficulty: state.difficulty)
        }
        state.scoring = scoring
        snapshot = state
        if isLost {
            message = "Лимит ошибок исчерпан. Попробуйте новую партию."
        } else if isMistake {
            message = "Это неверное число. Ошибки: \(mistakeSummary)."
        } else {
            message = isComplete ? "Прекрасная работа — судоку решено!" : "Ход записан."
        }
        save()
    }

    func undo() {
        guard canUndo, let move = history.popLast() else { return }
        snapshot?.values = move.values
        snapshot?.notes = move.notes
        lastScoreAward = nil
        message = "Последний ход отменён."
        save()
    }

    func hint() {
        guard canEdit, var state = snapshot else { return }
        let target = selected.flatMap { index in
            state.values[index] != state.puzzle.solution[index] ? index : nil
        } ?? (0..<81).first { state.values[$0] != state.puzzle.solution[$0] }
        guard let index = target else { return }
        history.append(Move(values: state.values, notes: state.notes))
        let digit = state.puzzle.solution[index]
        state.values[index] = digit
        state.notes[index] = []
        state.hints += 1
        var scoring = state.scoring ?? ScoreBreakdown()
        scoring.reveal(index, at: state.seconds)
        state.scoring = scoring
        lastScoreAward = nil
        for other in 0..<81 where SudokuGenerator.peers(index, other) {
            state.notes[other].remove(digit)
        }
        snapshot = state
        selected = index
        message = isComplete ? "Судоку решено. Отличная работа!" :
            "Строка \(index / 9 + 1), столбец \(index % 9 + 1): здесь стоит \(digit)."
        save()
    }

    func isIncorrect(_ index: Int) -> Bool {
        guard let state = snapshot else { return false }
        return state.values[index] != 0 && state.values[index] != state.puzzle.solution[index]
    }

    func conflicts(_ index: Int) -> Bool {
        guard let values = snapshot?.values, values[index] != 0 else { return false }
        return (0..<81).contains {
            $0 != index && values[$0] == values[index] && SudokuGenerator.peers(index, $0)
        }
    }

    func moveSelection(row: Int, column: Int) {
        guard canEdit else { return }
        let index = selected ?? 40
        selected = min(8, max(0, index / 9 + row)) * 9 + min(8, max(0, index % 9 + column))
    }

    func tick() {
        guard canEdit else { return }
        snapshot?.seconds += 1
        save()
    }

    var scoreBreakdown: ScoreBreakdown {
        snapshot?.scoring ?? ScoreBreakdown()
    }

    @discardableResult
    func recordVictory(name: String) -> Bool {
        let cleanedName = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(30))
        guard !cleanedName.isEmpty, isComplete, !isLost,
              let state = snapshot, let id = state.gameID,
              state.resultRecorded != true else { return false }
        if !leaderboard.contains(where: { $0.id == id }) {
            let entry = LeaderboardEntry(id: id, name: cleanedName, score: scoreBreakdown.total,
                                         difficulty: state.difficulty, seconds: state.seconds,
                                         mistakes: mistakes, hints: state.hints, date: Date())
            let entries = Array((leaderboard + [entry]).sorted(by: LeaderboardEntry.ranksBefore).prefix(100))
            guard let data = try? JSONEncoder().encode(entries) else { return false }
            defaults.set(data, forKey: leaderboardKey)
            leaderboard = entries
        }
        lastPlayerName = cleanedName
        defaults.set(cleanedName, forKey: playerNameKey)
        snapshot?.resultRecorded = true
        showsVictory = false
        save()
        return true
    }

    private func save() {
        // Restore an unfinished name prompt after relaunch, without duplicating a recorded result.
        if isComplete && !isLost && snapshot?.resultRecorded != true {
            if let id = snapshot?.gameID, leaderboard.contains(where: { $0.id == id }) {
                snapshot?.resultRecorded = true
            } else {
                showsVictory = true
            }
        }
        guard let snapshot, let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: saveKey)
    }
}
