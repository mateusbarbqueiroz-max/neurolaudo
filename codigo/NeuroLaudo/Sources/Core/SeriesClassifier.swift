//  NeuroLaudo — reconhece o tipo de cada série pelo nome (descrição da série).
//  Os nomes variam por fabricante e por hospital; as regras abaixo cobrem os
//  mais comuns e devem ser ajustadas com os nomes reais do serviço.

import Foundation

enum SequenceKind: String, CaseIterable, Sendable {
    case flair, t2, stir, cisternography, dwi, adc, swi, t2Star, t1, t1Contrast, mra, perfusion
    /// T1 dinâmico depois do contraste (hipófise).
    case dynamic
    /// TC sem contraste (parênquima ou partes moles), com contraste, osso e angio-TC.
    case ctBrain, ctContrast, ctBone, cta
    /// Projeção (MIP) de uma angio-RM ou angio-TC.
    case mip
    case localizer, other

    var label: String {
        switch self {
        case .flair: return "FLAIR"
        case .t2: return "T2"
        case .stir: return "STIR ou T2 com supressão de gordura"
        case .cisternography: return "T2 3D de alta resolução (CISS, FIESTA)"
        case .dwi: return "difusão"
        case .adc: return "ADC"
        case .swi: return "SWI"
        case .t2Star: return "T2*"
        case .t1: return "T1"
        case .t1Contrast: return "T1 pós-contraste"
        case .mra: return "angio-RM"
        case .perfusion: return "perfusão"
        case .ctBrain: return "TC parênquima"
        case .ctContrast: return "TC com contraste"
        case .ctBone: return "TC osso"
        case .dynamic: return "T1 dinâmico"
        case .cta: return "angio-TC"
        case .mip: return "MIP"
        case .localizer: return "localizador"
        case .other: return "outra"
        }
    }
}

struct SeriesInfo: Equatable, Sendable {
    var uid: String
    var description: String
    var modality: String
    var imageCount: Int
    var seriesNumber: Int?
    /// O cabeçalho de uma imagem da série, se deu para ler.
    var header: DicomHeader? = nil
    /// A faixa do corpo que a série cobre, em mm, nas coordenadas do exame (para cima é a cabeça).
    var coverage: ClosedRange<Double>? = nil

    /// O plano da série: o do cabeçalho ou, sem ele, o do nome.
    var plane: ImagePlane? { header?.plane ?? SeriesClassifier.plane(description) }
}

enum SeriesClassifier {
    /// Maiúsculas, sem acentos, com separadores trocados por espaço. Mantém `+` e `*`.
    static func normalize(_ text: String) -> String {
        let accents: [Character: Character] = [
            "Á": "A", "À": "A", "Â": "A", "Ã": "A", "Ä": "A", "É": "E", "Ê": "E", "È": "E", "Í": "I", "Ì": "I",
            "Ó": "O", "Ô": "O", "Õ": "O", "Ò": "O", "Ú": "U", "Ü": "U", "Ç": "C",
        ]
        var out = ""
        for ch in text.uppercased() {
            let c = accents[ch] ?? ch
            if c.isLetter || c.isNumber || c == "+" || c == "*" {
                out.append(c)
            } else {
                out.append(" ")
            }
        }
        return out.split(separator: " ").joined(separator: " ")
    }

    static func tokens(_ normalized: String) -> [String] {
        normalized.split(separator: " ").map(String.init)
    }

    private static func hasToken(_ tokens: [String], _ candidates: [String]) -> Bool {
        tokens.contains { candidates.contains($0) }
    }

    private static func contains(_ text: String, _ needles: [String]) -> Bool {
        needles.contains { text.contains($0) }
    }

    /// Uma destas palavras logo antes de uma daquelas: "FAT SAT", "S CONTRASTE".
    private static func hasPair(_ tokens: [String], _ first: Set<String>, _ second: Set<String>) -> Bool {
        zip(tokens, tokens.dropFirst()).contains { first.contains($0) && second.contains($1) }
    }

    // MARK: palavras coladas

    private static let planeWords: [String] = ["AXIAL", "CORONAL", "SAGITTAL", "SAGITAL", "AX", "COR", "SAG", "TRA"]
    /// O que os aparelhos e os técnicos escrevem colado ao plano ou a "T1" e "T2".
    private static let gluedWords: Set<String> = [
        "FS", "FSAT", "FATSAT", "PRE", "POS", "POST", "PROP", "WATER", "IP", "OP", "TSE", "FSE", "SE", "GD", "GAD", "POSGD", "POSTGD", "FLAIR", "STIR",
        "TIRM", "SPACE", "CUBE", "VISTA", "BLADE", "MPRAGE", "BRAVO", "VIBE", "LAVA", "SPGR", "FSPGR", "FSEIR", "GRE", "FFE", "DIXON", "MDIXON", "STAR",
        "DWI", "ADC", "SWI", "SWAN", "PD", "DP", "TOF", "CISS", "FIESTA", "3D", "2D", "SUBTRACTED",
    ]
    private static let plusMarks: Set<String> = ["+C", "+GD", "+GAD", "+GADO", "+CE", "+CONTRASTE", "+CONTRAST"]

    /// As palavras do nome, separadas: "AXT1POST" é "AX T1 POST", "T1+C" é "T1 +C". O «s» que a Philips põe na frente ("sT2W_TSE", "sPost")
    /// não diz nada.
    static func words(_ normalized: String) -> [String] { tokens(normalized).flatMap(split) }

    private static func split(_ word: String) -> [String] {
        if word.hasPrefix("C+"), word.count > 2 { return ["C+"] + split(String(word.dropFirst(2))) }
        if let plus = word.firstIndex(of: "+"), plus > word.startIndex, plusMarks.contains(String(word[plus...])) {
            return split(String(word[..<plus])) + [String(word[plus...])]
        }
        if gluedWords.contains(word) || planeWords.contains(word) { return [word] }
        for prefix in ["SS", "S"] where word.hasPrefix(prefix) {
            let rest = String(word.dropFirst(prefix.count))
            if gluedWords.contains(rest) || planeWords.contains(rest) { return [rest] }
            if let parts = weighted(rest) { return parts }
        }
        if let parts = weighted(word) { return parts }
        for plane in planeWords where word.hasPrefix(plane) {
            let rest = String(word.dropFirst(plane.count))
            if gluedWords.contains(rest) { return [plane, rest] }
            if let parts = weighted(rest) { return [plane] + parts }
        }
        return [word]
    }

    /// "T2FS", "T1WPOST", "T2*": a ponderação e o que vem colado depois dela. `nil` se a palavra é outra coisa, como "T12".
    private static func weighted(_ word: String) -> [String]? {
        guard word.hasPrefix("T1") || word.hasPrefix("T2") else { return nil }
        let name = String(word.prefix(2)), rest = String(word.dropFirst(2))
        if ["", "W", "WI", "*"].contains(rest) { return [word] }
        for unit in ["", "WI", "W", "*"] where rest.hasPrefix(unit) {
            let tail = String(rest.dropFirst(unit.count))
            if gluedWords.contains(tail) || planeWords.contains(tail) { return [name + unit, tail] }
            // "T1POST2".
            let word = String(tail.prefix { !$0.isNumber })
            if gluedWords.contains(word), tail.dropFirst(word.count).allSatisfy(\.isNumber) { return [name + unit, word] }
            if let plane = planeWords.first(where: tail.hasPrefix), gluedWords.contains(String(tail.dropFirst(plane.count))) {
                return [name + unit, plane, String(tail.dropFirst(plane.count))]
            }
        }
        return nil
    }

    /// As palavras sem as vértebras que se confundem com a ponderação: em "AX T2 C2-T1", o T1 é a primeira torácica.
    private static func withoutVertebrae(_ t: [String]) -> [String] {
        func weight(_ word: String) -> String? { ["T1W", "T1WI", "T2W", "T2WI", "T2*"].contains(word) ? String(word.prefix(2)) : nil }
        func isLevel(_ word: String) -> Bool {
            if ["TO", "THRU", "THROUGH", "ATE", "A"].contains(word) { return true }
            guard let letter = word.first, let number = Int(word.dropFirst()) else { return false }
            let last: [Character: ClosedRange<Int>] = ["C": 1...8, "T": 3...12, "D": 1...12, "L": 1...6, "S": 1...5]
            return last[letter]?.contains(number) ?? false
        }
        let plain = t.indices.filter { t[$0] == "T1" || t[$0] == "T2" }
        guard Set(plain.map { t[$0] } + t.compactMap(weight)).count > 1 else { return t }
        // A ponderação é a que está longe das vértebras ou, se nenhuma está, a primeira.
        let isFree = { (index: Int) in !(index > 0 && isLevel(t[index - 1])) && !(index + 1 < t.count && isLevel(t[index + 1])) }
        guard let own = t.compactMap(weight).first ?? (plain.first(where: isFree) ?? plain.first).map({ t[$0] }) else { return t }
        return t.indices.filter { !plain.contains($0) || t[$0] == own }.map { t[$0] }
    }

    // MARK: contraste

    private static let contrastNouns: Set<String> = ["CONTRASTE", "CONTRAST", "CONTRASTADO", "CONTRASTADA", "CONTR", "CONT", "CTE", "GD", "GAD", "GADO",
                                                     "GADOLINIO", "GADOLINIUM"]
    private static let contrastMarks: Set<String> = contrastNouns.union([
        "CE", "WC", "+C", "C+", "+GD", "+GAD", "+GADO", "+CE", "+CONTRASTE", "+CONTRAST", "POSGD", "POSTGD", "POSGAD", "POSTGAD",
        "POSCONTRASTE", "POSTCONTRAST", "ENHANCED",
    ])
    /// Fases de depois da injeção, na tomografia, pelo começo da palavra. "ARTERIAL" e "VENOSA" são de angio.
    private static let contrastPhases = ["VENOUS", "PORTAL", "TARDI", "DELAY", "EQUILIB", "EXCRET", "NEFROGR", "NEPHRO"]
    /// "PÓS" o quê, quando não é o contraste.
    private static let otherAfters = ["FOSSA", "OPERAT", "CIRURG", "SURG", "TRATAM", "TREAT", "PROCED"]
    private static let noContrastMarks: Set<String> = ["SEM", "PRE", "WITHOUT", "WO", "NAO", "PRECONTRASTE", "PRECONTRAST", "UNENHANCED", "NONCONTRAST",
                                                       "NONENHANCED"]

    /// O nome diz que a série é sem contraste, ou a de antes dele: "SEM CONTRASTE", "S/ CONTRASTE", "S/C", "W/O", "PRE".
    static func deniesContrast(_ normalized: String) -> Bool {
        let t = words(normalized)
        if hasToken(t, Array(noContrastMarks)) || hasPair(t, ["S"], contrastNouns.union(["C"])) || hasPair(t, ["NON", "NO"], contrastNouns.union(["C", "CON"])) {
            return true
        }
        // "W/O FS" só nega a supressão de gordura.
        guard let without = zip(t, t.dropFirst()).enumerated().first(where: { $0.element == ("W", "O") })?.offset else { return false }
        return t.count <= without + 2 || !["FS", "FAT", "FATSAT"].contains(t[without + 2])
    }

    /// O que o nome de uma série diz do contraste.
    enum ContrastMark: Sendable {
        /// O contraste ("GD", "CONTRASTE", "CE", "C+") ou, na tomografia, a fase dele ("VENOUS", "TARDIA").
        case agent
        /// Só "PÓS" ou "POST", que às vezes quer dizer outra coisa.
        case after
    }

    static func contrastMark(_ series: SeriesInfo) -> ContrastMark? {
        contrastMark(normalize(series.description), isCT: series.modality.uppercased() == "CT")
    }

    private static func contrastMark(_ normalized: String, isCT: Bool) -> ContrastMark? {
        guard !deniesContrast(normalized) else { return nil }
        let t = words(normalized)
        if hasToken(t, Array(contrastMarks)) || hasPair(t, ["C"], ["C"]) || hasPair(t, ["+"], ["C"]) || hasPair(t, ["COM", "WITH", "W"], ["IV", "EV", "C"]) {
            return .agent
        }
        if isCT, t.contains(where: { word in contrastPhases.contains(where: word.hasPrefix) }) { return .agent }
        return t.indices.contains { isAfter(t, $0) } ? .after : nil
    }

    private static func isAfter(_ t: [String], _ index: Int) -> Bool {
        guard ["POS", "POST"].contains(t[index]) else { return t[index].hasSuffix("POST") }
        // "FOSSA POST" e "POST FOSSA" são a fossa posterior, e "PÓS-OP", a época do exame.
        let next = index + 1 < t.count ? t[index + 1] : ""
        return !(index > 0 && t[index - 1] == "FOSSA") && next != "OP" && !otherAfters.contains(where: next.hasPrefix)
    }

    /// O que o nome do exame diz do contraste: "COM CONTRASTE", "C/C", "COM E SEM CONTRASTE", "W/WO", "SEM CONTRASTE". `nil` se não diz nada.
    static func contrast(inStudy name: String?) -> Bool? {
        guard let name else { return nil }
        let text = normalize(name), t = words(text)
        if hasPair(t, ["COM", "WITH", "W", "C"], contrastNouns.union(["C", "DYE", "IV", "EV"]))
            || hasPair(t, ["COM", "WITH", "W"], ["E", "AND", "W", "WO", "WITHOUT", "SEM"])
            || (hasPair(t, ["C"], ["E", "S"]) && hasPair(t, ["S"], contrastNouns))
            || hasToken(t, ["CE", "WWO", "WOW"]) || ["COM", "WITH", "W"].contains(t.last ?? "") {
            return true
        }
        return deniesContrast(text) ? false : (hasToken(t, Array(contrastNouns)) ? true : nil)
    }

    /// O que o aparelho registrou da injeção.
    enum InjectionRecord: Sendable {
        case none
        /// Só a via, na veia: em alguns aparelhos ela vem preenchida também nas séries de antes.
        case route
        /// O contraste usado, ou quanto dele.
        case injected
    }

    static func injection(_ header: DicomHeader?) -> InjectionRecord {
        guard let header else { return .none }
        let route = Set(tokens(normalize(header.contrastRoute ?? "")))
        let isIV = route.contains { ["IV", "EV"].contains($0) || $0.hasPrefix("INTRAVEN") || $0.hasPrefix("ENDOVEN") }
        // O contraste oral da tomografia, ou o do canal, não é uma injeção na veia.
        if !isIV, !route.isDisjoint(with: ["ORAL", "VO", "PO", "RETAL", "RECTAL", "INTRATECAL", "INTRATHECAL", "ARTICULAR"]) { return .none }
        // Alguns aparelhos escrevem "NO" ou "NONE" no nome do contraste, e zero no volume.
        let empty: Set<String> = ["", "NO", "NONE", "N", "NAO", "SEM", "0", "WITHOUT", "SEM CONTRASTE"]
        let isNamed = [header.contrastAgent, header.contrastIngredient].contains { $0.map { !empty.contains(tokens(normalize($0)).joined(separator: " ")) } ?? false }
        if isNamed || (header.contrastDose ?? 0) > 0 { return .injected }
        return isIV ? .route : .none
    }

    /// O cabeçalho diz que a série é de depois da injeção. O nome da série vale mais que a via, sozinha; e, na TC, em que o registro costuma
    /// ser do exame todo, vale mais que tudo.
    static func usesContrast(_ series: SeriesInfo) -> Bool {
        let record = injection(series.header)
        guard record != .none, deniesContrast(normalize(series.description)) else { return record != .none }
        return record == .injected && series.modality.uppercased() == "MR"
    }

    // MARK: partes de uma sequência Dixon

    enum DixonPart: Sendable { case water, fat, inPhase, outPhase }

    /// Das imagens de uma sequência Dixon (ou IDEAL), qual o nome diz ser.
    private static func dixonPart(_ t: [String]) -> DixonPart? {
        let isDixon = hasToken(t, ["DIXON", "MDIXON", "IDEAL"])
        if t.contains("WATER") || (isDixon && t.contains("W")) { return .water }
        if t.contains("INPHASE") || t.contains("IP") || hasPair(t, ["IN"], ["PHASE"]) || (isDixon && t.contains("IN")) { return .inPhase }
        if hasToken(t, ["OUTPHASE", "OPPPHASE", "OPPOSED"]) || hasPair(t, ["OUT", "OPP", "OP"], ["PHASE"]) || (isDixon && hasToken(t, ["OPP", "OP", "OUT"])) {
            return .outPhase
        }
        // "FAT SAT" e "F/S" são supressão.
        guard isDixon, !hasPair(t, ["FAT", "F"], ["SAT", "S", "SUP", "SUPP", "SUPPRESSED", "SUPPRESSION"]) else { return nil }
        return t.contains("FAT") || t.contains("F") ? .fat : nil
    }

    /// Feita para contar as vértebras desde C1, com campo grande: não é a série de leitura.
    static func isCounting(_ description: String) -> Bool { hasToken(words(normalize(description)), ["COUNTING", "COUNT", "CONTAGEM"]) }

    /// O nome diz que há supressão de gordura.
    static func isFatSuppressed(_ description: String) -> Bool { hasFatSuppression(words(normalize(description))) }

    static func classify(description: String, modality: String) -> SequenceKind {
        let t = withoutVertebrae(words(normalize(description)))
        let text = t.joined(separator: " ")
        let mod = modality.uppercased()

        if hasToken(t, ["LOC", "LOCALIZER", "LOCALIZERS", "LOCALIZADOR", "LOCALIZADORES", "SCOUT", "SCOUTS", "SURVEY", "SURVIEW", "TOPOGRAM",
                        "TOPOGRAMA", "SCANOGRAM", "SCANOGRAMA", "SCANO", "AAHEAD", "SMARTBRAIN", "CALIBRATION", "CALIB", "PLANE", "3PL", "3PLANE", "3PLANOS"])
            || hasPair(t, ["3"], ["PL", "PLANE", "PLAN", "PLANOS"]) {
            return .localizer
        }

        if mod == "CT" {
            if hasToken(t, ["MIP", "MIPS", "VRT"]) { return .mip }
            if hasToken(t, ["CTP", "VPCT", "CBF", "CBV", "MTT", "TTP", "TTD", "TMAX"]) || contains(text, ["PERFUS"]) { return .perfusion }
            if contains(text, ["ANGIO", "CTA", "ARTERIAL", "VENOSA", "VENOGRAFIA"]) { return .cta }
            if contains(text, ["OSSO", "OSSEA", "BONE"]) { return .ctBone }
            if contains(text, ["DOSE", "PROTOCOL", "SCREEN"]) { return .other }
            // Em tomografia, "CHEST WITH" é com contraste.
            return contrastMark(text, isCT: true) != nil || t.contains("WITH") ? .ctContrast : .ctBrain
        }

        guard mod == "MR" else { return .other }

        let isT1 = hasToken(t, ["T1", "T1W", "T1WI", "MPRAGE", "MP2RAGE", "BRAVO", "SPGR", "FSPGR", "TFE", "VIBE", "IRFSPGR", "LAVA", "THRIVE",
                             "ETHRIVE"]) || contains(text, ["MP RAGE"])
        // Líquor branco por eco de gradiente balanceado. O DRIVE da Philips é um pulso a mais: em um TSE 2D, é o T2 comum.
        let isBalanced = hasToken(t, ["CISS", "CISS3D", "3DCISS", "CI3D", "FIESTA", "BFFE", "BTFE"]) || hasPair(t, ["B"], ["FFE", "TFE"])
            || (t.contains("DRIVE") && (!t.contains("TSE") || t.contains("3D")))

        // Mapas e sequências com nome inequívoco primeiro.
        if hasToken(t, ["EADC"]) || contains(text, ["EXPONENTIAL"]) { return .other }
        if hasToken(t, ["ADC", "DADC"]) || contains(text, ["APPARENT DIFF", "AVERAGE DC"]) { return .adc }
        if hasToken(t, ["PERF", "PERFUSAO", "PERFUSION", "PWI", "DSC", "DCE", "ASL", "PCASL", "CBV", "CBF", "MTT", "TTP", "RCBV", "RCBF",
                        "RELCBV", "RELCBF", "RELMTT", "TMAX"]) {
            return .perfusion
        }
        // "B1000", "B2000": só o valor de b.
        let isBValue = t.contains { word in word.hasPrefix("B") && Int(word.dropFirst()).map { (400...4000).contains($0) } ?? false }
        if hasToken(t, ["DWI", "DDWI", "DIFF", "DIFUSAO", "DIFFUSION", "TRACE", "TRACEW", "DW"]) || isBValue || contains(text, ["EP2D DIFF", "EPI DWI"]) {
            return .dwi
        }
        if hasToken(t, ["SWI", "SWAN", "SWIP", "VSWIP", "SUSCEPTIBILIDADE", "SUSCEPTIBILITY", "MINIP"]) || contains(text, ["VEN BOLD"]) {
            return .swi
        }
        if isBalanced { return .cisternography }
        if contains(text, ["T2*", "T2 STAR", "T2 ESTRELA"]) || hasToken(t, ["HEMO", "MEDIC", "MERGE", "COSMIC", "MFFE"])
            || (hasToken(t, ["GRE", "FFE"]) && !isT1) {
            return .t2Star
        }
        // A imagem fonte e a projeção (MIP) da angio-RM ocupam posições diferentes no protocolo.
        if hasToken(t, ["MIP", "MIPS"]) { return .mip }
        if hasToken(t, ["TOF", "MRA", "ARM", "ANGIO", "ANGIORM", "VENOGRAFIA", "MRV", "TWIST", "TRICKS"]) { return .mra }

        // Uma subtração, ou a imagem de gordura do Dixon, não faz as vezes da sequência.
        if hasToken(t, ["SUB", "SUBTR", "SUBTRACTED", "SUBTRACTION", "SUBTRACAO", "SUBTRAIDO", "SUBTRAIDA"]) { return .other }
        if let part = dixonPart(t), part == .fat || part == .outPhase { return .other }

        // "T1 FLAIR" é uma sequência ponderada em T1.
        if hasToken(t, ["FLAIR"]) || contains(text, ["DARK FLUID"]) {
            return isT1 ? (contrastMark(text, isCT: false) != nil ? .t1Contrast : .t1) : .flair
        }
        if hasToken(t, ["STIR", "TIRM", "TIR", "FSEIR"]) { return .stir }
        if isT1, hasToken(t, ["DIN", "DINAMICO", "DINAMICA", "DYN", "DYNAMIC"]) { return .dynamic }
        if isT1 { return contrastMark(text, isCT: false) != nil ? .t1Contrast : .t1 }
        if hasToken(t, ["T2", "T2W", "T2WI"]) { return hasFatSuppression(t) ? .stir : .t2 }
        // "COUNTING", sem dizer a sequência.
        return hasToken(t, ["COUNTING", "COUNT", "CONTAGEM"]) ? .localizer : .other
    }

    /// Marcas de supressão de gordura no nome da série.
    private static func hasFatSuppression(_ t: [String]) -> Bool {
        let marks: Set<String> = ["FS", "FATSAT", "FSAT"]
        // "SEM FS" e "W/O FS".
        if hasPair(t, ["SEM", "NO", "NON", "S", "O", "WO"], marks) { return false }
        if hasToken(t, Array(marks) + ["SPAIR", "SPIR"]) || hasPair(t, ["FAT", "F"], ["SAT", "S", "SUP", "SUPP", "SUPPRESSED"]) { return true }
        switch dixonPart(t) {
        case .water: return true
        case .inPhase, .outPhase, .fat: return false
        case nil: return hasToken(t, ["IDEAL", "DIXON", "MDIXON"])
        }
    }

    /// O tipo da série: o do nome, completado pelo cabeçalho quando o nome não diz.
    static func classify(_ series: SeriesInfo) -> SequenceKind {
        let byName = classify(description: series.description, modality: series.modality)
        guard let header = series.header else {
            // Sem cabeçalho, o filtro duro às vezes está no nome da série ("Cranio 1.0 H60s").
            let hasBoneFilter = tokens(normalize(series.description)).contains { $0.count >= 3 && isBoneKernel($0) }
            return byName == .ctBrain && hasBoneFilter ? .ctBone : byName
        }
        switch series.modality.uppercased() {
        case "MR":
            // TIRM serve para FLAIR e para STIR: o tempo de inversão separa os dois.
            if byName == .stir, let inversion = header.inversionTimeMS, inversion > 1000 { return .flair }
            let isShort = (1..<8).contains(series.imageCount)
            if isShort, isCounting(series.description) { return .localizer }
            var kind = byName
            if kind == .other, !saysWhatItIs(series.description) {
                kind = byTimes(header)
                // Uns poucos cortes sem nome de sequência ("L-Spine_SAG") são um localizador.
                if isShort, kind != .other { return .localizer }
            }
            kind = byDixon(kind, header, series.description)
            return kind == .t1 && (usesContrast(series) || contrastMark(series) != nil) ? .t1Contrast : kind
        case "CT":
            if header.imageType.contains("LOCALIZER") { return .localizer }
            guard byName == .ctBrain || byName == .ctContrast else { return byName }
            if isBoneKernel(header.kernel) { return .ctBone }
            return usesContrast(series) ? .ctContrast : byName
        default:
            return byName
        }
    }

    /// O nome já diz por que a série não serve de sequência: subtração, ou a parte do Dixon que não se lê.
    private static func saysWhatItIs(_ description: String) -> Bool {
        let t = words(normalize(description))
        return dixonPart(t) != nil || hasToken(t, ["SUB", "SUBTR", "SUBTRACTED", "SUBTRACTION", "SUBTRACAO", "SUBTRAIDO", "SUBTRAIDA", "PD", "DP", "EADC"])
    }

    /// Qual das imagens de uma sequência Dixon é, pelo tipo da imagem no cabeçalho. O que o nome diz vale mais.
    private static func byDixon(_ kind: SequenceKind, _ header: DicomHeader, _ description: String) -> SequenceKind {
        guard [.t1, .t1Contrast, .t2, .stir].contains(kind), dixonPart(words(normalize(description))) == nil else { return kind }
        let marks = Set(header.imageType.map { $0.uppercased() })
        if !marks.isDisjoint(with: ["FAT", "F", "OUT_PHASE", "OPP_PHASE", "OP"]) { return .other }
        if !marks.isDisjoint(with: ["WATER", "W"]) { return kind == .t2 ? .stir : kind }
        let isDixonOnly = kind == .stir && hasToken(words(normalize(description)), ["DIXON", "MDIXON", "IDEAL"])
        return isDixonOnly && !marks.isDisjoint(with: ["IN_PHASE", "IP"]) ? .t2 : kind
    }

    /// Uma série de RM de nome desconhecido, pelos tempos da sequência. Só os casos claros.
    private static func byTimes(_ header: DicomHeader) -> SequenceKind {
        guard let tr = header.repetitionTimeMS, let te = header.echoTimeMS, !header.isEchoPlanar else { return .other }
        // Difusão, SWI e mapas têm tempos parecidos com os de T2: o tipo da imagem os denuncia. Uma reformatação é a própria sequência.
        let marks = Set(header.imageType.map { $0.uppercased() })
        guard marks.isDisjoint(with: ["DIFFUSION", "ADC", "TRACEW", "FA", "SWI", "MNIP", "MIP", "PROJECTION IMAGE", "SUB"]),
              !marks.contains("DERIVED") || !marks.isDisjoint(with: ["MPR", "REFORMATTED", "PARALLEL"]) else { return .other }
        if let ti = header.inversionTimeMS, tr > 2500 {
            if ti >= 1500, te >= 70 { return .flair }
            if ti >= 80, ti <= 300 { return .stir }
        }
        if header.inversionTimeMS == nil || header.inversionTimeMS == 0 {
            if tr >= 2000, te >= 70 { return .t2 }
            if tr >= 250, tr <= 1000, te <= 30 { return .t1 }
        }
        return .other
    }

    /// Filtro duro (de osso) da tomografia, pelos nomes de cada fabricante.
    static func isBoneKernel(_ kernel: String?) -> Bool {
        guard let kernel else { return false }
        let name = normalize(kernel).replacingOccurrences(of: " ", with: "")
        // GE.
        if ["BONE", "BONEPLUS", "EDGE", "ULTRA", "HDBONE", "HDBONEPLUS"].contains(name) { return true }
        // Philips.
        if ["D", "E", "YC", "YD", "YE"].contains(name) { return true }
        let digits = Int(name.drop { !$0.isNumber }.prefix { $0.isNumber }) ?? 0
        // Canon e Toshiba: FC30 a FC35 e FC80 a FC86.
        if name.hasPrefix("FC") { return (30...35).contains(digits) || (80...86).contains(digits) }
        // Siemens: B, H, Br, Hr, Hc... seguido do número; de 59 para cima é duro.
        let letters = name.prefix { $0.isLetter }
        return ["B", "H", "U", "BR", "BL", "HR", "HC", "UR", "BF", "HF"].contains(String(letters)) && digits >= 59
    }

    /// O plano dito no nome da série.
    static func plane(_ description: String) -> ImagePlane? {
        let t = words(normalize(description))
        if hasToken(t, ["AX", "AXI", "AXIAL", "TRA", "TRANS", "TRANSVERSAL", "TRANSVERSE"]) { return .axial }
        if hasToken(t, ["COR", "CORONAL", "CORO"]) { return .coronal }
        if hasToken(t, ["SAG", "SAGITAL", "SAGITTAL"]) { return .sagittal }
        return nil
    }

    /// Série adquirida no plano axial, a julgar pelo nome.
    static func looksAxial(_ description: String) -> Bool { plane(description) == .axial }
}

/// O que uma série mostra, sem contar a espessura do corte: quem viu uma, viu a outra de mesmo valor.
struct SeriesLook: Hashable, Sendable {
    private var kind: SequenceKind
    private var plane: ImagePlane?
    private var words: Set<String> = []

    /// Palavras de nome de TC que só falam da espessura.
    private static let thickness: Set<String> = ["THIN", "FINO", "FINOS", "FINA", "FINAS", "VOL", "VOLUME", "ISO", "MM"]

    /// `nil` quando não dá para afirmar que outra série repete esta.
    init?(_ series: SeriesInfo) {
        let words = SeriesClassifier.tokens(SeriesClassifier.normalize(series.description))
        kind = SeriesClassifier.classify(series)
        switch series.modality.uppercased() {
        case "CT":
            guard kind != .other, kind != .perfusion, let plane = series.plane else { return nil }
            self.plane = plane
            // As fases de um exame com contraste diferem no nome; os números são a espessura e o filtro.
            self.words = Set(words.filter { !$0.contains(where: \.isNumber) }).subtracting(Self.thickness)
        case "MR":
            // A magnitude, a fase e o MIP saem da mesma aquisição da SWI. As outras sequências contam uma a uma.
            let isCompanion = words.contains("MAG") || words.contains("PHA") || (words.contains("MIP") && words.contains("SW"))
            guard kind == .swi || isCompanion else { return nil }
            kind = .swi
        default: return nil
        }
    }
}
