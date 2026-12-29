//  NeuroLaudo — a linha de técnica, que todo laudo tem, no formato das máscaras de cada clínica.
//  Sai do nome e do cabeçalho das séries: campo magnético, contraste e sequências.

import Foundation

enum Technique {
    enum Contrast: Equatable, Sendable { case without, after, beforeAndAfter }

    struct Facts: Equatable, Sendable {
        var isMR: Bool
        /// Em tesla, já arredondado para o valor comercial.
        var fieldT: Double?
        var contrast: Contrast
        /// Sequências do exame, na ordem das máscaras.
        var sequences: [String] = []
        var hasDynamic = false
        /// Sequências de angio-RM, com o artigo do contraste ("3D TWIST/TRICKS pós-gadolínio").
        var angioSequences: [String] = []
        /// Há angio-TC ou só angio (reconstruções 3D).
        var hasAngio = false
        var hasPerfusion = false

        var styled: [ClinicStyle: String] {
            isMR ? [.dfStar: dfStarMR, .sabin: sabinMR] : [.dfStar: dfStarCT, .sabin: sabinCT]
        }

        private var dfStarMR: String {
            let field = fieldT.map { Fmt.number($0, decimals: $0 < 1 ? 2 : 1) } ?? "___"
            return "Aquisição em aparelho de ressonância de \(field) T, \(contrastWords) injeção intravenosa de meio de contraste paramagnético."
        }

        private var sabinMR: String {
            var parts: [String] = []
            if !sequences.isEmpty {
                parts.append("Sequências multiplanares ponderadas em " + joined(sequences) + (hasDynamic ? " com sequência dinâmica." : "."))
            }
            if !angioSequences.isEmpty {
                parts.append("\(angioSequences.count > 1 ? "Sequências" : "Sequência") \(joined(angioSequences)) "
                    + "com reconstruções multiplanares e tridimensionais.")
            }
            return "Técnica: " + parts.joined(separator: " ")
        }

        private var dfStarCT: String {
            "Aquisição volumétrica em tomógrafo multidetectores, \(contrastWords) injeção intravenosa de meio de contraste iodado não-iônico."
        }

        private var sabinCT: String {
            "Técnica: Aquisição volumétrica em equipamento de múltiplos detectores, com reconstruções \(hasAngio ? "3D e " : "")multiplanares"
                + (hasPerfusion ? " e mapas de perfusão CBF, CBV, MTT e TTD" : "")
                + ". Contraste: " + (contrast == .without ? "Não utilizado." : "IV não iônico.")
        }

        private var contrastWords: String {
            switch contrast {
            case .without: return "sem"
            case .after: return "após"
            case .beforeAndAfter: return "antes e após"
            }
        }
    }

    /// "T1, T2 e FLAIR".
    static func joined(_ items: [String]) -> String {
        guard items.count > 1, let last = items.last else { return items.first ?? "" }
        return items.dropLast().joined(separator: ", ") + " e " + last
    }

    /// O que dizer da técnica de um exame; `nil` se não é RM nem TC.
    static func facts(study: String?, series: [SeriesInfo]) -> Facts? {
        let images = series.filter { $0.imageCount > 0 && SeriesClassifier.classify($0) != .localizer }
        let mr = images.filter { $0.modality.uppercased() == "MR" }
        let ct = images.filter { $0.modality.uppercased() == "CT" && !isScreen($0) }
        if mr.isEmpty, ct.isEmpty { return nil }
        return mr.count >= ct.count ? mrFacts(mr) : ctFacts(ct)
    }

    // MARK: RM

    private static func mrFacts(_ series: [SeriesInfo]) -> Facts {
        let kinds = Set(series.map(SeriesClassifier.classify))
        let isEnhanced = series.contains { [.t1Contrast, .dynamic].contains(SeriesClassifier.classify($0)) || agent($0) }
        // As máscaras de RM só têm "sem" e "antes e após".
        var facts = Facts(isMR: true, fieldT: field(of: series), contrast: isEnhanced ? .beforeAndAfter : .without)
        let order: [(kinds: Set<SequenceKind>, name: String)] = [
            ([.t1], "T1"), ([.t2, .cisternography], "T2"), ([.flair], "FLAIR"), ([.stir], "T2-FS/STIR"),
            ([.dwi, .adc], "difusão"), ([.swi], "SWI"), ([.t2Star], "T2*"), ([.t1Contrast, .dynamic], "T1 pós-gadolínio"),
        ]
        facts.sequences = order.filter { !$0.kinds.isDisjoint(with: kinds) }.map(\.name)
        facts.hasDynamic = kinds.contains(.dynamic)
        facts.angioSequences = angioSequences(series.filter { SeriesClassifier.classify($0) == .mra })
        facts.hasAngio = !facts.angioSequences.isEmpty
        return facts
    }

    private static func angioSequences(_ series: [SeriesInfo]) -> [String] {
        var names: [String] = []
        for item in series {
            let words = SeriesClassifier.tokens(SeriesClassifier.normalize(item.description))
            let name: String
            if words.contains("TWIST") || words.contains("TRICKS") {
                name = "3D TWIST/TRICKS pós-gadolínio"
            } else if words.contains("TOF") {
                name = "3D TOF"
            } else if words.contains("PC") || words.contains("VENC") {
                name = "de contraste de fase (PC)"
            } else {
                name = agent(item) ? "de angiorressonância pós-gadolínio" : "de angiorressonância"
            }
            if !names.contains(name) { names.append(name) }
        }
        // A TOF, sem contraste, vem antes.
        return names.sorted { $0 == "3D TOF" && $1 != "3D TOF" }
    }

    /// O campo mais comum entre as séries, no valor comercial mais próximo.
    private static func field(of series: [SeriesInfo]) -> Double? {
        let values = series.compactMap { $0.header?.magneticFieldT }.filter { $0 > 0 }.map { $0 > 100 ? $0 / 10_000 : $0 }
        guard let common = Dictionary(grouping: values, by: { $0 }).max(by: { $0.value.count < $1.value.count })?.key else { return nil }
        let commercial = [0.2, 0.3, 0.35, 0.4, 0.5, 0.55, 0.7, 1.0, 1.2, 1.5, 3.0, 7.0]
        let nearest = commercial.min { abs($0 - common) < abs($1 - common) }!
        return abs(nearest - common) <= 0.08 * nearest ? nearest : common
    }

    // MARK: TC

    private static func ctFacts(_ series: [SeriesInfo]) -> Facts {
        func isEnhanced(_ s: SeriesInfo) -> Bool {
            let words = SeriesClassifier.tokens(SeriesClassifier.normalize(s.description))
            if words.contains("SEM") || words.contains("WITHOUT") || words.contains("WO") { return false }
            return [.cta, .ctContrast, .mip, .perfusion].contains(SeriesClassifier.classify(s)) || agent(s)
        }
        // Osso não conta como fase sem contraste: é a mesma aquisição, com outro filtro.
        let phases = series.filter { SeriesClassifier.classify($0) != .ctBone }
        let enhanced = series.contains(where: isEnhanced)
        let plain = phases.contains { !isEnhanced($0) }
        var facts = Facts(isMR: false, fieldT: nil, contrast: enhanced ? (plain ? .beforeAndAfter : .after) : .without)
        let kinds = Set(series.map(SeriesClassifier.classify))
        facts.hasAngio = kinds.contains(.cta) || kinds.contains(.mip)
        facts.hasPerfusion = kinds.contains(.perfusion)
        return facts
    }

    /// Tela de dose ou de protocolo, que não é uma fase do exame.
    private static func isScreen(_ s: SeriesInfo) -> Bool {
        let text = SeriesClassifier.normalize(s.description)
        return ["DOSE", "PROTOCOL", "SCREEN"].contains(where: text.contains)
    }

    private static func agent(_ s: SeriesInfo) -> Bool { s.header.map(SeriesClassifier.usesContrast) ?? false }
}

/// O nome de um exame por extenso, para a linha de exames anteriores.
enum ExamName {
    static func text(description: String?, modalities: [String]) -> String {
        let codes = Set(modalities.map { $0.uppercased() })
        let isMR = codes.contains("MR")
        guard isMR || codes.contains("CT") else { return "Exame" }
        let description = description ?? ""
        // «Crânio ou sela túrcica ou órbitas» é o nome da tabela, e não o que foi feito: vale a primeira parte.
        let found = StudyRegion.found(in: description), regions = isAlternative(description) ? Array(found.prefix(1)) : found
        let places = regions.compactMap { place($0, isMR: isMR, description: description) }
        let plain = isMR ? "Ressonância magnética" : "Tomografia computadorizada"
        guard regions.contains(.vessels) else {
            return places.isEmpty ? plain : plain + " " + Technique.joined(places)
        }
        let words = Set(SeriesClassifier.tokens(SeriesClassifier.normalize(description)))
        let arterial = words.contains("ARTERIAL"), venous = words.contains("VENOSA")
        let phase = arterial == venous ? "" : (arterial ? " arterial" : " venosa")
        let angio = (isMR ? "Angiorressonância magnética" : "Angiotomografia computadorizada") + phase
        guard !places.isEmpty else { return angio }
        return plain + " " + Technique.joined(places) + " e " + angio.prefix(1).lowercased() + angio.dropFirst()
    }

    private static func isAlternative(_ description: String) -> Bool {
        SeriesClassifier.tokens(SeriesClassifier.normalize(description)).contains("OU")
    }

    private static func place(_ region: StudyRegion, isMR: Bool, description: String) -> String? {
        let words = Set(SeriesClassifier.tokens(SeriesClassifier.normalize(description)))
        switch region {
        case .brain: return isMR ? "do encéfalo" : "do crânio"
        case .sella: return "da sela túrcica"
        case .orbits: return "das órbitas"
        case .face: return words.contains("SEIOS") ? "dos seios da face" : "da face"
        case .ears: return isMR ? "dos ouvidos" : "dos ossos temporais"
        case .neck: return "do pescoço"
        case .spine:
            guard !isAlternative(description) else { return "da coluna" }
            var levels: [String] = []
            if words.contains("CERVICAL") { levels.append("cervical") }
            if words.contains("TORACICA") || words.contains("DORSAL") { levels.append("torácica") }
            if !words.isDisjoint(with: ["LOMBOSSACRA", "LOMBOSACRA", "LOMBO"]) {
                levels.append("lombossacra")
            } else if words.contains("LOMBAR") {
                levels.append("lombar")
            }
            return "da coluna" + (levels.isEmpty ? "" : " " + Technique.joined(levels))
        case .vessels: return nil
        }
    }
}
