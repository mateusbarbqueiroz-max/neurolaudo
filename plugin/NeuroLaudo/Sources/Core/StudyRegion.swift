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
        (.ears, ["MASTOIDE", "MASTOIDES", "MASTOID", "OUVIDO", "OUVIDOS", "ORELHA", "ORELHAS", "EAR", "EARS", "IAC", "IACS", "IAM", "IAMS", "CAI",
                 "AUDITIVO", "AUDITIVOS"]),
        (.orbits, ["ORBITA", "ORBITAS", "ORBIT", "ORBITS"]),
        (.face, ["FACE", "FACIAL", "SEIOS", "PARANASAIS", "PARANASAL", "SINUS", "SINUSES", "MANDIBULA", "MAXILA", "ATM", "ATMS", "TMJ",
                 "TEMPOROMANDIBULAR", "TEMPOROMANDIBULARES", "DENTAL", "DENTASCAN"]),
        (.neck, ["PESCOCO", "NECK", "HEADNECK", "LARINGE", "TIREOIDE"]),
        (.spine, ["COLUNA", "COLUNAS", "SPINE", "CSPINE", "TSPINE", "LSPINE", "SSPINE", "CERVICAL", "TORACICA", "DORSAL", "LOMBAR", "LUMBAR",
                  "THORACIC", "LOMBOSSACRA", "LOMBOSACRA", "LOMBOSSACRO", "LOMBOSACRO", "TORACOLOMBAR", "DORSOLOMBAR", "LOMBO", "SACRO", "SACRA", "COCCIX",
                  "MEDULA", "SPINAL",
                  "CRANIOCERVICAL", "CRANIOVERTEBRAL"]),
        (.brain, ["CRANIO", "CRANIANA", "ENCEFALO", "CEREBRO", "CEREBRAL", "CRANIOENCEFALICA", "CRANIOENCEFALICO", "BRAIN", "HEAD", "SKULL", "CABECA", "AVC", "STROKE",
                  "ESPECTROSCOPIA", "TRATOGRAFIA", "LIQUORICO", "CORTICAL"]),
    ]
    private static let examNouns: Set<String> = ["RM", "RNM", "MR", "MRI", "TC", "TAC", "CT", "RESSONANCIA", "TOMOGRAFIA"]
    private static let angioWords: Set<String> = ["MRA", "CTA", "MRV", "CTV", "ARM", "ATC", "VENOGRAFIA"]
    private static let boneWords: Set<String> = ["OSSO", "OSSOS", "BONE", "BONES"]
    private static let temporalWords: Set<String> = ["TEMPORAL", "TEMPORAIS"]
    private static let spineNouns: Set<String> = ["COLUNA", "COLUNAS", "SPINE", "CSPINE", "TSPINE", "LSPINE", "SSPINE", "MEDULA", "SPINAL"]
    /// O PET-CT vai da base do crânio à coxa.
    private static let thighStems = ["THIGH", "MIDTHIGH", "COXA"]

    /// O resto do corpo, pelo começo da palavra ou, nas curtas, pela palavra inteira: «PE» não é perfusão.
    private static let bodyStems = ["TORAX", "THORAX", "CHEST", "PULM", "LUNG", "HEART", "MEDIASTIN", "ESTERN", "COSTEL", "ABDOM", "PELV", "BACIA", "FIGADO",
                                    "HEPAT", "LIVER", "BILIAR", "COLANGIO", "PANCREA", "RENA", "KIDNEY", "URO", "URIN", "ADRENA", "SUPRARRENA", "ENTERO",
                                    "INTESTIN", "PROSTAT", "UTERO", "OVARI", "ESCROT", "BEXIGA", "FETAL", "MAMA", "BREAST", "CORACAO", "CARDIAC", "CORONARI",
                                    "AORTA", "MEMBRO", "EXTREMI", "JOELHO", "KNEE", "OMBRO", "SHOULDER", "COTOVELO", "ELBOW", "PUNHO", "WRIST", "TORNOZELO",
                                    "ANKLE", "PERNA", "COXA", "FEMUR", "TIBIA", "THIGH", "BRACO", "ANTEBRACO", "UMERO", "ESCAPUL", "CLAVICUL", "SACROILIAC", "CALCAN",
                                    "PLEXO", "PAREDE", "ARTICULA"]
    private static let bodyWords: Set<String> = ["PE", "PES", "MAO", "MAOS", "QUADRIL", "QUADRIS", "HIP", "HIPS", "RIM", "RINS", "RETO", "ANAL", "PERIANAL",
                                                 "DEDO", "DEDOS", "FOOT", "HAND", "LEG", "TEP", "ABD"]

    /// As abreviações dos nomes de exames de coluna nas listas de trabalho.
    private static let spineShort = ["CERV": "CERVICAL", "TORAC": "TORACICA", "DORS": "DORSAL", "LOMB": "LOMBAR"]
    /// As que só valem depois da palavra «coluna»: sozinhas, podem ser outra coisa.
    private static let spineShortAfterNoun = ["TOR": "TORACICA", "LS": "LOMBOSSACRA"]

    /// As palavras do nome de um exame, com as abreviações da coluna por extenso: «RM COL CERV» é «RM COLUNA CERVICAL».
    static func words(_ text: String) -> [String] {
        var words = SeriesClassifier.tokens(SeriesClassifier.normalize(text)).map { spineShort[$0] ?? $0 }
        // «Col» também é cor, colo do útero e colo do fêmur: só é coluna ao lado de uma parte dela.
        let saysPart = !StudyPart.spineLevels(in: words).isEmpty || words.contains("TOTAL") || !words.allSatisfy { spineShortAfterNoun[$0] == nil }
        if saysPart { words = words.map { $0 == "COL" ? "COLUNA" : $0 } }
        guard !spineNouns.isDisjoint(with: words) else { return words }
        if let hyphen = words.indices.dropLast().first(where: { words[$0] == "L" && words[$0 + 1] == "S" }) {
            words.replaceSubrange(hyphen...(hyphen + 1), with: ["LS"])
        }
        return words.map { spineShortAfterNoun[$0] ?? $0 }
    }

    private static func body(in words: [String]) -> Set<String> {
        bodyWords.intersection(words).union(bodyStems.filter { stem in words.contains { $0.hasPrefix(stem) } })
    }

    /// As partes do corpo fora da neuro que um texto diz.
    static func elsewhere(in text: String) -> Set<String> { body(in: SeriesClassifier.tokens(SeriesClassifier.normalize(text))) }

    /// Se dois exames, pelo nome, podem ser da mesma parte do corpo. Um nome que não diz a parte não decide nada.
    static func canMatch(_ one: String, _ other: String) -> Bool {
        let mine = Set(found(in: one)), others = Set(found(in: other))
        guard mine.isEmpty || others.isEmpty else { return mine.intersection(others).contains { StudyPart.canMatch(one, other, in: $0) } }
        // Um dos dois não é de neuro: tórax só com tórax, e nunca com encéfalo.
        let body = mine.isEmpty ? elsewhere(in: one) : [], otherBody = others.isEmpty ? elsewhere(in: other) : []
        return (body.isEmpty && otherBody.isEmpty) || !body.isDisjoint(with: otherBody)
    }

    /// As regiões ditas no nome de um exame ou de uma série, na ordem em que aparecem.
    static func found(in text: String) -> [StudyRegion] {
        // Separa os exames somados: "TC de crânio + angio-TC de crânio e pescoço". A tabela TUSS diz o que o exame não inclui.
        var marked = apart(text).uppercased().replacingOccurrences(of: "N[ÃA]O INCLUI[^)]*", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "NEURO[ -]?EIXO", with: "ENCEFALO E COLUNA", options: .regularExpression)
            .replacingOccurrences(of: "FOSSA POSTERIOR", with: "ENCEFALO")
        for separator in ["+", "/", ",", ";", " OU "] { marked = marked.replacingOccurrences(of: separator, with: " E ") }
        let clauses = words(marked).split(separator: "E").map(Array.init)
        var found: [StudyRegion] = []
        var inAngio = false
        for clause in clauses {
            let isAngio = clause.contains { $0.hasPrefix("ANGIO") || angioWords.contains($0) }
            // Depois de uma angio, só o nome de outro exame muda de assunto: o resto é o território dela.
            if isAngio { inAngio = true } else if clause.contains(where: examNouns.contains) { inAngio = false }
            let region: StudyRegion?
            if inAngio {
                // «E pescoço» é da mesma angio. Aorta, tórax e membros não são de neuro.
                region = (isAngio && body(in: clause).isEmpty) || StudyPart.isHeadOrNeck(clause) ? .vessels : nil
            } else if clause.contains(where: temporalWords.contains), clause.contains(where: boneWords.contains) {
                region = .ears
            } else if let known = words.first(where: { entry in clause.contains(where: entry.words.contains) })?.region {
                let saysSpine = clause.contains(where: spineNouns.contains)
                switch known {
                // «Parede torácica» e «aorta torácica» não são de coluna.
                case .spine: region = !saysSpine && !body(in: clause).isEmpty ? nil : known
                // «Neck spine» é a coluna cervical.
                case .neck: region = clause.contains("SPINE") ? .spine : known
                case .brain: region = clause.contains { word in thighStems.contains(where: word.hasPrefix) } ? nil : known
                default: region = known
                }
            } else if clause.contains(where: { $0.hasSuffix("SPINE") }) {
                // Escrito junto: "LUMBARSPINE", "LSSPINE".
                region = .spine
            } else {
                region = nil
            }
            if let region, !found.contains(region) { found.append(region) }
        }
        return found
    }

    /// "BrainTumor" e "RoutineHead" são duas palavras.
    private static func apart(_ text: String) -> String {
        var out = "", last: Character?
        for letter in text {
            if let last, last.isLowercase, letter.isUppercase { out.append(" ") }
            out.append(letter)
            last = letter
        }
        return out
    }

    /// A região que a própria série diz mostrar, pelo nome ou, sem ele, pelo cabeçalho.
    static func said(by series: SeriesInfo) -> StudyRegion? { found(in: series.description).first ?? bodyPart(series.header?.bodyPart) }

    /// A região escrita no cabeçalho (BodyPartExamined), que é uma palavra só, às vezes colada.
    static func bodyPart(_ text: String?) -> StudyRegion? {
        guard let text else { return nil }
        if let region = found(in: text).first { return region }
        let joined = SeriesClassifier.normalize(text).replacingOccurrences(of: " ", with: "")
        if joined.contains("SPINE") || joined.contains("COLUNA") { return .spine }
        return joined.contains("HEAD") || joined.contains("BRAIN") ? .brain : nil
    }

    /// A tabela TUSS dá o mesmo nome a vários exames: «Coluna cervical ou dorsal ou lombar», «Crânio ou sela túrcica ou órbitas».
    static func offersOptions(_ name: String) -> Bool { SeriesClassifier.tokens(SeriesClassifier.normalize(name)).contains("OU") }

    /// Com um nome que só lista opções, quem diz o que foi feito são as séries, pelo nome ou, sem ele, pela parte do corpo do
    /// cabeçalho. Devolve o nome do que foi feito, ou o mesmo de antes, se elas não dizem.
    static func precise(_ name: String?, series: [SeriesInfo]) -> String? {
        guard let name, offersOptions(name) else { return name }
        let options = found(in: name), images = series.filter { SeriesClassifier.classify($0) != .localizer }
        for texts in [images.map(\.description), images.compactMap { $0.header?.bodyPart }] {
            if options == [.spine] {
                if let levels = StudyPart.levels(in: texts) { return "COLUNA " + levels }
            } else {
                let said = options.filter { option in texts.contains { found(in: $0).contains(option) || bodyPart($0) == option } }
                if options.count > 1, !said.isEmpty { return said.map(\.examName).joined(separator: " E ") }
            }
        }
        return name
    }

    /// O nome da região no nome de um exame.
    private var examName: String {
        switch self {
        case .brain: return "CRANIO"
        case .sella: return "SELA TURCICA"
        case .orbits: return "ORBITAS"
        case .face: return "FACE"
        case .ears: return "MASTOIDES"
        case .neck: return "PESCOCO"
        case .spine: return "COLUNA"
        case .vessels: return "ANGIO"
        }
    }

    /// As regiões de um exame.
    static func regions(study: String?, series: [SeriesInfo]) -> [StudyRegion] {
        let study = precise(study, series: series) ?? "", named = found(in: study)
        // Sem pista nas séries, vale a primeira opção.
        if !named.isEmpty { return offersOptions(study) ? Array(named.prefix(1)) : named }
        if !elsewhere(in: study).isEmpty { return [] }
        var parts: [StudyRegion] = []
        for region in series.compactMap({ bodyPart($0.header?.bodyPart) }) where !parts.contains(region) { parts.append(region) }
        if !parts.isEmpty { return parts }
        for region in series.flatMap({ found(in: $0.description) }) where !parts.contains(region) { parts.append(region) }
        if !parts.isEmpty { return parts }
        let kinds = series.map(SeriesClassifier.classify)
        if kinds.contains(where: { [.flair, .swi, .perfusion].contains($0) }) { return [.brain] }
        // Difusão, STIR e T2 também existem no abdome e no joelho.
        guard elsewhere(in: series.compactMap { $0.header?.bodyPart }.joined(separator: " ")).isEmpty else { return [] }
        if kinds.contains(.dwi) { return [.brain] }
        if kinds.contains(.stir), kinds.contains(.t2) { return [.spine] }
        return []
    }
}

/// Dentro de uma região, a parte que o nome do exame diz: os níveis da coluna e, na angio, crânio ou pescoço, artérias ou veias.
/// Cervical e lombar são da mesma região, com o mesmo protocolo, mas uma não serve para comparar com a outra.
enum StudyPart {
    private static let levels = [["CERVIC", "CSPINE", "CTSPINE"], ["TORAC", "THORAC", "DORSA", "DORSO", "TSPINE", "TLSPINE"],
                                 ["LOMB", "LUMB", "LSPINE", "LSSPINE"], ["SACR", "COCC", "SSPINE"]]
    private static let territories = [["INTRACRANI", "CRANIO", "CEREBR", "ENCEF", "CABECA", "HEAD", "BRAIN", "WILLIS", "POLIGONO"],
                                      ["CERVIC", "PESCOCO", "NECK", "CAROTID", "VERTEBRA", "EXTRACRANI", "AORTICOS"]]
    private static let phases = [["ARTERI", "CAROTID", "VERTEBRA", "WILLIS", "POLIGONO", "AORTICOS"], ["VENOS", "VENOG", "MRV", "CTV"]]

    /// Falso se os dois nomes dizem partes diferentes de `region`. Um nome que não diz a parte vale para todas.
    static func canMatch(_ one: String, _ other: String, in region: StudyRegion) -> Bool {
        let mine = StudyRegion.words(one), others = StudyRegion.words(other)
        func meets(_ groups: [[String]], unsaid: Set<Int>) -> Bool {
            let first = parts(mine, groups), second = parts(others, groups)
            return !(first.isEmpty ? unsaid : first).isDisjoint(with: second.isEmpty ? unsaid : second)
        }
        switch region {
        case .spine: return meets(levels, unsaid: Set(levels.indices))
        // Sem dizer a fase, a angio é arterial.
        case .vessels: return meets(territories, unsaid: Set(territories.indices)) && meets(phases, unsaid: [0])
        default: return true
        }
    }

    /// As partes da coluna que as palavras dizem: 0, cervical; 1, torácica; 2, lombar; 3, sacra.
    static func spineLevels(in words: [String]) -> Set<Int> { parts(words, levels) }

    /// Os níveis da coluna ditos em vários textos, como no nome de um exame: "CERVICAL E TORACICA"; `nil` se nenhum diz.
    static func levels(in texts: [String]) -> String? {
        let said = texts.reduce(into: Set<Int>()) { $0.formUnion(spineLevels(in: StudyRegion.words($1))) }
        var names = [(0, "CERVICAL"), (1, "TORACICA")].filter { said.contains($0.0) }.map(\.1)
        if said.contains(2) { names.append(said.contains(3) ? "LOMBOSSACRA" : "LOMBAR") } else if said.contains(3) { names.append("SACRA") }
        return names.isEmpty ? nil : names.joined(separator: " E ")
    }

    /// O disco por onde se começa a contar em uma série: pelo nome dela ou, se ele não diz a parte da coluna, pelo do exame.
    static func firstDisc(series: String, exam: String) -> DiscLevel {
        for text in [series, exam] {
            let said = spineLevels(in: StudyRegion.words(text))
            if said.contains(0) { return .c2c3 }
            if said.contains(2) || said.contains(3) { return .l5s1 }
            if said.contains(1) { return .t12l1 }
            // No pescoço e no crânio, só a cervical alta aparece.
            if StudyRegion.found(in: text).contains(where: { $0 != .spine }) { return .c2c3 }
        }
        return .l5s1
    }

    static func isHeadOrNeck(_ words: [String]) -> Bool { !parts(words, territories).isEmpty }

    private static func parts(_ words: [String], _ groups: [[String]]) -> Set<Int> {
        Set(groups.indices.filter { index in words.contains { word in groups[index].contains(where: word.contains) } })
    }
}
