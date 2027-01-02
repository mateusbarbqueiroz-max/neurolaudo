//  NeuroLaudo — de que série sai o MPR quando a apontada tem cortes grossos: a lesão se acha no FLAIR de 5 mm e se vê nos três planos no T1 3D.
//  E de qual sai o do exame anterior, quando ele não tem a mesma sequência em cortes finos.

enum VolumeChoice {
    /// Sem a espessura no cabeçalho, mais imagens do que isto são cortes finos.
    private static let manyImages = 80
    private static let fewImages = 12

    /// Da que mais serve para ver uma lesão à que menos serve.
    private static let kinds: [SequenceKind] = [.t1Contrast, .t1, .flair, .t2, .stir, .cisternography, .mra, .swi, .t2Star,
                                                .ctBrain, .ctContrast, .cta, .ctBone]

    /// As séries de cortes finos do exame em que o ponto apontado em `pointed` também aparece, a melhor primeiro: as do mesmo tipo que ela, o
    /// T1 com contraste, o T1 e as outras; na TC, partes moles antes de osso. `height`: a altura do ponto, em mm, para cima a cabeça.
    static func candidates(for pointed: SeriesInfo, at height: Double, among series: [SeriesInfo]) -> [SeriesInfo] {
        let kind = SeriesClassifier.classify(pointed), isCT = pointed.modality.uppercased() == "CT"
        // Um MIP é feito das imagens da angiografia.
        let own = kind == .mip ? (isCT ? .cta : .mra) : kind, order = (kinds.contains(own) ? [own] : []) + kinds
        let found = series.compactMap { one -> (rank: Int, series: SeriesInfo)? in
            // Com o paciente reposicionado, o mesmo ponto tem outras coordenadas.
            guard one.uid != pointed.uid, one.modality.uppercased() == pointed.modality.uppercased(), isThin(one),
                  one.header?.frameOfReference == pointed.header?.frameOfReference, one.coverage?.contains(height) ?? true,
                  let rank = order.firstIndex(of: SeriesClassifier.classify(one)) else { return nil }
            return (rank, one)
        }
        // Entre duas do mesmo tipo, a adquirida tem mais cortes do que a reformatação dela.
        return found.sorted { a, b in
            (a.rank, -a.series.imageCount, a.series.seriesNumber ?? .max) < (b.rank, -b.series.imageCount, b.series.seriesNumber ?? .max)
        }.map(\.series)
    }

    /// Entre estas, as duas cabeças se encaixam bem (`docs/ANALISE-PLANTAO.md`): no T1, com contraste ou sem ele; na TC, com qualquer filtro. Entre
    /// FLAIR e T2, quase nunca.
    private static let alike: [Set<SequenceKind>] = [[.t1Contrast, .t1], [.ctBrain, .ctContrast, .ctBone]]

    /// A série de cortes finos do outro exame que serve para pôr os dois MPR lado a lado: a mesma sequência ou, sem ela, a que se encaixa com ela.
    /// O plano em que foi feita não importa: o MPR mostra os três.
    static func twin(of current: SeriesInfo, in other: [SeriesInfo]) -> SeriesInfo? {
        let name = SeriesClassifier.normalize(current.description), order = order(for: current)
        let found = other.compactMap { one -> (rank: [Int], series: SeriesInfo)? in
            guard one.modality.uppercased() == current.modality.uppercased(), isThin(one),
                  let place = order.firstIndex(of: SeriesClassifier.classify(one)) else { return nil }
            return ([place, SeriesClassifier.normalize(one.description) == name ? 0 : 1, -one.imageCount, one.seriesNumber ?? .max], one)
        }
        return found.min { $0.rank.lexicographicallyPrecedes($1.rank) }?.series
    }

    /// A mesma sequência e, na falta dela, as que se encaixam com ela.
    private static func order(for current: SeriesInfo) -> [SequenceKind] {
        let kind = SeriesClassifier.classify(current), near = alike.first { $0.contains(kind) } ?? []
        return [kind] + kinds.filter { $0 != kind && near.contains($0) }
    }

    /// Sem cortes finos no outro exame: a série de cortes grossos dele para pôr ao lado do MPR de `current`. O MPR se inclina como ela, e por isso
    /// o plano em que `current` foi feita não importa; `plane` é o que se quer ver.
    static func slices(of current: SeriesInfo, in other: [SeriesInfo], like plane: ImagePlane = .axial) -> SeriesInfo? {
        let name = SeriesClassifier.normalize(current.description), order = order(for: current)
        /// O pedido, o axial e os outros.
        func rank(_ one: SeriesInfo) -> Int { one.plane == plane ? 0 : (one.plane == .axial ? 1 : 2) }
        let found = other.compactMap { one -> (rank: [Int], series: SeriesInfo)? in
            guard one.modality.uppercased() == current.modality.uppercased(), one.imageCount >= fewImages, !isThin(one),
                  let place = order.firstIndex(of: SeriesClassifier.classify(one)) else { return nil }
            return ([place, rank(one), SeriesClassifier.normalize(one.description) == name ? 0 : 1, -one.imageCount, one.seriesNumber ?? .max], one)
        }
        return found.min { $0.rank.lexicographicallyPrecedes($1.rank) }?.series
    }

    /// De duas séries iguais no resto, só a do exame anterior (`true`) ou só a do atual (`false`) tem contraste. `nil`: nisso não diferem.
    static func hasOnlyPriorContrast(_ current: SequenceKind, _ prior: SequenceKind) -> Bool? {
        let with: Set<SequenceKind> = [.t1Contrast, .ctContrast]
        guard with.contains(current) != with.contains(prior), alike.contains(where: { $0.contains(current) && $0.contains(prior) }) else { return nil }
        return with.contains(prior)
    }

    static func isThin(_ s: SeriesInfo) -> Bool {
        s.imageCount >= fewImages && (s.header?.sliceThicknessMM.map { $0 <= SlicePlanes.thinMM } ?? (s.imageCount > manyImages))
    }
}
