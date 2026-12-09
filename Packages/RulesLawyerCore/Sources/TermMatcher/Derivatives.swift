import RulesContent

public enum Derivatives {
    public static func forms(of name: String) -> [String] {
        let tokens = Normalizer.tokens(name)
        guard tokens.count == 1, let word = tokens.first, word.count >= 3, word.allSatisfy(\.isLetter) else { return [] }

        var forms: [String] = []
        if word.hasSuffix("ied") {
            forms.append(String(word.dropLast(3)) + "y")
        } else if word.hasSuffix("ed") {
            let base = String(word.dropLast(2))
            forms.append(base)
            forms.append(String(word.dropLast()))
            if let last = base.last, base.count >= 2, base.dropLast().last == last, !"aeiou".contains(last) {
                forms.append(String(base.dropLast()))
            }
        } else {
            let sibilant = ["s", "x", "z", "ch", "sh"].contains { word.hasSuffix($0) }
            let silentE = word.hasSuffix("e")
            forms.append(word + (sibilant ? "es" : "s"))
            forms.append(word + (silentE ? "d" : "ed"))
            forms.append((silentE ? String(word.dropLast()) : word) + "ing")
        }

        var seen: Set<String> = [word]
        return forms.filter { seen.insert($0).inserted }
    }
}
