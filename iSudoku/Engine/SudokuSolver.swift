import Foundation

/// Row/column/box rules over a flat 81-int grid (0 = empty).
enum SudokuSolver {
    static func isLegal(_ grid: [Int], _ row: Int, _ col: Int, _ digit: Int) -> Bool {
        let boxRow = (row / 3) * 3
        let boxCol = (col / 3) * 3
        for i in 0..<9 {
            if grid[row * 9 + i] == digit { return false }
            if grid[i * 9 + col] == digit { return false }
            let br = boxRow + i / 3
            let bc = boxCol + i % 3
            if grid[br * 9 + bc] == digit { return false }
        }
        return true
    }

    /// Returns the set of cell indices participating in a row/column/box duplicate.
    static func findConflictIndices(_ values: [Int]) -> Set<Int> {
        var conflicts: Set<Int> = []

        for row in 0..<9 {
            var seen: [Int: [Int]] = [:]
            for col in 0..<9 {
                let idx = row * 9 + col
                let v = values[idx]
                if v != 0 { seen[v, default: []].append(idx) }
            }
            for (_, idxs) in seen where idxs.count > 1 { conflicts.formUnion(idxs) }
        }

        for col in 0..<9 {
            var seen: [Int: [Int]] = [:]
            for row in 0..<9 {
                let idx = row * 9 + col
                let v = values[idx]
                if v != 0 { seen[v, default: []].append(idx) }
            }
            for (_, idxs) in seen where idxs.count > 1 { conflicts.formUnion(idxs) }
        }

        for boxRow in stride(from: 0, to: 9, by: 3) {
            for boxCol in stride(from: 0, to: 9, by: 3) {
                var seen: [Int: [Int]] = [:]
                for r in boxRow..<(boxRow + 3) {
                    for c in boxCol..<(boxCol + 3) {
                        let idx = r * 9 + c
                        let v = values[idx]
                        if v != 0 { seen[v, default: []].append(idx) }
                    }
                }
                for (_, idxs) in seen where idxs.count > 1 { conflicts.formUnion(idxs) }
            }
        }

        return conflicts
    }
}
