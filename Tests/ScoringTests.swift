import Foundation
import Testing
@testable import SudokuScoring

@MainActor
private func withGame(_ body: (SudokuGame, UserDefaults) throws -> Void) throws {
    let suite = "Sudoku.ScoringChecks." + UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let solution = (0..<81).map { ($0 / 9 * 3 + $0 / 27 + $0 % 9) % 9 + 1 }
    let empty = Array(repeating: 0, count: 81)
    let snapshot = GameSnapshot(puzzle: Puzzle(givens: empty, solution: solution),
                                difficulty: .easy, values: empty,
                                notes: Array(repeating: [], count: 81), seconds: 0,
                                hints: 0, mistakeLimit: 0, gameID: UUID(),
                                scoring: ScoreBreakdown())
    defaults.set(try JSONEncoder().encode(snapshot), forKey: "sudoku.savedGame.v1")
    try body(SudokuGame(defaults: defaults), defaults)
}

@Test @MainActor func startsAtZeroAndWaitingNeverDeducts() throws {
    try withGame { game, _ in
        #expect(game.scoreBreakdown.total == 0)
        for _ in 0..<50 { game.tick() }
        #expect(game.scoreBreakdown.total == 0)
        game.selected = 0
        game.enter(1)
        #expect(game.scoreBreakdown.total == 150)
        for _ in 0..<50 { game.tick() }
        #expect(game.scoreBreakdown.total == 150)
    }
}

@Test @MainActor func speedBoundariesAndDifficulty() {
    for (seconds, points) in [(0, 150), (15, 150), (16, 125), (30, 125), (31, 100)] {
        for (difficulty, multiplier) in [(Difficulty.easy, 1), (.medium, 2), (.hard, 3)] {
            var score = ScoreBreakdown()
            score.start(at: 100)
            #expect(score.award(0, at: 100 + seconds, difficulty: difficulty)?.points == points * multiplier)
        }
    }
}

@Test @MainActor func streakRewardsEveryFifthDistinctCell() {
    var score = ScoreBreakdown()
    for index in 0..<10 { _ = score.award(index, at: index, difficulty: .easy) }
    #expect(score.base == 1_000)
    #expect(score.timeBonus == 500)
    #expect(score.streakBonus == 200)
    #expect(score.award(0, at: 10, difficulty: .easy) == nil)
    #expect(score.streak == 10)
}

@Test @MainActor func mistakePreservesPointsButBreaksBonuses() throws {
    try withGame { game, _ in
        game.selected = 0
        game.enter(1)
        game.selected = 1
        game.enter(9)
        #expect(game.scoreBreakdown.total == 150)
        #expect(game.scoreBreakdown.streak == 0)
        game.undo()
        game.enter(2)
        #expect(game.lastScoreAward?.points == 100)
        game.selected = 2
        game.enter(3)
        #expect(game.lastScoreAward?.points == 150)
    }
}

@Test @MainActor func undoEraseAndReloadCannotFarmPoints() throws {
    try withGame { game, defaults in
        game.selected = 0
        game.enter(1)
        game.undo()
        game.enter(1)
        #expect(game.scoreBreakdown.total == 150)
        #expect(game.lastScoreAward == nil)
        game.enter(0)
        let restored = SudokuGame(defaults: defaults)
        restored.selected = 0
        restored.enter(1)
        #expect(restored.scoreBreakdown.total == 150)
        #expect(restored.scoreBreakdown.streak == 1)
        #expect(restored.lastScoreAward == nil)
    }
}

@Test @MainActor func hintCannotBeUndoneForPoints() throws {
    try withGame { game, defaults in
        game.selected = 0
        game.hint()
        #expect(game.scoreBreakdown.total == 0)
        game.undo()
        let restored = SudokuGame(defaults: defaults)
        restored.selected = 0
        restored.enter(1)
        #expect(restored.scoreBreakdown.total == 0)
        restored.selected = 1
        restored.enter(2)
        #expect(restored.lastScoreAward?.points == 100)
    }
}

@Test @MainActor func notesStartClockWithoutResettingSpeedOrStreak() throws {
    try withGame { game, _ in
        game.selected = 0
        game.notesMode = true
        game.enter(1)
        #expect(game.scoreBreakdown.total == 0)
        for _ in 0..<16 { game.tick() }
        game.enter(2)
        game.notesMode = false
        game.enter(1)
        #expect(game.lastScoreAward?.points == 125)
        #expect(game.scoreBreakdown.streak == 1)
    }
}

@Test @MainActor func pauseAndReloadPreserveSpeedInterval() throws {
    try withGame { game, defaults in
        game.selected = 0
        game.enter(1)
        for _ in 0..<15 { game.tick() }
        game.isPaused = true
        for _ in 0..<100 { game.tick() }
        #expect(game.snapshot?.seconds == 15)
        let restored = SudokuGame(defaults: defaults)
        restored.selected = 1
        restored.enter(2)
        #expect(restored.lastScoreAward?.points == 150)
    }
}

@Test @MainActor func victoryRecordsEarnedTotal() throws {
    try withGame { game, defaults in
        let solution = try #require(game.snapshot?.puzzle.solution)
        for index in 0..<81 {
            game.selected = index
            game.enter(solution[index])
        }
        #expect(game.isComplete)
        #expect(game.scoreBreakdown.total == 81 * 150 + 16 * 100)
        #expect(game.recordVictory(name: "Player"))
        let restored = SudokuGame(defaults: defaults)
        #expect(restored.leaderboard.first?.score == game.scoreBreakdown.total)
    }
}
