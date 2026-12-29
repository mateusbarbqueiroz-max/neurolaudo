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
            slot("T2 sagital", [.t2], .sagittal),
            slot("T1 sagital", [.t1], .sagittal),
            slot("STIR sagital", [.stir], .sagittal),
            slot("T2 axial", [.t2, .stir], .axial),
            slot("T2* axial", [.t2Star], .axial, optional: true),
            slot("T1 axial", [.t1], .axial, optional: true),
            slot("T1 sagital pós-contraste", [.t1Contrast], .sagittal, optional: true),
            slot("T1 axial pós-contraste", [.t1Contrast], .axial, optional: true),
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
            slot("partes moles axial", [.ctContrast, .ctBrain], .axial, thick: true),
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

    /// Pontuação de uma série para ocupar uma posição: maior é melhor.
    private static func rank(_ s: SeriesInfo, kindIndex: Int, slot: ProtocolSlot) -> [Int] {
        let plane = s.plane
        // 1º o plano pedido (ou o axial, se a posição não pede plano); 2º o tipo preferido; 3º a espessura de
        // leitura, onde importa; 4º mais imagens; 5º número de série menor.
        let rightPlane = plane == (slot.plane ?? .axial) ? 1 : 0
        let thick = slot.prefersThick && isThick(s) ? 1 : 0
        let order = slot.plane == nil ? [-kindIndex, rightPlane] : [rightPlane, -kindIndex]
        return order + [thick, min(s.imageCount, 10_000), -(s.seriesNumber ?? 0)]
    }

    /// Corte grosso, de leitura. Sem a espessura no cabeçalho, julga pelo número de imagens.
    private static func isThick(_ s: SeriesInfo) -> Bool {
        s.header?.sliceThicknessMM.map { $0 >= 2.5 } ?? (s.imageCount <= 80)
    }

    /// Para cada posição do protocolo, a melhor série ainda não usada.
    static func select(_ proto: NeuroProtocol, from series: [SeriesInfo]) -> ProtocolSelection {
        var remaining = series.filter { $0.modality.uppercased() == proto.modality && $0.imageCount > 0 && !belongsElsewhere($0, proto) }
        var chosen: [SeriesInfo] = []
        var labels: [String] = []
        var missing: [String] = []
        for slot in proto.slots {
            var best: (index: Int, rank: [Int])?
            for (i, s) in remaining.enumerated() {
                guard let kindIndex = slot.kindIndex(of: s) else { continue }
                let r = rank(s, kindIndex: kindIndex, slot: slot)
                if best == nil || best!.rank.lexicographicallyPrecedes(r) { best = (i, r) }
            }
            if let best {
                chosen.append(remaining.remove(at: best.index))
                labels.append(slot.label)
            } else if !slot.isOptional {
                missing.append(slot.label)
            }
        }
        return ProtocolSelection(series: chosen, missing: missing, labels: labels)
    }

    /// Num exame de duas regiões, a série que se diz de outra delas.
    private static func belongsElsewhere(_ s: SeriesInfo, _ proto: NeuroProtocol) -> Bool {
        guard !proto.otherRegions.isEmpty else { return false }
        let hint = StudyRegion.found(in: s.description).first ?? StudyRegion.bodyPart(s.header?.bodyPart)
        return hint.map { $0 != proto.region && proto.otherRegions.contains($0) } ?? false
    }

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
    /// (cervical e encéfalo, TC e angio-TC) e os mais novos. Os mais antigos vieram só para consulta.
    static func pending(besides study: StudyInfo, among others: [StudyInfo]) -> [StudyInfo] {
        let priors = Set(comparable(to: study, among: others).filter { isBefore($0, study) }.map(\.uid))
        return others.filter { other in
            guard other.uid != study.uid, !priors.contains(other.uid), let date = study.date, let its = other.date else { return false }
            return its > date || Calendar.current.isDate(its, inSameDayAs: date)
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

    /// A série do exame anterior que corresponde à série atual: mesmo plano e mesmo tipo e, de
    /// preferência, mesmo nome.
    static func counterpart(of current: SeriesInfo, in prior: [SeriesInfo]) -> SeriesInfo? {
        let kind = SeriesClassifier.classify(current)
        let name = SeriesClassifier.normalize(current.description)
        let plane = current.plane
        let candidates = prior.filter { s in
            guard s.modality.uppercased() == current.modality.uppercased(), s.imageCount > 0 else { return false }
            return SeriesClassifier.normalize(s.description) == name
                || (kind != .other && kind != .localizer && SeriesClassifier.classify(s) == kind)
        }
        func rank(_ s: SeriesInfo) -> [Int] {
            // Plano certo > plano desconhecido > outro plano.
            let planeScore = plane == nil || s.plane == plane ? 2 : (s.plane == nil ? 1 : 0)
            return [planeScore, SeriesClassifier.normalize(s.description) == name ? 1 : 0, min(s.imageCount, 10_000)]
        }
        return candidates.max { rank($0).lexicographicallyPrecedes(rank($1)) }
    }
}
