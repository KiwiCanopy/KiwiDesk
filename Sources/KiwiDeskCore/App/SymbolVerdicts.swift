/// Which names are SF Symbols, kept once asked: the answer cannot
/// change while the process runs, and every bar pass asks it again
/// for each configured icon.
struct SymbolVerdicts {
    /// The icon picker asks for every query typed, so the store
    /// starts over here.
    static let limit = 256

    private(set) var known: [String: Bool] = [:]

    /// Whether `name` is a symbol, asking `read` once per name.
    mutating func verdict(
        of name: String,
        read: () -> Bool
    ) -> Bool {
        if let answer = known[name] { return answer }
        let answer = read()
        if known.count >= Self.limit { known.removeAll() }
        known[name] = answer
        return answer
    }
}
