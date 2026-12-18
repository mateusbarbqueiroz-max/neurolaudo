//  NeuroLaudo — o comando "Texto para o laudo": mostra as frases das medidas e da
//  volumetria do exame, para copiar e colar no Laudite. Sem interface: o resultado é texto.

import Foundation
import IsiXPluginKit

@MainActor enum ReportCommands {
    static let title = "Texto para o laudo"

    /// O exame de uma série aberta, se o IsiX souber dizer.
    static func study(of viewer: IsiXViewer?) -> String? {
        guard let viewer, viewer.isOpen else { return nil }
        return try? viewer.series().studyInstanceUID
    }

    static let unidentifiedFrontNote = "A janela da frente não tem exame identificado: este é o texto do último exame medido."
    static let notRecordedNote = "Esta medida não entrou no texto para o laudo: o IsiX não informou de que exame é esta série."

    /// O exame do texto: o da série da frente; sem série aberta, ou se a da frente não tiver exame
    /// identificado, o último exame medido (no segundo caso, com um aviso).
    static func textStudy(viewer: IsiXViewer?, store: ReportStore) -> (study: String?, note: String?) {
        if let found = Self.study(of: viewer) { return (found, nil) }
        guard let last = store.lastStudy else { return (nil, nil) }
        return (last, viewer == nil ? nil : unidentifiedFrontNote)
    }

    /// Guarda a frase de uma medida no texto do exame `study`. Sem exame identificado, nada é guardado
    /// e o resultado diz isso; Copiar continua levando só a medida.
    static func record(_ outcome: MeasureOutcome, study: String?, in store: inout ReportStore) -> MeasureOutcome {
        guard let entry = outcome.entry else { return outcome }
        guard let study else {
            var shown = outcome
            shown.copyText = outcome.copyText ?? outcome.text
            shown.text += "\n\n" + notRecordedNote
            return shown
        }
        store.record(entry, study: study)
        return outcome
    }

    /// O texto do exame `study`. Copiar leva só as frases; o resto é para conferir antes de colar.
    static func outcome(study: String?, store: ReportStore, database: IsiXDatabase?, note: String? = nil,
                        style: ClinicStyle = .standard) -> MeasureOutcome {
        guard let study, let book = store.book(for: study), !book.isEmpty else {
            return MeasureOutcome(title: title, text: "Ainda não há medidas deste exame. Faça as medidas (menu Plugins › "
                + "ROI Tools) ou a volumetria e chame este comando de novo. Vale o que foi medido desde que o IsiX foi aberto.",
                copyText: "")
        }
        var notes: [String] = []
        if let label = examLabel(study, database: database) { notes.append("Exame: \(label).") }
        notes.append("Frases no formato das máscaras do \(style.name). Para usar o do \(style.other.name): "
            + "Plugins › ROI Tools › \(clinicToggleTitle).")
        if let note { notes.append(note) }
        notes.append("Vale a última medida de cada tipo feita neste exame desde que o IsiX foi aberto; refaça uma "
            + "medida para trocá-la. Copiar leva só as frases acima.")
        if !book.warnings.isEmpty {
            notes.append("Antes de colar, confira:\n" + book.warnings.map { "• " + $0 }.joined(separator: "\n"))
        }
        let text = book.text(for: style)
        return MeasureOutcome(title: title, text: text + "\n\n" + notes.joined(separator: "\n\n"), copyText: text)
    }

    // MARK: clínica

    static let clinicToggleTitle = "Clínica do texto para o laudo: Sabin ou DF Star"
    /// Guardado no Mac: verdadeiro = Sabin. Sem escolha, vale o DF Star.
    static let clinicSettingsKey = "NeuroLaudoTextoSabin"

    static func clinic(in settings: SettingsStore) -> ClinicStyle {
        settings.bool(forKey: clinicSettingsKey) == true ? .sabin : .dfStar
    }

    /// Troca a clínica e diz qual ficou.
    static func toggleClinic(in settings: SettingsStore) -> MeasureOutcome {
        let now = clinic(in: settings).other
        settings.set(now == .sabin, forKey: clinicSettingsKey)
        return MeasureOutcome(title: "Texto para o laudo", text: "Agora o texto para o laudo segue as máscaras do \(now.name). "
            + "Vale também para as medidas já feitas. Chame este comando de novo para voltar ao \(now.other.name).",
            copyText: "")
    }

    // MARK: painel do ASPECTS

    /// Para onde vai uma mudança no painel do ASPECTS.
    enum AspectsDestination: Equatable, Sendable {
        /// O texto do exame do painel.
        case study(String)
        /// O painel foi aberto sem exame identificado: nada é guardado.
        case noStudy
        /// A janela da frente é de outro exame: nada é guardado, para a pontuação não ir para o exame errado.
        case otherStudyInFront
    }

    /// O painel foi aberto no exame `panel`; `front` é o exame da janela da frente na hora da mudança.
    static func aspectsDestination(panel: String?, front: String?) -> AspectsDestination {
        guard let panel else { return .noStudy }
        if let front, front != panel { return .otherStudyInFront }
        return .study(panel)
    }

    /// O aviso do painel: para que exame vai a pontuação, ou por que ela não foi guardada.
    static func aspectsNote(_ destination: AspectsDestination, label: String?) -> String {
        let exam = label.map { "do exame \($0)" } ?? "do exame em que o painel foi aberto"
        switch destination {
        case .study:
            return "Vai para o texto para o laudo \(exam)."
        case .noStudy:
            return "Nenhum exame identificado: esta pontuação não vai para o texto para o laudo (Copiar frase funciona). "
                + "Para guardá-la, abra uma série do exame e chame o ASPECTS de novo."
        case .otherStudyInFront:
            return "A janela da frente é de outro exame: esta mudança não foi guardada. O painel é \(exam); "
                + "para pontuar o outro exame, chame o ASPECTS de novo com ele na frente."
        }
    }

    /// Descrição e data do exame, para conferir que o texto é do exame certo. Sem dados do paciente.
    static func examLabel(_ study: String, database: IsiXDatabase?) -> String? {
        guard let database, let found = try? database.study(withInstanceUID: study) else { return nil }
        let description = (found.studyDescription ?? "").trimmingCharacters(in: .whitespaces)
        let parts = [description.isEmpty ? (found.modalities.isEmpty ? "" : found.modalities.joined(separator: "/")) : description,
                     found.studyDate.map { "de " + Fmt.date($0) } ?? ""].filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }
}
