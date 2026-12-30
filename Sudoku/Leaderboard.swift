import Foundation

struct ScoreBreakdown: Codable {
    private(set) var base = 0
    private(set) var timeBonus = 0
    private(set) var streakBonus = 0
    private(set) var streak = 0
    // This ledger intentionally survives undo and includes cells revealed by hints.
    private(set) var claimedCells: Set<Int> = []
    private(set) var lastCorrectSecond: Int?
    private(set) var speedBlocked = false

    var total: Int { base + timeBonus + streakBonus }

    init(claimedCells: Set<Int> = []) {
        self.claimedCells = claimedCells
    }

    mutating func start(at seconds: Int) {
        if lastCorrectSecond == nil { lastCorrectSecond = seconds }
    }

    mutating func interrupt() {
        streak = 0
        speedBlocked = true
    }

    mutating func reveal(_ index: Int, at seconds: Int) {
        start(at: seconds)
        claimedCells.insert(index)
        interrupt()
    }

    mutating func award(_ index: Int, at seconds: Int, difficulty: Difficulty) -> ScoreAward? {
        guard claimedCells.insert(index).inserted else { return nil }
        start(at: seconds)
        let elapsed = max(0, seconds - (lastCorrectSecond ?? seconds))
        let speed = speedBlocked ? 0 : elapsed <= 15 ? 50 : elapsed <= 30 ? 25 : 0
        streak += 1
        let series = streak.isMultiple(of: 5) ? 100 : 0
        let multiplier: Int
        switch difficulty {
        case .easy: multiplier = 1
        case .medium: multiplier = 2
        case .hard: multiplier = 3
        }
        base += 100 * multiplier
        timeBonus += speed * multiplier
        streakBonus += series * multiplier
        lastCorrectSecond = seconds
        speedBlocked = false
        return ScoreAward(points: (100 + speed + series) * multiplier,
                          speedBonus: speed * multiplier, streakBonus: series * multiplier)
    }
}

struct ScoreAward: Identifiable {
    let id = UUID()
    let points: Int
    let speedBonus: Int
    let streakBonus: Int
}

struct LeaderboardEntry: Codable, Identifiable, Equatable {
    let id: UUID
    let name: String
    let score: Int
    let difficulty: Difficulty
    let seconds: Int
    let mistakes: Int
    let hints: Int
    let date: Date

    static func ranksBefore(_ lhs: Self, _ rhs: Self) -> Bool {
        if lhs.score != rhs.score { return lhs.score > rhs.score }
        if lhs.seconds != rhs.seconds { return lhs.seconds < rhs.seconds }
        if lhs.date != rhs.date { return lhs.date < rhs.date }
        return lhs.id.uuidString < rhs.id.uuidString
    }
}
