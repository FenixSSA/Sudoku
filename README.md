# Sudoku

A native macOS Sudoku game built with SwiftUI. The game interface is in Russian.

![Sudoku running on macOS in dark mode, showing the puzzle grid, pencil marks, and game controls](docs/gameplay.jpg)

## Features

- Generated puzzles with a unique solution and three difficulty levels
- Keyboard navigation, pencil marks, hints, and undo
- Automatic saving, a timer, and an optional mistake limit
- Combo scoring and a local leaderboard
- Light, dark, and system appearances with selectable accent colors

## Build and run

The Xcode project targets macOS 26.6.2 or later and was verified with Xcode 27.3. It has no third-party dependencies.

```sh
git clone https://github.com/FenixSSA/Sudoku.git
cd Sudoku
open Sudoku.xcodeproj
```

In Xcode, select the **Sudoku** scheme and **My Mac**, then press **⌘R**. Local macOS builds use ad hoc signing.

Build from the command line with `xcodebuild`.

```sh
xcodebuild -project Sudoku.xcodeproj -scheme Sudoku -configuration Release \
  -destination 'platform=macOS' -derivedDataPath DerivedData build
```

Xcode writes the app to `DerivedData/Build/Products/Release/Sudoku.app`.

## Tests

Run the scoring and leaderboard tests with the Xcode Swift toolchain.

```sh
sh Tests/run-scoring-tests.sh
```

## License

Distributed under the [Apache License 2.0](LICENSE).
