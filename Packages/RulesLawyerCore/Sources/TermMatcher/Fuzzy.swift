enum Fuzzy {
    static func editDistance(_ lhs: String, _ rhs: String) -> Int {
        let a = Array(lhs), b = Array(rhs)
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var previous = Array(0...b.count)
        for i in 1...a.count {
            var current = [i] + Array(repeating: 0, count: b.count)
            for j in 1...b.count {
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
            }
            previous = current
        }
        return previous[b.count]
    }

    static func matches(heard: [String], phrase: [String]) -> Bool {
        guard heard.count == phrase.count, heard != phrase else { return false }
        guard zip(heard, phrase).allSatisfy({ $0.first == $1.first }) else { return false }
        let target = phrase.joined(separator: " ")
        let spoken = heard.joined(separator: " ")
        let budget = allowedEdits(phraseLength: target.count, tokenCount: phrase.count)
        guard budget > 0, abs(spoken.count - target.count) <= budget else { return false }
        return editDistance(spoken, target) <= budget
    }

    static func allowedEdits(phraseLength: Int, tokenCount: Int) -> Int {
        if tokenCount == 1 {
            return phraseLength >= 9 ? 2 : (phraseLength >= 6 ? 1 : 0)
        }
        return phraseLength / 4
    }
}
