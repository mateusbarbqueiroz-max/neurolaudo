//  NeuroLaudo — de quem é um exame, e qual exame do PACS é o anterior do que se lê. Cálculo puro.

import Foundation

/// Quem é o paciente de um exame. Clínicas diferentes podem dar o mesmo número a pessoas diferentes.
struct PatientIdentity: Equatable, Sendable {
    var id: String
    var name = ""
    var birthDate: Date?

    /// O mesmo número e, para confirmar, o mesmo nascimento ou o mesmo nome. Sem nada para conferir, basta o número.
    func isSame(as other: PatientIdentity) -> Bool {
        guard !number.isEmpty, number == other.number else { return false }
        let birth = birthDate.flatMap { mine in other.birthDate.map { Calendar.current.isDate(mine, inSameDayAs: $0) } }
        let name = words.isEmpty || other.words.isEmpty ? nil : words == other.words
        return birth == true || name == true || (birth == nil && name == nil)
    }

    private var number: String { id.trimmingCharacters(in: .whitespaces).uppercased() }

    /// As palavras do nome, sem acentos e em qualquer ordem: «SILVA^MARIA» e «Maria Silva» são o mesmo nome.
    private var words: Set<Substring> { Set(SeriesClassifier.normalize(name).split(separator: " ")) }
}

/// Um exame que um servidor da lista do IsiX diz ter.
struct RemoteStudy: Equatable, Sendable {
    var info: StudyInfo
    var patient: PatientIdentity
    /// O nome do servidor na lista do IsiX.
    var server: String

    /// `values`: a resposta do servidor, pelo nome de cada campo. `nil` se falta o identificador do exame.
    init?(_ values: [String: String], server: String) {
        func text(_ key: String) -> String { (values[key] ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        guard !text("StudyInstanceUID").isEmpty else { return nil }
        let description = text("StudyDescription")
        var modalities = text("ModalitiesInStudy").split(whereSeparator: { "\\/, ".contains($0) }).map { $0.uppercased() }
        if modalities.isEmpty { modalities = Self.modality(in: description).map { [$0] } ?? [] }
        info = StudyInfo(uid: text("StudyInstanceUID"), date: Self.date(text("StudyDate"), text("StudyTime")), modalities: modalities,
                         description: description)
        patient = PatientIdentity(id: text("PatientID"), name: text("PatientName"), birthDate: Self.date(text("PatientBirthDate")))
        self.server = server
    }

    /// Nem todo servidor diz a modalidade; o nome do exame costuma dizer.
    private static func modality(in description: String) -> String? {
        let words = Set(SeriesClassifier.normalize(description).split(separator: " ").map(String.init))
        if !words.isDisjoint(with: ["RM", "RMN", "MR", "MRI", "RESSONANCIA", "ANGIORRESSONANCIA", "ANGIORM"]) { return "MR" }
        return words.isDisjoint(with: ["TC", "CT", "TOMOGRAFIA", "ANGIOTOMOGRAFIA", "ANGIOTC"]) ? nil : "CT"
    }

    /// AAAAMMDD, também com pontos, e HHMMSS.
    private static func date(_ day: String, _ time: String = "") -> Date? {
        let digits = day.filter(\.isNumber), clock = time.prefix { $0 != "." }.filter(\.isNumber)
        guard digits.count == 8, let year = Int(digits.prefix(4)), let month = Int(digits.dropFirst(4).prefix(2)),
              let day = Int(digits.suffix(2)), (1...12).contains(month), (1...31).contains(day) else { return nil }
        func part(_ start: Int) -> Int { Int(clock.dropFirst(start).prefix(2)) ?? 0 }
        return Calendar.current.date(from: DateComponents(year: year, month: month, day: day, hour: part(0), minute: part(2), second: part(4)))
    }
}

enum RemotePriors {
    /// O exame anterior que vale trazer do PACS: o último comparável do mesmo paciente, se ele não está neste Mac.
    static func best(for current: StudyInfo, patient: PatientIdentity, found: [RemoteStudy], local: [StudyInfo]) -> RemoteStudy? {
        let here = Set(local.map(\.uid))
        let mine = found.filter { $0.patient.isSame(as: patient) && !here.contains($0.info.uid) }
        guard let prior = PriorStudies.previous(of: current, among: mine.map(\.info) + local) else { return nil }
        return mine.first { $0.info.uid == prior.uid }
    }
}

/// O link do IsiX que traz um exame do PACS sem abri-lo nem fechar o que está na tela.
enum RetrieveLink {
    static func url(study: String, server: String) -> URL? {
        let plain = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._")
        guard let name = server.addingPercentEncoding(withAllowedCharacters: plain),
              let uid = study.addingPercentEncoding(withAllowedCharacters: plain) else { return nil }
        return URL(string: "isix://?methodName=Retrieve&retrieveOnlyIfNeeded=yes&serverName=\(name)&filterKey=StudyInstanceUID&filterValue=\(uid)")
    }
}
