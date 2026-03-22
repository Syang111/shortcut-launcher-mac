import Foundation

struct SearchScore {
    let coverageCount: Int
    let totalScore: Double
    let actionSubtotal: Double
    let exactPrefixCount: Int

    static let zero = SearchScore(
        coverageCount: 0,
        totalScore: 0,
        actionSubtotal: 0,
        exactPrefixCount: 0
    )
}

struct IndexedShortcut {
    let record: ShortcutRecord
    let actionTokens: [String]
    let appTokens: [String]
    let tokenAliases: [String]
    let shortcutAliases: [String]
    let phraseCandidates: [String]
    let actionPhrase: String
    let tokenPhraseCandidates: [String]

    init(record: ShortcutRecord) throws {
        self.record = record

        let actionPhrase = QueryNormalizer.normalize(record.action)
        let appPhrase = QueryNormalizer.normalize(record.app)
        let shortcutAliasTokens = try ShortcutAliasBuilder.aliases(for: record)
            .flatMap { QueryNormalizer.tokenize($0) }

        var tokenAliases: [String] = []
        var tokenPhraseCandidates: [String] = []

        for rawToken in record.tokens ?? [] {
            let normalized = QueryNormalizer.normalize(rawToken)
            guard !normalized.isEmpty else {
                continue
            }

            tokenAliases.append(contentsOf: QueryNormalizer.tokenize(normalized))
            if QueryNormalizer.tokenize(normalized).count > 1 {
                tokenPhraseCandidates.append(normalized)
            }
        }

        self.actionTokens = QueryNormalizer.tokenize(actionPhrase)
        self.appTokens = QueryNormalizer.tokenize(appPhrase)
        self.tokenAliases = uniqueStrings(tokenAliases)
        self.shortcutAliases = uniqueStrings(shortcutAliasTokens)
        self.actionPhrase = actionPhrase
        self.tokenPhraseCandidates = uniqueStrings(tokenPhraseCandidates)
        self.phraseCandidates = uniqueStrings(
            ([actionPhrase].filter { QueryNormalizer.tokenize($0).count > 1 }) + tokenPhraseCandidates
        )
    }
}

struct SearchScorer {
    func score(query: String, document: IndexedShortcut) -> SearchScore {
        let normalizedQuery = QueryNormalizer.normalize(query)
        let queryTokens = QueryNormalizer.tokenize(normalizedQuery)
        guard !queryTokens.isEmpty else {
            return .zero
        }

        var coverageCount = 0
        var totalScore = 0.0
        var actionSubtotal = 0.0
        var exactPrefixCount = 0
        var winningFields: [SearchField] = []
        var hasExactActionToken = false
        var hasExactAppToken = false

        for queryToken in queryTokens {
            guard let bestMatch = bestMatch(for: queryToken, in: document) else {
                continue
            }

            coverageCount += 1
            totalScore += bestMatch.weightedScore
            winningFields.append(bestMatch.field)

            if bestMatch.field == .action {
                actionSubtotal += bestMatch.weightedScore
            }

            if bestMatch.matchClass == .exact || bestMatch.matchClass == .prefix {
                exactPrefixCount += 1
            }

            if bestMatch.field == .action && bestMatch.matchClass == .exact {
                hasExactActionToken = true
            }

            if bestMatch.field == .app && bestMatch.matchClass == .exact {
                hasExactAppToken = true
            }
        }

        guard coverageCount > 0 else {
            return .zero
        }

        if !document.actionPhrase.isEmpty, document.actionPhrase.contains(normalizedQuery) {
            totalScore += 20
        }

        if document.tokenPhraseCandidates.contains(where: { $0.contains(normalizedQuery) }) {
            totalScore += 15
        }

        if coverageCount == queryTokens.count, Set(winningFields).count == 1 {
            totalScore += 10
        }

        if hasExactActionToken && hasExactAppToken {
            totalScore += 15
        }

        return SearchScore(
            coverageCount: coverageCount,
            totalScore: totalScore,
            actionSubtotal: actionSubtotal,
            exactPrefixCount: exactPrefixCount
        )
    }

    private func bestMatch(for queryToken: String, in document: IndexedShortcut) -> TokenMatch? {
        let fieldCandidates: [(SearchField, [String])] = [
            (.action, document.actionTokens),
            (.shortcut, document.shortcutAliases),
            (.tokens, document.tokenAliases),
            (.app, document.appTokens)
        ]

        var best: TokenMatch?

        for (field, candidates) in fieldCandidates {
            for candidate in candidates {
                guard let candidateMatch = scoreCandidate(queryToken: queryToken, candidate: candidate, field: field) else {
                    continue
                }

                if best == nil || candidateMatch.isBetter(than: best!) {
                    best = candidateMatch
                }
            }
        }

        return best
    }

    private func scoreCandidate(queryToken: String, candidate: String, field: SearchField) -> TokenMatch? {
        guard !candidate.isEmpty else {
            return nil
        }

        if candidate == queryToken {
            return TokenMatch(field: field, matchClass: .exact, weightedScore: 100 * field.multiplier)
        }

        if candidate.hasPrefix(queryToken) {
            return TokenMatch(field: field, matchClass: .prefix, weightedScore: 70 * field.multiplier)
        }

        if candidate.contains(queryToken) {
            return TokenMatch(field: field, matchClass: .substring, weightedScore: 45 * field.multiplier)
        }

        guard queryToken.count >= 2,
              let baseScore = fuzzyBaseScore(queryToken: queryToken, candidate: candidate),
              baseScore >= 15 else {
            return nil
        }

        return TokenMatch(field: field, matchClass: .fuzzy, weightedScore: Double(baseScore) * field.multiplier)
    }

    private func fuzzyBaseScore(queryToken: String, candidate: String) -> Int? {
        let queryCharacters = Array(queryToken)
        let candidateCharacters = Array(candidate)

        var queryIndex = 0
        var previousMatchIndex: Int?
        var gapPenalty = 0

        for (candidateIndex, candidateCharacter) in candidateCharacters.enumerated() {
            guard queryIndex < queryCharacters.count else {
                break
            }

            if candidateCharacter != queryCharacters[queryIndex] {
                continue
            }

            if let previousMatchIndex {
                gapPenalty += max(0, candidateIndex - previousMatchIndex - 2)
            }

            previousMatchIndex = candidateIndex
            queryIndex += 1
        }

        guard queryIndex == queryCharacters.count else {
            return nil
        }

        gapPenalty = min(gapPenalty, 20)
        return max(5, 25 - gapPenalty)
    }
}

private enum SearchField {
    case action
    case tokens
    case app
    case shortcut

    var multiplier: Double {
        switch self {
        case .action:
            return 1.0
        case .tokens:
            return 0.70
        case .app:
            return 0.45
        case .shortcut:
            return 0.85
        }
    }

    var priority: Int {
        switch self {
        case .action:
            return 4
        case .shortcut:
            return 3
        case .tokens:
            return 2
        case .app:
            return 1
        }
    }
}

private enum MatchClass: Int {
    case exact = 4
    case prefix = 3
    case substring = 2
    case fuzzy = 1
}

private struct TokenMatch {
    let field: SearchField
    let matchClass: MatchClass
    let weightedScore: Double

    func isBetter(than other: TokenMatch) -> Bool {
        if weightedScore != other.weightedScore {
            return weightedScore > other.weightedScore
        }

        if matchClass != other.matchClass {
            return matchClass.rawValue > other.matchClass.rawValue
        }

        return field.priority > other.field.priority
    }
}

private func uniqueStrings(_ values: [String]) -> [String] {
    var seen = Set<String>()
    var ordered: [String] = []

    for value in values where !value.isEmpty {
        if seen.insert(value).inserted {
            ordered.append(value)
        }
    }

    return ordered
}
