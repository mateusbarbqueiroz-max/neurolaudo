//  NeuroLaudo — busca, no arquivo de uma imagem de cada série, os campos do cabeçalho que o IsiX não informa, e o nome da série.

import Foundation
import IsiXPluginKit

private extension SeriesInfo {
    /// Como o IsiX a descreve. Só daqui: o nome que ele dá é o do protocolo do aparelho, e em muitos exames todas têm o mesmo.
    init(_ s: IsiXSeries) {
        self.init(uid: s.seriesInstanceUID, description: s.seriesDescription ?? "", modality: s.modality ?? "",
                  imageCount: s.imageCount, seriesNumber: s.seriesNumber)
    }
}

@MainActor enum HeaderReader {
    /// Os cabeçalhos já lidos, por série (ou parte dela). O de uma série não muda.
    private static var known: [String: DicomHeader] = [:]
    /// A faixa do corpo de cada série, enquanto ela tiver este número de imagens.
    private static var covered: [String: (count: Int, range: ClosedRange<Double>?)] = [:]

    /// O cabeçalho da imagem do meio da série: a primeira às vezes é um localizador ou um relatório.
    static func header(ofSeries uid: String, database: IsiXDatabase) -> DicomHeader? {
        if let found = known[uid] { return found }
        let found = header(SeriesParts.id(of: uid, database: database), database)
        known[uid] = found
        return found
    }

    private static func header(_ id: String, _ database: IsiXDatabase) -> DicomHeader? {
        if let found = known[id] { return found }
        guard let images = try? database.images(inSeries: id), !images.isEmpty,
              let file = images[images.count / 2].file, let header = read(file) else { return nil }
        if known.count > 2000 { known.removeAll() }
        known[id] = header
        return header
    }

    /// Uma série do banco, com o cabeçalho e o nome que está no arquivo.
    static func info(_ stored: SeriesParts.Stored, database: IsiXDatabase) -> SeriesInfo {
        var info = SeriesInfo(stored.series)
        if info.imageCount > 0 { info.header = header(stored.id, database) }
        if let name = info.header?.seriesDescription { info.description = name }
        return info
    }

    /// A série com este identificador; `nil` se o banco não a tem.
    static func info(ofSeries uid: String, database: IsiXDatabase) throws -> SeriesInfo? {
        try SeriesParts.find(uid, database: database).map { info($0, database: database) }
    }

    /// O nome da série de uma janela.
    static func name(of viewer: IsiXViewer, database: IsiXDatabase?) -> String {
        guard let series = try? viewer.series() else { return "" }
        let header = series.seriesInstanceUID.flatMap { uid in database.flatMap { Self.header(ofSeries: uid, database: $0) } }
        return header?.seriesDescription ?? series.seriesDescription ?? ""
    }

    /// As mesmas séries com a faixa do corpo que cada uma cobre. Consulta todos os cortes de cada série axial: só para a coluna.
    static func measured(_ series: [SeriesInfo], database: IsiXDatabase) -> [SeriesInfo] {
        series.map { item in
            var info = item
            info.coverage = coverage(of: item, database: database)
            return info
        }
    }

    /// No axial, do centro do corte mais baixo ao do mais alto; nos outros planos, o campo da imagem do meio. `nil` se não dá para saber.
    private static func coverage(of series: SeriesInfo, database: IsiXDatabase) -> ClosedRange<Double>? {
        guard let header = series.header, let plane = header.plane else { return nil }
        guard plane == .axial else { return header.heights?.range }
        if let found = covered[series.uid], found.count == series.imageCount { return found.range }
        // O IsiX guarda a altura de um canto de cada corte; num corte inclinado, o centro está em outra.
        let images = (try? database.images(inSeries: SeriesParts.id(of: series.uid, database: database))) ?? []
        let slices = images.compactMap { image in image.sliceLocation.map { (image: image, corner: $0) } }.sorted { $0.corner < $1.corner }
        /// A altura do primeiro corte. A imagem de referência da GE, em outro plano, pode estar na ponta e não conta.
        func height(_ slices: [(image: IsiXDatabaseImage, corner: Double)]) -> Double? {
            for slice in slices.prefix(3) {
                guard let header = slice.image.file.flatMap(read) else { return slice.corner }
                if header.plane == .axial { return header.heights?.center ?? slice.corner }
            }
            return nil
        }
        let ends = [height(slices), height(slices.reversed())].compactMap { $0 }.filter(\.isFinite).sorted()
        let range = ends.count == 2 && (ends[1] > ends[0] || slices.count == 1) ? ends[0]...ends[1] : nil
        if covered.count > 2000 { covered.removeAll() }
        covered[series.uid] = (series.imageCount, range)
        return range
    }

    /// Só o começo do arquivo: o cabeçalho vem antes da imagem.
    static func read(_ file: URL) -> DicomHeader? {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return nil }
        defer { try? handle.close() }
        guard let data = try? handle.read(upToCount: DicomHeader.bytesNeeded) else { return nil }
        return DicomHeader(bytes: [UInt8](data))
    }

    /// As séries de imagem de um exame, com o cabeçalho de cada uma: sem laudos estruturados, entre eles a série em que o IsiX
    /// guarda as linhas desenhadas ("OsiriX ROI SR").
    static func series(inStudy study: String, database: IsiXDatabase) throws -> [SeriesInfo] {
        let images = try database.series(inStudy: study).filter { !ProtocolCommands.nonImageModalities.contains(($0.modality ?? "").uppercased()) }
        return SeriesParts.joined(images, database: database).map { info($0, database: database) }
    }
}
