/// Normalized words indexed by their first scalar, so that scanning costs
/// roughly linear time in the length of the input.
struct PatternIndex: Sendable {

    /// One run of a normalized word.
    struct Token: Sendable, Hashable {
        let scalar: Unicode.Scalar
        let count: Int
    }

    private struct Pattern: Sendable {
        let tokens: [Token]
        let id: Int
    }

    private var buckets: [Unicode.Scalar: [Pattern]] = [:]

    mutating func insert(_ tokens: [Token], id: Int) {
        guard let first = tokens.first else { return }
        buckets[first.scalar, default: []].append(Pattern(tokens: tokens, id: id))
    }

    /// Reports every place a word occurs in `runs`.
    ///
    /// A run of the input matches a token when the scalar is the same and the
    /// input repeats it at least as often as the word does.
    ///
    /// - Parameters:
    ///   - anchored: Only report words spanning the whole of `runs`.
    ///   - body: Receives the word's id and the original character range.
    ///     Return `false` to stop scanning.
    /// - Returns: `false` if `body` stopped the scan.
    @discardableResult
    func scan(
        _ runs: [TextNormalizer.Run],
        anchored: Bool,
        _ body: (_ id: Int, _ range: Range<Int>) -> Bool
    ) -> Bool {
        let starts = anchored ? 0..<min(1, runs.count) : 0..<runs.count

        for start in starts {
            guard let candidates = buckets[runs[start].scalar] else { continue }

            candidates: for pattern in candidates {
                let length = pattern.tokens.count
                guard anchored ? length == runs.count : length <= runs.count - start else { continue }

                for (offset, token) in pattern.tokens.enumerated() {
                    let run = runs[start + offset]
                    guard run.scalar == token.scalar, run.count >= token.count else {
                        continue candidates
                    }
                }
                guard body(pattern.id, runs[start].start..<runs[start + length - 1].end) else {
                    return false
                }
            }
        }
        return true
    }
}
