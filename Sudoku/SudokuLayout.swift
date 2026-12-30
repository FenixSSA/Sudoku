import Foundation

enum SudokuLayout {
    static func boardSide(in size: CGSize) -> CGFloat {
        // Split-view layout can briefly propose zero width while opening or resizing.
        guard size.width.isFinite, size.height.isFinite else { return 0 }
        let availableWidth = max(0, size.width - 64)
        let preferredHeight = max(320, size.height - 350)
        return max(0, min(540, preferredHeight, availableWidth))
    }
}
