//  NeuroLaudo — a linha de técnica, que todo laudo tem, no formato das máscaras de cada clínica.
//  Sai do nome e do cabeçalho das séries: campo magnético, contraste e sequências.

import Foundation

enum Technique {
    enum Contrast: Equatable, Sendable {
        case without, after, beforeAndAfter
        /// O nome do exame e as séries se contradizem: fica a lacuna da máscara.
        case unknown
    }

    struct Facts: Equatable, Sendable {
        var isMR: Bool
        /// Em tesla, já arredondado para o valor comercial.
        var fieldT: Double?
        var contrast: Contrast
        /// O que conferir antes de assinar.
        var doubt: String? = nil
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
                + ". Contraste: " + (contrast == .without ? "Não utilizado." : contrast == .unknown ? "___." : "IV não iônico.")
        }

        private var contrastWords: String {
            switch contrast {
            case .unknown: return "___"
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
        return mr.count >= ct.count ? mrFacts(study, mr) : ctFacts(study, ct)
    }

    // MARK: contraste

    /// O que as séries dizem do contraste.
    private struct Evidence {
        /// O nome de uma série, ou o contraste registrado pelo aparelho, não deixa dúvida.
        var isSure = false
        /// O aparelho registrou só a via.
        var hasRoute = false
        /// Só um "PÓS" no nome de uma série.
        var hasAfter = false
        /// O que costuma ser feito com contraste, mas nem sempre.
        var hint: String?
    }

    /// O contraste do exame, juntando as séries e o nome dele. Quando se contradizem, quem lauda decide.
    private static func contrast(_ study: String?, _ found: Evidence, used: Contrast) -> (Contrast, doubt: String?) {
        let said = SeriesClassifier.contrast(inStudy: study)
        if found.isSure || ((found.hasRoute || found.hasAfter) && said != false) || (found.hint != nil && said == true) { return (used, nil) }
        let doubt: String
        if found.hasRoute {
            doubt = "o nome do exame diz que não houve, e o aparelho registrou injeção na veia"
        } else if found.hasAfter {
            doubt = "o nome do exame diz que não houve, e o de uma série diz que houve"
        } else if said == true {
            doubt = "o nome do exame diz que houve, e nenhuma série mostra isso"
        } else if let hint = found.hint {
            doubt = "há \(hint), e nada diz se houve injeção"
        } else {
            return (.without, nil)
        }
        return (.unknown, "Confira o contraste: \(doubt).")
    }

    // MARK: RM

    private static func mrFacts(_ study: String?, _ series: [SeriesInfo]) -> Facts {
        let kinds = Set(series.map(SeriesClassifier.classify))
        var found = Evidence()
        for one in series {
            let kind = SeriesClassifier.classify(one), mark = SeriesClassifier.contrastMark(one)
            // A subtração, a difusão e o T2* de depois do gadolínio contam tanto quanto o T1.
            if mark == .agent || (mark == .after && kind == .t1Contrast) || kind == .dynamic || isTimeResolved(one)
                || SeriesClassifier.injection(one.header) == .injected { found.isSure = true }
            if mark == .after { found.hasAfter = true }
            if SeriesClassifier.usesContrast(one) { found.hasRoute = true }
            if kind == .perfusion, !isSpinLabeled(one) { found.hint = "uma perfusão" }
        }
        // As máscaras de RM só têm "sem" e "antes e após".
        let (contrast, doubt) = contrast(study, found, used: .beforeAndAfter)
        var facts = Facts(isMR: true, fieldT: field(of: series), contrast: contrast, doubt: doubt)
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

    private static func words(_ s: SeriesInfo) -> [String] { SeriesClassifier.tokens(SeriesClassifier.normalize(s.description)) }

    /// A perfusão sem contraste (ASL), que só dá o mapa de fluxo.
    private static func isSpinLabeled(_ s: SeriesInfo) -> Bool { words(s).contains { $0.contains("ASL") || $0 == "CBF" || $0 == "RCBF" } }

    /// A angio que acompanha a passagem do gadolínio.
    private static func isTimeResolved(_ s: SeriesInfo) -> Bool { !Set(["TWIST", "TRICKS"]).isDisjoint(with: words(s)) }

    private static func angioSequences(_ series: [SeriesInfo]) -> [String] {
        var names: [String] = []
        for item in series {
            let words = words(item)
            let name: String
            if isTimeResolved(item) {
                name = "3D TWIST/TRICKS pós-gadolínio"
            } else if words.contains("TOF") {
                name = "3D TOF"
            } else if words.contains("PC") || words.contains("VENC") {
                name = "de contraste de fase (PC)"
            } else {
                let isAfter = SeriesClassifier.usesContrast(item) || SeriesClassifier.contrastMark(item) != nil
                name = isAfter ? "de angiorressonância pós-gadolínio" : "de angiorressonância"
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

    private static func ctFacts(_ study: String?, _ series: [SeriesInfo]) -> Facts {
        /// A série, pelo nome ou pelo contraste registrado, é de depois da injeção.
        func isSure(_ s: SeriesInfo) -> Bool {
            guard !SeriesClassifier.deniesContrast(SeriesClassifier.normalize(s.description)) else { return false }
            let byName = SeriesClassifier.classify(description: s.description, modality: s.modality), mark = SeriesClassifier.contrastMark(s)
            return mark == .agent || [.cta, .perfusion].contains(byName) || (byName == .ctContrast && mark == nil)
                || SeriesClassifier.injection(s.header) == .injected
        }
        func isEnhanced(_ s: SeriesInfo) -> Bool { isSure(s) || SeriesClassifier.usesContrast(s) || SeriesClassifier.contrastMark(s) == .after }
        var found = Evidence()
        // Não há angio-TC sem contraste.
        found.isSure = series.contains(where: isSure) || StudyRegion.found(in: study ?? "").contains(.vessels)
        found.hasRoute = series.contains(where: SeriesClassifier.usesContrast)
        found.hasAfter = series.contains { SeriesClassifier.contrastMark($0) == .after }
        // O MIP do pulmão é feito sem contraste; o do crânio e o do pescoço quase nunca.
        let hasBody = ([study ?? ""] + series.map(\.description)).contains { !StudyRegion.elsewhere(in: $0).isEmpty }
        if !hasBody, series.contains(where: { SeriesClassifier.classify($0) == .mip }) { found.hint = "um MIP" }
        // O filtro de osso, o MIP e as reformatações são da mesma aquisição: não contam como fase sem contraste.
        let phases = series.filter { ![.ctBone, .mip].contains(SeriesClassifier.classify($0)) && [.axial, nil].contains($0.plane) }
        let hasBoth = series.contains(where: isEnhanced) && phases.contains { !isEnhanced($0) }
        let (contrast, doubt) = contrast(study, found, used: hasBoth ? .beforeAndAfter : .after)
        var facts = Facts(isMR: false, fieldT: nil, contrast: contrast, doubt: doubt)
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
}

/// O nome de um exame por extenso, para a linha de exames anteriores.
enum ExamName {
    static func text(description: String?, modalities: [String]) -> String {
        let codes = Set(modalities.map { $0.uppercased() })
        let isMR = codes.contains("MR")
        guard isMR || codes.contains("CT") else { return "Exame" }
        let description = description ?? ""
        // «Crânio ou sela túrcica ou órbitas» é o nome da tabela, e não o que foi feito: vale a primeira parte.
        let found = StudyRegion.found(in: description), regions = StudyRegion.offersOptions(description) ? Array(found.prefix(1)) : found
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

    private static func place(_ region: StudyRegion, isMR: Bool, description: String) -> String? {
        let words = Set(SeriesClassifier.tokens(SeriesClassifier.normalize(description)))
        switch region {
        case .brain: return isMR ? "do encéfalo" : "do crânio"
        case .sella: return "da sela túrcica"
        case .orbits: return "das órbitas"
        case .face: return words.contains("SEIOS") && !StudyRegion.offersOptions(description) ? "dos seios da face" : "da face"
        case .ears: return isMR ? "dos ouvidos" : "dos ossos temporais"
        case .neck: return "do pescoço"
        case .spine:
            guard !StudyRegion.offersOptions(description) else { return "da coluna" }
            var levels: [String] = []
            let said = StudyPart.spineLevels(in: StudyRegion.words(description))
            if said.contains(0) { levels.append("cervical") }
            if said.contains(1) { levels.append("torácica") }
            if said.contains(2) { levels.append(said.contains(3) ? "lombossacra" : "lombar") }
            if levels == ["cervical"], words.contains("CRANIOCERVICAL") { return "da transição craniocervical" }
            return "da coluna" + (levels.isEmpty ? "" : " " + Technique.joined(levels))
        case .vessels: return nil
        }
    }
}
