//  NeuroLaudo — protocolos de exibição: quais séries abrir e em que ordem.
//  Também escolhe o exame anterior e a série correspondente para comparação.

import Foundation

/// Uma posição do protocolo: aceita os tipos listados, na ordem de preferência.
struct ProtocolSlot: Equatable, Sendable {
    var label: String
    var kinds: [SequenceKind]
    /// O plano da posição. Uma série de outro plano não serve; a de plano desconhecido serve em último caso.
    var plane: ImagePlane? = nil
    /// A falta desta posição não é avisada: nem todo exame a tem.
    var isOptional = false
    /// Prefere o corte grosso, de leitura, ao fino, que serve para reconstruir.
    var prefersThick = false

    /// A preferência deste tipo de série nesta posição (0 é a maior); `nil` se a série não serve.
    func kindIndex(of series: SeriesInfo) -> Int? {
        if let plane, let other = series.plane, other != plane { return nil }
        return kinds.firstIndex(of: SeriesClassifier.classify(series))
    }
}

struct NeuroProtocol: Equatable, Sendable {
    var id: String
    var title: String
    var modality: String
    var region: StudyRegion
    var slots: [ProtocolSlot]
    /// As outras regiões do mesmo exame: séries que se dizem delas ficam de fora.
    var otherRegions: Set<StudyRegion> = []
}

struct ProtocolSelection: Equatable, Sendable {
    /// Séries a abrir, na ordem do protocolo.
    var series: [SeriesInfo]
    /// Posições para as quais não houve série.
    var missing: [String]
    /// O nome da posição de cada uma de `series`.
    var labels: [String] = []
}

struct StudyInfo: Equatable, Sendable {
    var uid: String
    var date: Date?
    var modalities: [String]
    var description: String?
}

enum NeuroProtocols {
    private static func slot(_ label: String, _ kinds: [SequenceKind], _ plane: ImagePlane? = nil, optional: Bool = false,
                             thick: Bool = false) -> ProtocolSlot {
        ProtocolSlot(label: label, kinds: kinds, plane: plane, isOptional: optional, prefersThick: thick)
    }

    // MARK: RM

    static let mrBrain = NeuroProtocol(
        id: "protocolo-rm-encefalo", title: "Protocolo: RM de encéfalo", modality: "MR", region: .brain,
        slots: [
            slot("FLAIR", [.flair]),
            slot("difusão", [.dwi]),
            slot("ADC", [.adc]),
            slot("SWI ou T2*", [.swi, .t2Star]),
            slot("T2", [.t2, .stir]),
            slot("T1", [.t1]),
            slot("T1 pós-contraste", [.t1Contrast], optional: true),
        ])

    static let mrSpine = NeuroProtocol(
        id: "protocolo-rm-coluna", title: "Protocolo: RM de coluna", modality: "MR", region: .spine,
        slots: [
            slot("T2 sagital", [.t2], .sagittal, thick: true),
            slot("T1 sagital", [.t1], .sagittal, thick: true),
            slot("STIR sagital", [.stir], .sagittal, thick: true),
            // Na cervical, às vezes só há o axial em gradiente ou em sequência balanceada.
            slot("T2 axial", [.t2, .stir, .t2Star, .cisternography], .axial, thick: true),
            slot("T2* axial", [.t2Star], .axial, optional: true, thick: true),
            slot("T1 axial", [.t1], .axial, optional: true, thick: true),
            slot("T1 sagital pós-contraste", [.t1Contrast], .sagittal, optional: true, thick: true),
            slot("T1 axial pós-contraste", [.t1Contrast], .axial, optional: true, thick: true),
        ])

    static let mrSella = NeuroProtocol(
        id: "protocolo-rm-sela", title: "Protocolo: RM de sela túrcica", modality: "MR", region: .sella,
        slots: [
            slot("T2 coronal", [.t2, .stir], .coronal),
            slot("T1 coronal", [.t1], .coronal),
            slot("T1 coronal pós-contraste", [.t1Contrast], .coronal, optional: true),
            slot("T1 sagital", [.t1], .sagittal),
            slot("T1 sagital pós-contraste", [.t1Contrast], .sagittal, optional: true),
            slot("T1 dinâmico", [.dynamic], optional: true),
        ])

    static let mrVessels = NeuroProtocol(
        id: "protocolo-angio-rm", title: "Protocolo: angio-RM", modality: "MR", region: .vessels,
        slots: [
            slot("angio-RM", [.mra]),
            slot("MIP axial", [.mip], .axial, optional: true),
            slot("MIP coronal", [.mip], .coronal, optional: true),
            slot("MIP sagital", [.mip], .sagittal, optional: true),
            slot("segunda angio-RM", [.mra], optional: true),
        ])

    static let mrOrbits = NeuroProtocol(
        id: "protocolo-rm-orbitas", title: "Protocolo: RM de órbitas", modality: "MR", region: .orbits,
        slots: [
            slot("T2 ou STIR coronal", [.stir, .t2], .coronal),
            slot("T2 ou STIR axial", [.stir, .t2], .axial),
            slot("T1 axial", [.t1], .axial),
            slot("T1 coronal", [.t1], .coronal, optional: true),
            slot("T1 axial pós-contraste", [.t1Contrast], .axial, optional: true),
            slot("T1 coronal pós-contraste", [.t1Contrast], .coronal, optional: true),
            slot("difusão", [.dwi], optional: true),
        ])

    static let mrFace = softTissueMR(id: "protocolo-rm-face", title: "Protocolo: RM de face", region: .face)
    static let mrNeck = softTissueMR(id: "protocolo-rm-pescoco", title: "Protocolo: RM de pescoço", region: .neck)

    private static func softTissueMR(id: String, title: String, region: StudyRegion) -> NeuroProtocol {
        NeuroProtocol(id: id, title: title, modality: "MR", region: region, slots: [
            slot("T2 ou STIR axial", [.stir, .t2], .axial),
            slot("T1 axial", [.t1], .axial),
            slot("T2 ou STIR coronal", [.stir, .t2], .coronal),
            slot("T1 axial pós-contraste", [.t1Contrast], .axial, optional: true),
            slot("T1 coronal pós-contraste", [.t1Contrast], .coronal, optional: true),
            slot("difusão", [.dwi], optional: true),
            slot("ADC", [.adc], optional: true),
        ])
    }

    static let mrEars = NeuroProtocol(
        id: "protocolo-rm-ouvidos", title: "Protocolo: RM de ouvidos", modality: "MR", region: .ears,
        slots: [
            slot("T2 3D de alta resolução", [.cisternography, .t2], .axial),
            slot("T1 axial", [.t1], .axial, optional: true),
            slot("T1 axial pós-contraste", [.t1Contrast], .axial, optional: true),
            slot("T1 coronal pós-contraste", [.t1Contrast], .coronal, optional: true),
            slot("T2 coronal", [.t2, .stir, .cisternography], .coronal, optional: true),
            slot("difusão", [.dwi], optional: true),
            slot("FLAIR", [.flair], optional: true),
        ])

    // MARK: TC

    static let ctHead = NeuroProtocol(
        id: "protocolo-tc-cranio", title: "Protocolo: TC de crânio", modality: "CT", region: .brain,
        slots: [
            slot("parênquima", [.ctBrain], .axial, thick: true),
            slot("pós-contraste", [.ctContrast], .axial, optional: true, thick: true),
            slot("coronal", [.ctBrain, .ctContrast], .coronal, optional: true),
            slot("sagital", [.ctBrain, .ctContrast], .sagittal, optional: true),
            slot("osso", [.ctBone]),
            slot("angio-TC", [.cta], optional: true),
        ])

    static let ctSpine = NeuroProtocol(
        id: "protocolo-tc-coluna", title: "Protocolo: TC de coluna", modality: "CT", region: .spine,
        slots: [
            slot("osso sagital", [.ctBone, .ctBrain], .sagittal),
            slot("osso axial", [.ctBone, .ctBrain], .axial),
            slot("partes moles axial", [.ctBrain, .ctContrast], .axial, optional: true),
            slot("osso coronal", [.ctBone, .ctBrain], .coronal, optional: true),
            slot("partes moles sagital", [.ctBrain, .ctContrast], .sagittal, optional: true),
        ])

    static let ctFace = NeuroProtocol(
        id: "protocolo-tc-face", title: "Protocolo: TC de face", modality: "CT", region: .face,
        slots: [
            slot("osso coronal", [.ctBone, .ctBrain], .coronal),
            slot("osso axial", [.ctBone, .ctBrain], .axial),
            slot("osso sagital", [.ctBone, .ctBrain], .sagittal, optional: true),
            slot("partes moles axial", [.ctContrast, .ctBrain], .axial, optional: true),
            slot("partes moles coronal", [.ctContrast, .ctBrain], .coronal, optional: true),
        ])

    static let ctEars = NeuroProtocol(
        id: "protocolo-tc-ouvidos", title: "Protocolo: TC de ossos temporais", modality: "CT", region: .ears,
        slots: [
            slot("osso axial", [.ctBone, .ctBrain], .axial),
            slot("osso coronal", [.ctBone, .ctBrain], .coronal),
            // Muitos serviços mandam uma série por lado.
            slot("osso axial do outro lado", [.ctBone], .axial, optional: true),
            slot("osso coronal do outro lado", [.ctBone], .coronal, optional: true),
        ])

    static let ctNeck = NeuroProtocol(
        id: "protocolo-tc-pescoco", title: "Protocolo: TC de pescoço", modality: "CT", region: .neck,
        slots: [
            slot("partes moles axial", [.ctContrast, .ctBrain, .cta], .axial, thick: true),
            slot("partes moles coronal", [.ctContrast, .ctBrain], .coronal, optional: true),
            slot("partes moles sagital", [.ctContrast, .ctBrain], .sagittal, optional: true),
            slot("osso", [.ctBone], optional: true),
        ])

    static let ctOrbits = NeuroProtocol(
        id: "protocolo-tc-orbitas", title: "Protocolo: TC de órbitas", modality: "CT", region: .orbits,
        slots: [
            slot("partes moles axial", [.ctContrast, .ctBrain], .axial),
            slot("partes moles coronal", [.ctContrast, .ctBrain], .coronal),
            slot("osso axial", [.ctBone], .axial, optional: true),
            slot("osso coronal", [.ctBone], .coronal, optional: true),
            slot("partes moles sagital", [.ctContrast, .ctBrain], .sagittal, optional: true),
        ])

    static let ctSella = NeuroProtocol(
        id: "protocolo-tc-sela", title: "Protocolo: TC de sela túrcica", modality: "CT", region: .sella,
        slots: [
            slot("coronal", [.ctContrast, .ctBrain], .coronal),
            slot("sagital", [.ctContrast, .ctBrain], .sagittal),
            slot("axial", [.ctContrast, .ctBrain], .axial, optional: true),
            slot("osso", [.ctBone], optional: true),
        ])

    static let ctVessels = NeuroProtocol(
        id: "protocolo-angio-tc", title: "Protocolo: angio-TC", modality: "CT", region: .vessels,
        slots: [
            slot("angio-TC", [.cta, .ctContrast]),
            slot("MIP axial", [.mip], .axial, optional: true),
            slot("MIP coronal", [.mip], .coronal, optional: true),
            slot("MIP sagital", [.mip], .sagittal, optional: true),
            slot("sem contraste", [.ctBrain], .axial, optional: true, thick: true),
        ])

    static let all: [NeuroProtocol] = [mrBrain, mrSpine, mrSella, mrVessels, mrOrbits, mrFace, mrNeck, mrEars,
                                       ctHead, ctSpine, ctFace, ctEars, ctNeck, ctOrbits, ctSella, ctVessels]

    /// Os protocolos de um exame, um por região reconhecida, na ordem do nome do exame.
    static func protocolsFor(study: String?, series: [SeriesInfo]) -> [NeuroProtocol] {
        let images = series.filter { $0.imageCount > 0 }
        let counts = ["MR", "CT"].map { code in (code: code, count: images.filter { $0.modality.uppercased() == code }.count) }
        guard let modality = counts.max(by: { $0.count < $1.count }), modality.count > 0 else { return [] }
        let regions = StudyRegion.regions(study: study, series: images)
        return regions.compactMap { region in
            guard var proto = all.first(where: { $0.modality == modality.code && $0.region == region }) else { return nil }
            proto.otherRegions = Set(regions).subtracting([region])
            return proto
        }
    }

    /// O protocolo da primeira região do exame; `nil` se não for um exame de neuro reconhecido.
    static func protocolFor(study: String?, series: [SeriesInfo]) -> NeuroProtocol? {
        protocolsFor(study: study, series: series).first
    }
}

enum PriorStudies {
    /// O exame mais recente antes do atual que compartilha uma modalidade e uma região.
    static func previous(of current: StudyInfo, among all: [StudyInfo]) -> StudyInfo? {
        newest(comparable(to: current, among: all).filter { isBefore($0, current) })
    }

    /// O exame anterior a citar no laudo: o da mesma modalidade ou, sem ele, outra RM ou TC da mesma região.
    static func mentioned(for current: StudyInfo, among all: [StudyInfo]) -> StudyInfo? {
        previous(of: current, among: all) ?? newest(sameRegion(as: current, among: all).filter { study in
            isBefore(study, current) && !Set(["MR", "CT"]).isDisjoint(with: study.modalities.map { $0.uppercased() })
        })
    }

    /// Os dois exames a pôr lado a lado, sendo `front` o da janela da frente. O mais novo é sempre o atual.
    /// `reading`: exames que estão na tela ou que acabaram de sair dela para dar lugar a `front`.
    static func sides(front: StudyInfo, among all: [StudyInfo], reading: Set<String>) -> (current: StudyInfo, prior: StudyInfo)? {
        let others = comparable(to: front, among: all)
        let newer = others.filter { isBefore(front, $0) }, older = others.filter { isBefore($0, front) }
        // O da frente é o antigo, trazido para comparar com o que se lê.
        if let current = newest(newer.filter { reading.contains($0.uid) }) { return (current, front) }
        if let prior = newest(older.filter { reading.contains($0.uid) }) ?? newest(older) { return (front, prior) }
        return newest(newer).map { ($0, front) }
    }

    /// Dos outros exames do paciente que estão na tela, os que ainda pedem laudo: os do mesmo dia que não são o anterior deste
    /// (cervical e encéfalo, TC e angio-TC), ou do mesmo plantão, e os mais novos. Os mais antigos vieram só para consulta.
    static func pending(besides study: StudyInfo, among others: [StudyInfo]) -> [StudyInfo] {
        let priors = Set(comparable(to: study, among: others).filter { isBefore($0, study) }.map(\.uid))
        return others.filter { other in
            guard other.uid != study.uid, !priors.contains(other.uid), let date = study.date, let its = other.date else { return false }
            return its > date || Calendar.current.isDate(its, inSameDayAs: date) || date.timeIntervalSince(its) < shiftSeconds
        }
    }

    /// O paciente tem outro exame, bem mais novo: este veio para comparar e não está à espera de laudo. Com menos de meio dia
    /// entre eles, os dois são do mesmo plantão, mesmo que a meia-noite fique no meio.
    static func isOld(_ study: StudyInfo, among all: [StudyInfo]) -> Bool {
        guard let date = study.date else { return false }
        return all.contains { other in other.date.map { $0.timeIntervalSince(date) >= shiftSeconds } ?? false }
    }

    private static let shiftSeconds: TimeInterval = 43_200

    /// Dois exames com menos de uma hora entre eles são da mesma sessão (sem e com contraste, por exemplo): nenhum é o anterior.
    private static let sessionSeconds: TimeInterval = 3_600

    private static func isBefore(_ one: StudyInfo, _ other: StudyInfo) -> Bool {
        guard let first = one.date, let second = other.date else { return false }
        return second.timeIntervalSince(first) >= sessionSeconds
    }

    private static func newest(_ studies: [StudyInfo]) -> StudyInfo? {
        studies.max { ($0.date ?? .distantPast) < ($1.date ?? .distantPast) }
    }

    /// Os outros exames da mesma modalidade e região.
    private static func comparable(to study: StudyInfo, among all: [StudyInfo]) -> [StudyInfo] {
        let wanted = Set(study.modalities.map { $0.uppercased() })
        return sameRegion(as: study, among: all).filter { wanted.isEmpty || !wanted.isDisjoint(with: $0.modalities.map { $0.uppercased() }) }
    }

    /// A coluna do mês passado não serve para o encéfalo de hoje, nem a cervical para a lombar.
    private static func sameRegion(as study: StudyInfo, among all: [StudyInfo]) -> [StudyInfo] {
        all.filter { $0.uid != study.uid && StudyRegion.canMatch(study.description ?? "", $0.description ?? "") }
    }

    /// A linha de exames anteriores do laudo, no formato de cada clínica.
    static func line(_ prior: StudyInfo?) -> [ClinicStyle: String] {
        guard let prior, let date = prior.date else {
            return [.dfStar: "Imagens DICOM de exames anteriores indisponíveis.", .sabin: "Exame comparativo: Não disponível."]
        }
        let name = ExamName.text(description: prior.description, modalities: prior.modalities)
        return [.dfStar: "\(name) do dia \(Fmt.date(date)).", .sabin: "Exame comparativo: \(name) de \(Fmt.date(date))."]
    }

    /// O que mais se parece com uma sequência que o exame anterior não tem, na ordem de preferência.
    private static let closest: [SequenceKind: [SequenceKind]] = [
        .t1Contrast: [.t1], .t1: [.t1Contrast], .dynamic: [.t1Contrast], .swi: [.t2Star], .t2Star: [.swi], .adc: [.dwi], .flair: [.t2],
        .t2: [.flair, .stir], .stir: [.t2], .cisternography: [.t2], .ctContrast: [.ctBrain], .ctBrain: [.ctContrast], .ctBone: [.ctBrain],
    ]

    /// As séries do exame anterior que podem corresponder à atual: do mesmo nome ou do mesmo tipo.
    /// `isClosest`: sem nenhuma dessas, as do tipo mais parecido, só no mesmo plano.
    static func candidates(for current: SeriesInfo, in prior: [SeriesInfo], isClosest: Bool = false) -> [SeriesInfo] {
        let kind = SeriesClassifier.classify(current), name = SeriesClassifier.normalize(current.description)
        let images = prior.filter { $0.modality.uppercased() == current.modality.uppercased() && $0.imageCount > 0 }
        guard isClosest else {
            return images.filter {
                SeriesClassifier.normalize($0.description) == name || (kind != .other && kind != .localizer && SeriesClassifier.classify($0) == kind)
            }
        }
        let sides = images.filter { $0.plane != nil && $0.plane == current.plane }
        return (closest[kind] ?? []).map { near in sides.filter { SeriesClassifier.classify($0) == near } }.first { !$0.isEmpty } ?? []
    }

    /// A série do exame anterior que corresponde à série atual: mesmo plano e mesmo tipo e, de
    /// preferência, mesmo nome ou, com outro nome, cortes de leitura ao lado de cortes de leitura, e finos ao lado de finos.
    /// `stretch`: a faixa do corpo procurada, nas coordenadas do anterior; em uma coluna feita em blocos, vem o bloco que a
    /// cobre, seja qual for o nome dele.
    static func counterpart(of current: SeriesInfo, in prior: [SeriesInfo], covering stretch: ClosedRange<Double>? = nil,
                            isClosest: Bool = false) -> SeriesInfo? {
        let name = SeriesClassifier.normalize(current.description), plane = current.plane, isThick = NeuroProtocols.isThick(current)
        func rank(_ s: SeriesInfo) -> [Int] {
            // Plano certo > plano desconhecido > outro plano.
            let planeScore = plane == nil || s.plane == plane ? 2 : (s.plane == nil ? 1 : 0)
            let sameName = SeriesClassifier.normalize(s.description) == name ? 1 : 0, images = min(s.imageCount, 10_000)
            let sameSlice = NeuroProtocols.isThick(s) == isThick ? 1 : 0
            guard let stretch, let own = s.coverage else { return [planeScore, 0, sameName, sameSlice, 0, images] }
            // Quanto os dois trechos têm em comum ou, com sinal trocado, a que distância um fica do outro.
            let shared = min(own.upperBound, stretch.upperBound) - max(own.lowerBound, stretch.lowerBound)
            let half = min(own.upperBound - own.lowerBound, stretch.upperBound - stretch.lowerBound) / 2
            return [planeScore, shared >= half - 8 ? 1 : 0, sameName, sameSlice, Int((shared / 10).rounded()), images]
        }
        return candidates(for: current, in: prior, isClosest: isClosest).max { rank($0).lexicographicallyPrecedes(rank($1)) }
    }
}
