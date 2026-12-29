//  NeuroLaudo — escalas visuais dadas por quem lauda: Fazekas, atrofia cortical global (GCA), atrofia temporal
//  medial (MTA, em Scheltens.swift) e atrofia parietal posterior (Koedam). O complemento só escreve a frase.

import Foundation

struct VisualScales: Equatable, Sendable {
    var mtaRight: Int?
    var mtaLeft: Int?
    /// 0 a 3.
    var fazekasPeriventricular: Int?
    var fazekasDeep: Int?
    /// 0 a 3 (Pasquier).
    var gca: Int?
    /// 0 a 3.
    var koedamRight: Int?
    var koedamLeft: Int?

    /// O que cada nota quer dizer, para mostrar ao lado dos botões.
    static let help: [(scale: String, text: String)] = [
        ("Fazekas periventricular", "0 ausente; 1 capuz ou linha fina; 2 halo liso; 3 irregular, estende-se à substância branca profunda"),
        ("Fazekas profunda", "0 ausente; 1 focos puntiformes; 2 começo de confluência; 3 áreas confluentes"),
        ("GCA", "0 normal; 1 abertura leve dos sulcos; 2 perda moderada de volume dos giros; 3 atrofia em lâmina de faca"),
        ("Koedam", "0 sulcos parietais fechados; 1 alargamento leve; 2 alargamento importante; 3 atrofia em lâmina de faca"),
        ("MTA (Scheltens)", "0 normal; 1 fissura coroide alargada; 2 corno temporal alargado e perda de altura do hipocampo; 3 moderada; 4 acentuada"),
    ]

    private static func sides(_ right: Int, _ left: Int) -> String {
        right == left ? "\(right) bilateralmente" : "\(right) à direita e \(left) à esquerda"
    }

    /// As escalas com um lado só: ficam fora do texto até a outra nota.
    var incomplete: [String] {
        var names: [String] = []
        if (koedamRight == nil) != (koedamLeft == nil) { names.append("Koedam") }
        if (mtaRight == nil) != (mtaLeft == nil) { names.append("MTA") }
        return names
    }

    /// As frases das escalas pontuadas.
    var entries: [ReportEntry] { [fazekasEntry, gcaEntry, koedamEntry, mtaEntry].compactMap { $0 } }

    private var fazekasEntry: ReportEntry? {
        let grades: String, isNormal: Bool, region: String
        switch (fazekasPeriventricular, fazekasDeep) {
        case (nil, nil): return nil
        case let (peri?, deep?):
            isNormal = peri == 0 && deep == 0
            grades = isNormal ? "Fazekas 0" : "Fazekas periventricular \(peri) e profunda \(deep)"
            region = "significativas"
        case let (peri?, nil):
            isNormal = peri == 0
            grades = "Fazekas periventricular \(peri)"
            region = "periventriculares"
        case let (nil, deep?):
            isNormal = deep == 0
            grades = "Fazekas profunda \(deep)"
            region = "profundas"
        }
        let styled: [ClinicStyle: String] = isNormal
            ? [.sabin: "Substância branca dos hemisférios cerebrais sem alterações de sinal \(region) (\(grades)).",
               .dfStar: "Substância branca: sem alterações de sinal \(region) (\(grades))."]
            : [.sabin: "Focos hiperintensos em T2/FLAIR na substância branca dos hemisférios cerebrais (\(grades)).",
               .dfStar: "Substância branca: focos hiperintensos em T2/FLAIR (\(grades))."]
        return ReportEntry(kind: .fazekas, sentence: styled[.sabin]!, styled: styled)
    }

    private var gcaEntry: ReportEntry? {
        guard let gca, (0...3).contains(gca) else { return nil }
        // As mesmas palavras da máscara: Ausente / Leve / Moderada / Acentuada.
        let word = ["ausente", "leve", "moderada", "acentuada"][gca]
        return ReportEntry(kind: .gca, sentence: "Redução volumétrica encefálica \(word) (GCA \(gca)).",
                           styled: [.sabin: gca == 0 ? "Volume encefálico preservado (GCA 0)." : "Redução volumétrica encefálica \(word) (GCA \(gca)).",
                                    .dfStar: "Redução volumétrica encefálica: \(word) (GCA \(gca))."])
    }

    private var koedamEntry: ReportEntry? {
        guard let right = koedamRight, let left = koedamLeft else { return nil }
        let grade = "escala de Koedam \(Self.sides(right, left))"
        let styled: [ClinicStyle: String] = right == 0 && left == 0
            ? [.sabin: "Lobos parietais sem atrofia posterior (\(grade)).", .dfStar: "Lobos parietais: sem atrofia posterior (\(grade))."]
            : [.sabin: "Atrofia parietal posterior (\(grade)).", .dfStar: "Lobos parietais: atrofia posterior (\(grade))."]
        return ReportEntry(kind: .koedam, sentence: styled[.sabin]!, styled: styled)
    }

    private var mtaEntry: ReportEntry? {
        guard let right = mtaRight, let left = mtaLeft else { return nil }
        return MTAScore(left: left, right: right)?.entry
    }
}
