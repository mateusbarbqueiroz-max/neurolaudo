//  NeuroLaudo — busca, no arquivo de uma imagem de cada série, os campos do cabeçalho que o IsiX não informa.

import Foundation
import IsiXPluginKit

@MainActor enum HeaderReader {
    /// Os cabeçalhos já lidos, por série. O de uma série não muda.
    private static var known: [String: DicomHeader] = [:]
    /// A faixa do corpo de cada série, enquanto ela tiver este número de imagens.
    private static var covered: [String: (count: Int, range: ClosedRange<Double>?)] = [:]

    /// O cabeçalho da imagem do meio da série: a primeira às vezes é um localizador ou um relatório.
    static func header(ofSeries uid: String, database: IsiXDatabase) -> DicomHeader? {
        if let found = known[uid] { return found }
        guard let images = try? database.images(inSeries: uid), !images.isEmpty,
              let file = images[images.count / 2].file, let header = read(file) else { return nil }
        if known.count > 2000 { known.removeAll() }
        known[uid] = header
        return header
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
        let slices = ((try? database.images(inSeries: series.uid)) ?? []).compactMap { image in image.sliceLocation.map { (image: image, corner: $0) } }
        guard let low = slices.min(by: { $0.corner < $1.corner }), let high = slices.max(by: { $0.corner < $1.corner }) else { return nil }
        let ends = [low, high].map { $0.image.file.flatMap(read)?.heights?.center ?? $0.corner }.filter(\.isFinite).sorted()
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
        try database.series(inStudy: study).map(SeriesInfo.init).filter {
            !ProtocolCommands.nonImageModalities.contains($0.modality.uppercased())
        }.map { item in
            var info = item
            if info.imageCount > 0 { info.header = header(ofSeries: item.uid, database: database) }
            return info
        }
    }
}
