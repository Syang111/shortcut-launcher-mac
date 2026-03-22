import Foundation

struct SearchIndex {
    let documents: [IndexedShortcut]

    init(records: [ShortcutRecord]) throws {
        self.documents = try records.map(IndexedShortcut.init(record:))
    }

    init(documents: [IndexedShortcut]) {
        self.documents = documents
    }

    func search(_ query: String, limit: Int = 20) -> [ShortcutRecord] {
        let normalizedQuery = QueryNormalizer.normalize(query)
        guard !normalizedQuery.isEmpty else {
            return []
        }

        let scorer = SearchScorer()
        let locale = Locale(identifier: "en_US_POSIX")
        let scoredDocuments: [(document: IndexedShortcut, score: SearchScore)] = documents.map { document in
            (document: document, score: scorer.score(query: normalizedQuery, document: document))
        }

        let eligibleDocuments = scoredDocuments.filter { $0.score.coverageCount > 0 }
        let sortedDocuments = eligibleDocuments.sorted { lhs, rhs in
            if lhs.score.coverageCount != rhs.score.coverageCount {
                return lhs.score.coverageCount > rhs.score.coverageCount
            }

            if lhs.score.totalScore != rhs.score.totalScore {
                return lhs.score.totalScore > rhs.score.totalScore
            }

            if lhs.score.actionSubtotal != rhs.score.actionSubtotal {
                return lhs.score.actionSubtotal > rhs.score.actionSubtotal
            }

            if lhs.score.exactPrefixCount != rhs.score.exactPrefixCount {
                return lhs.score.exactPrefixCount > rhs.score.exactPrefixCount
            }

            if lhs.document.record.action.count != rhs.document.record.action.count {
                return lhs.document.record.action.count < rhs.document.record.action.count
            }

            let appComparison = lhs.document.record.app.compare(
                rhs.document.record.app,
                options: [.caseInsensitive],
                range: nil,
                locale: locale
            )
            if appComparison != .orderedSame {
                return appComparison == .orderedAscending
            }

            let actionComparison = lhs.document.record.action.compare(
                rhs.document.record.action,
                options: [.caseInsensitive],
                range: nil,
                locale: locale
            )
            if actionComparison != .orderedSame {
                return actionComparison == .orderedAscending
            }

            return utf8LexicographicallyPrecedes(lhs.document.record.id, rhs.document.record.id)
        }

        return sortedDocuments.prefix(limit).map { $0.document.record }
    }
}

private func utf8LexicographicallyPrecedes(_ lhs: String, _ rhs: String) -> Bool {
    lhs.utf8.lexicographicallyPrecedes(rhs.utf8)
}
