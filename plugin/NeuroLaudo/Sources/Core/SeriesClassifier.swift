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

    /// Marcas de contraste no nome da série.
    static func hasContrastMark(_ normalized: String) -> Bool {
        let t = tokens(normalized)
        if hasToken(t, ["GD", "GAD", "GADO", "GADOLINIO", "GADOLINIUM", "POS", "POST", "CE", "CONTRASTE", "CONTRAST", "WC", "+C", "C+", "+GD", "+CE"]) {
            // "SEM CONTRASTE" e "PRE" negam a marca.
            if hasToken(t, ["SEM", "PRE", "WITHOUT", "WO"]) { return false }
            return true
        }
        return false
    }

    static func classify(description: String, modality: String) -> SequenceKind {
        let text = normalize(description)
        let t = tokens(text)
        let mod = modality.uppercased()

        if hasToken(t, ["LOC", "LOCALIZER", "LOCALIZERS", "LOCALIZADOR", "LOCALIZADORES", "SCOUT", "SCOUTS", "SURVEY", "SURVIEW", "TOPOGRAM",
                        "TOPOGRAMA", "SCANOGRAM", "SCANOGRAMA", "AAHEAD", "CALIBRATION", "PLANE"])
            || contains(text, ["3 PLANE", "3PLANE"]) {
            return .localizer
        }

        if mod == "CT" {
            if hasToken(t, ["MIP", "MIPS", "VRT"]) { return .mip }
            if hasToken(t, ["CTP", "VPCT", "CBF", "CBV", "MTT", "TTP", "TTD", "TMAX"]) || contains(text, ["PERFUS"]) { return .perfusion }
            if contains(text, ["ANGIO", "CTA", "ARTERIAL", "VENOSA", "VENOGRAFIA"]) { return .cta }
            if contains(text, ["OSSO", "OSSEA", "BONE"]) { return .ctBone }
            if contains(text, ["DOSE", "PROTOCOL", "SCREEN"]) { return .other }
            return hasContrastMark(text) ? .ctContrast : .ctBrain
        }

        guard mod == "MR" else { return .other }

        let isT1 = hasToken(t, ["T1", "T1W", "T1WI", "MPRAGE", "MP2RAGE", "BRAVO", "SPGR", "FSPGR", "TFE", "VIBE", "IRFSPGR"])
            || contains(text, ["MP RAGE"])

        // Mapas e sequências com nome inequívoco primeiro.
        if hasToken(t, ["EADC"]) || contains(text, ["EXPONENTIAL"]) { return .other }
        if hasToken(t, ["ADC", "DADC"]) || contains(text, ["APPARENT DIFF"]) { return .adc }
        if hasToken(t, ["PERF", "PERFUSAO", "PERFUSION", "PWI", "DSC", "DCE", "ASL", "PCASL", "CBV", "CBF", "MTT", "TTP", "RCBV", "RCBF",
                        "RELCBV", "RELCBF", "RELMTT", "TMAX"]) {
            return .perfusion
        }
        if hasToken(t, ["DWI", "DIFF", "DIFUSAO", "DIFFUSION", "TRACE", "TRACEW", "B1000", "DW"]) || contains(text, ["EP2D DIFF", "EPI DWI"]) {
            return .dwi
        }
        if hasToken(t, ["SWI", "SWAN", "SWIP", "SUSCEPTIBILIDADE", "SUSCEPTIBILITY", "MINIP"]) || contains(text, ["VEN BOLD"]) {
            return .swi
        }
        if contains(text, ["T2*", "T2 STAR", "T2 ESTRELA"]) || hasToken(t, ["HEMO", "MEDIC", "MERGE"])
            || (hasToken(t, ["GRE", "FFE"]) && !isT1) {
            return .t2Star
        }
        // A imagem fonte e a projeção (MIP) da angio-RM ocupam posições diferentes no protocolo.
        if hasToken(t, ["MIP", "MIPS"]) { return .mip }
        if hasToken(t, ["TOF", "MRA", "ARM", "ANGIO", "ANGIORM", "VENOGRAFIA", "MRV", "TWIST", "TRICKS"]) { return .mra }

        // "T1 FLAIR" é uma sequência ponderada em T1.
        if hasToken(t, ["FLAIR"]) || contains(text, ["DARK FLUID"]) {
            return isT1 ? (hasContrastMark(text) ? .t1Contrast : .t1) : .flair
        }
        if hasToken(t, ["STIR", "TIRM"]) { return .stir }
        if isT1, hasToken(t, ["DIN", "DINAMICO", "DINAMICA", "DYN", "DYNAMIC"]) { return .dynamic }
        if isT1 { return hasContrastMark(text) ? .t1Contrast : .t1 }
        if hasToken(t, ["CISS", "FIESTA", "DRIVE", "BFFE"]) { return .cisternography }
        if hasToken(t, ["T2", "T2W", "T2WI"]) { return hasFatSuppression(t) ? .stir : .t2 }
        return .other
    }

    /// Marcas de supressão de gordura no nome da série.
    private static func hasFatSuppression(_ tokens: [String]) -> Bool {
        hasToken(tokens, ["FS", "FATSAT", "SPAIR", "SPIR", "IDEAL", "DIXON"]) || contains(tokens.joined(separator: " "), ["FAT SAT"])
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
            let kind = byName == .other ? byTimes(header) : byName
            return kind == .t1 && usesContrast(header) ? .t1Contrast : kind
        case "CT":
            guard byName == .ctBrain || byName == .ctContrast else { return byName }
            if header.imageType.contains("LOCALIZER") { return .localizer }
            if isBoneKernel(header.kernel) { return .ctBone }
            return usesContrast(header) ? .ctContrast : byName
        default:
            return byName
        }
    }

    /// Uma série de RM de nome desconhecido, pelos tempos da sequência. Só os casos claros.
    private static func byTimes(_ header: DicomHeader) -> SequenceKind {
        guard let tr = header.repetitionTimeMS, let te = header.echoTimeMS else { return .other }
        // Difusão, SWI e mapas têm tempos parecidos com os de T2: o tipo da imagem os denuncia.
        let marks = Set(header.imageType.map { $0.uppercased() })
        guard marks.isDisjoint(with: ["DIFFUSION", "ADC", "TRACEW", "SWI", "MNIP", "MIP", "PROJECTION IMAGE", "DERIVED"]) else { return .other }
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

    /// O cabeçalho diz que houve contraste. Alguns aparelhos escrevem "NO" ou "NONE" no campo.
    static func usesContrast(_ header: DicomHeader) -> Bool {
        guard let agent = header.contrastAgent else { return false }
        return !["", "NO", "NONE", "N", "NAO", "SEM", "0", "WITHOUT", "SEM CONTRASTE"].contains(normalize(agent))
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
        let t = tokens(normalize(description))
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
