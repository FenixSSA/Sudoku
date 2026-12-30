#!/bin/sh
set -eu
project_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
test_dir=$(mktemp -d "${TMPDIR:-/tmp}/sudoku-scoring.XXXXXX")
trap 'rm -rf "$test_dir"' EXIT
mkdir -p "$test_dir/Sources/SudokuScoring" "$test_dir/Tests/SudokuScoringTests"
cp "$project_root/Sudoku/SudokuGame.swift" "$project_root/Sudoku/Leaderboard.swift" "$test_dir/Sources/SudokuScoring/"
cp "$project_root/Tests/ScoringTests.swift" "$test_dir/Tests/SudokuScoringTests/"
cat > "$test_dir/Package.swift" <<'SWIFT'
// swift-tools-version: 6.0
import PackageDescription
let package = Package(
    name: "SudokuScoring",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "SudokuScoring"),
        .testTarget(name: "SudokuScoringTests", dependencies: ["SudokuScoring"])
    ]
)
SWIFT
export CLANG_MODULE_CACHE_PATH="$test_dir/ModuleCache"
export SWIFT_MODULECACHE_PATH="$test_dir/ModuleCache"
xcrun swift test --package-path "$test_dir" --disable-sandbox \
    --cache-path "$test_dir/cache" --config-path "$test_dir/config" \
    --security-path "$test_dir/security"
