//  NeuroLaudo — de que região é o exame, para abrir as séries certas de cada um.
//  Vale o nome do exame; se ele não disser, a parte do corpo do cabeçalho; por fim, as sequências.

import Foundation

enum StudyRegion: String, CaseIterable, Sendable {
    case brain, sella, orbits, face, ears, neck, spine, vessels

    var label: String {
        switch self {
        case .brain: return "encéfalo"
        case .sella: return "sela túrcica"
        case .orbits: return "órbitas"
        case .face: return "face"
        case .ears: return "ouvidos"
        case .neck: return "pescoço"
        case .spine: return "coluna"
        case .vessels: return "angio"
        }
    }

    /// Palavras (já sem acento e em maiúsculas) que bastam para reconhecer cada região, na ordem de conferência.
    private static let words: [(region: StudyRegion, words: Set<String>)] = [
        (.sella, ["SELA", "SELLA", "SELLAR", "TURCICA", "TURCA", "HIPOFISE", "HIPOFISARIA", "PITUITARY"]),
        (.ears, ["MASTOIDE", "MASTOIDES", "MASTOID", "OUVIDO", "OUVIDOS", "ORELHA", "ORELHAS", "EAR", "EARS", "IAC", "IAM", "CAI"]),
        (.orbits, ["ORBITA", "ORBITAS", "ORBIT", "ORBITS"]),
        (.face, ["FACE", "FACIAL", "SEIOS", "PARANASAIS", "PARANASAL", "SINUS", "SINUSES", "MANDIBULA", "MAXILA", "ATM", "ATMS", "TMJ"]),
        (.neck, ["PESCOCO", "NECK", "LARINGE", "TIREOIDE"]),
        (.spine, ["COLUNA", "COLUNAS", "SPINE", "CSPINE", "TSPINE", "LSPINE", "SSPINE", "CERVICAL", "TORACICA", "DORSAL", "LOMBAR", "LUMBAR",
                  "THORACIC", "LOMBOSSACRA", "LOMBOSACRA", "LOMBO", "SACRO", "SACRA", "COCCIX", "MEDULA"]),
        (.brain, ["CRANIO", "ENCEFALO", "CEREBRO", "CEREBRAL", "CRANIOENCEFALICA", "CRANIOENCEFALICO", "BRAIN", "HEAD", "SKULL", "CABECA", "AVC", "STROKE"]),
    ]
    private static let examNouns: Set<String> = ["RM", "RNM", "MR", "MRI", "TC", "TAC", "CT", "RESSONANCIA", "TOMOGRAFIA"]
    private static let angioWords: Set<String> = ["MRA", "CTA", "MRV", "CTV", "ARM", "ATC", "VENOGRAFIA"]
    private static let boneWords: Set<String> = ["OSSO", "OSSOS", "BONE", "BONES"]
    private static let temporalWords: Set<String> = ["TEMPORAL", "TEMPORAIS"]

    /// As regiões ditas no nome de um exame ou de uma série, na ordem em que aparecem.
    static func found(in text: String) -> [StudyRegion] {
        // Separa os exames somados: "TC de crânio + angio-TC de crânio e pescoço".
        var marked = text.uppercased()
        for separator in ["+", "/", ",", ";"] { marked = marked.replacingOccurrences(of: separator, with: " E ") }
        let clauses = SeriesClassifier.tokens(SeriesClassifier.normalize(marked)).split(separator: "E").map(Array.init)
        var found: [StudyRegion] = []
        var inAngio = false
        for clause in clauses {
            let isAngio = clause.contains { $0.hasPrefix("ANGIO") || angioWords.contains($0) }
            // Depois de uma angio, só o nome de outro exame muda de assunto: o resto é o território dela.
            if isAngio { inAngio = true } else if clause.contains(where: examNouns.contains) { inAngio = false }
            let region: StudyRegion?
            if inAngio {
                region = isAngio ? .vessels : nil
            } else if clause.contains(where: temporalWords.contains), clause.contains(where: boneWords.contains) {
                region = .ears
            } else {
                region = words.first { entry in clause.contains(where: entry.words.contains) }?.region
            }
            if let region, !found.contains(region) { found.append(region) }
        }
        return found
    }

    /// A região escrita no cabeçalho (BodyPartExamined), que é uma palavra só, às vezes colada.
    static func bodyPart(_ text: String?) -> StudyRegion? {
        guard let text else { return nil }
        if let region = found(in: text).first { return region }
        let joined = SeriesClassifier.normalize(text).replacingOccurrences(of: " ", with: "")
        if joined.contains("SPINE") || joined.contains("COLUNA") { return .spine }
        return joined.contains("HEAD") || joined.contains("BRAIN") ? .brain : nil
    }

    /// As regiões de um exame.
    static func regions(study: String?, series: [SeriesInfo]) -> [StudyRegion] {
        let named = found(in: study ?? "")
        if !named.isEmpty { return named }
        var parts: [StudyRegion] = []
        for region in series.compactMap({ bodyPart($0.header?.bodyPart) }) where !parts.contains(region) { parts.append(region) }
        if !parts.isEmpty { return parts }
        for region in series.flatMap({ found(in: $0.description) }) where !parts.contains(region) { parts.append(region) }
        if !parts.isEmpty { return parts }
        let kinds = series.map(SeriesClassifier.classify)
        if kinds.contains(where: { [.flair, .dwi, .swi, .perfusion].contains($0) }) { return [.brain] }
        if kinds.contains(.stir), kinds.contains(.t2) { return [.spine] }
        return []
    }
}
