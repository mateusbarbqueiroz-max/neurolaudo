//  IMITAÇÃO do IsiXPluginKit, só para conferir e testar o complemento em Linux.
//
//  O IsiXPluginKit de verdade é um framework de macOS (plugin/SDK). Este arquivo
//  repete, à mão, as assinaturas públicas que o NeuroLaudo usa, copiadas de
//  SDK/IsiXPluginKit.framework/.../arm64-apple-macos.swiftinterface (kit 1.0.0),
//  com um comportamento em memória para os testes. NÃO entra no complemento.
//
//  Tudo o que só existe aqui (e não no kit de verdade) tem "stub" no nome:
//  o código do complemento nunca pode usar esses membros.

import Foundation

// MARK: - Substitutos de tipos do AppKit (só Linux)

public final class NSWindow: @unchecked Sendable {
    public init() {}
}

/// Onde o complemento desenha. Aqui não há desenho: os testes conferem os textos.
public final class CGContext: @unchecked Sendable {
    public init(stub: Void = ()) {}
}

public enum NSEvent {
    public struct ModifierFlags: OptionSet, Sendable {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }
        public static let shift = ModifierFlags(rawValue: 1 << 17)
        public static let control = ModifierFlags(rawValue: 1 << 18)
        public static let option = ModifierFlags(rawValue: 1 << 19)
        public static let command = ModifierFlags(rawValue: 1 << 20)
    }
}

// MARK: - Comandos

public struct IsiXCommand: Hashable, Sendable {
    public enum Placement: Hashable, Sendable {
        case imageFilters
        case roiTools
        case database
        case other
        case report
    }

    public enum Requirement: Hashable, Sendable {
        case none
        case viewer
    }

    public var id: String
    public var title: String
    public var placement: Placement
    public var requirement: Requirement
    public var shortcut: IsiXKeyboardShortcut?

    public init(id: String, title: String, placement: Placement = .other, requirement: Requirement = .none) {
        self.init(id: id, title: title, placement: placement, requirement: requirement, shortcut: nil)
    }

    public init(id: String, title: String, placement: Placement = .other, requirement: Requirement = .none,
                shortcut: IsiXKeyboardShortcut?) {
        self.id = id
        self.title = title
        self.placement = placement
        self.requirement = requirement
        self.shortcut = shortcut
    }
}

/// O atalho que o complemento sugere para um comando; o usuário pode trocá-lo nos ajustes do IsiX.
public struct IsiXKeyboardShortcut: Hashable, Sendable {
    public struct Modifiers: OptionSet, Hashable, Sendable {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }
        public static let command = Modifiers(rawValue: 1)
        public static let shift = Modifiers(rawValue: 2)
        public static let option = Modifiers(rawValue: 4)
        public static let control = Modifiers(rawValue: 8)
    }

    public var key: String
    public var modifiers: Modifiers

    public init(_ key: Character, modifiers: Modifiers = .command) {
        self.key = String(key)
        self.modifiers = modifiers
    }
}

@MainActor public final class IsiXCommandInvocation {
    public let command: IsiXCommand
    public let viewer: IsiXViewer?
    public let parentWindow: NSWindow?

    public init(stubCommand: IsiXCommand, viewer: IsiXViewer?, parentWindow: NSWindow? = nil) {
        self.command = stubCommand
        self.viewer = viewer
        self.parentWindow = parentWindow
    }
}

// MARK: - Geometria e imagem

public struct IsiXVector3: Hashable, Sendable {
    public var x: Double
    public var y: Double
    public var z: Double

    public init(x: Double, y: Double, z: Double) {
        self.x = x
        self.y = y
        self.z = z
    }

    public static func + (a: IsiXVector3, b: IsiXVector3) -> IsiXVector3 { IsiXVector3(x: a.x + b.x, y: a.y + b.y, z: a.z + b.z) }
    public static func - (a: IsiXVector3, b: IsiXVector3) -> IsiXVector3 { IsiXVector3(x: a.x - b.x, y: a.y - b.y, z: a.z - b.z) }
    public static func * (a: IsiXVector3, s: Double) -> IsiXVector3 { IsiXVector3(x: a.x * s, y: a.y * s, z: a.z * s) }
    public func dot(_ b: IsiXVector3) -> Double { x * b.x + y * b.y + z * b.z }
    public func cross(_ b: IsiXVector3) -> IsiXVector3 {
        IsiXVector3(x: y * b.z - z * b.y, y: z * b.x - x * b.z, z: x * b.y - y * b.x)
    }
    public var length: Double { dot(self).squareRoot() }
}

public struct IsiXPixelPoint: Hashable, Sendable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public struct IsiXImageGeometry: Hashable, Sendable {
    public var columns: Int
    public var rows: Int
    public var columnSpacing: Double
    public var rowSpacing: Double
    public var imagePosition: IsiXVector3
    public var rowDirection: IsiXVector3
    public var columnDirection: IsiXVector3
    public var sliceThickness: Double
    public var sliceInterval: Double
    public var sliceLocation: Double

    public init(columns: Int, rows: Int, columnSpacing: Double, rowSpacing: Double, imagePosition: IsiXVector3,
                rowDirection: IsiXVector3, columnDirection: IsiXVector3, sliceThickness: Double, sliceInterval: Double,
                sliceLocation: Double) {
        self.columns = columns
        self.rows = rows
        self.columnSpacing = columnSpacing
        self.rowSpacing = rowSpacing
        self.imagePosition = imagePosition
        self.rowDirection = rowDirection
        self.columnDirection = columnDirection
        self.sliceThickness = sliceThickness
        self.sliceInterval = sliceInterval
        self.sliceLocation = sliceLocation
    }

    public var normal: IsiXVector3 { rowDirection.cross(columnDirection) }

    public func patientPoint(of point: IsiXPixelPoint) -> IsiXVector3 {
        imagePosition + rowDirection * (point.x * columnSpacing) + columnDirection * (point.y * rowSpacing)
    }

    public func pixelPoint(of point: IsiXVector3) -> IsiXPixelPoint {
        let d = point - imagePosition
        return IsiXPixelPoint(x: d.dot(rowDirection) / columnSpacing, y: d.dot(columnDirection) / rowSpacing)
    }
}

public struct IsiXImageAttributes: Hashable, Sendable {
    public var modality: String?
    public var studyInstanceUID: String?
    public var seriesInstanceUID: String?
    public var sopInstanceUID: String?
    public var echoTime: Double?
    public var repetitionTime: Double?
    public var acquisitionDate: Date?
    public var rescaleSlope: Double
    public var rescaleIntercept: Double
    public var isSUV: Bool

    public init(modality: String? = nil, studyInstanceUID: String? = nil, seriesInstanceUID: String? = nil,
                sopInstanceUID: String? = nil, echoTime: Double? = nil, repetitionTime: Double? = nil,
                acquisitionDate: Date? = nil, rescaleSlope: Double = 1, rescaleIntercept: Double = 0, isSUV: Bool = false) {
        self.modality = modality
        self.studyInstanceUID = studyInstanceUID
        self.seriesInstanceUID = seriesInstanceUID
        self.sopInstanceUID = sopInstanceUID
        self.echoTime = echoTime
        self.repetitionTime = repetitionTime
        self.acquisitionDate = acquisitionDate
        self.rescaleSlope = rescaleSlope
        self.rescaleIntercept = rescaleIntercept
        self.isSUV = isSUV
    }
}

// MARK: - Pixels e imagens

public struct IsiXPixelBuffer<Sample>: Sendable, Equatable where Sample: Equatable, Sample: Sendable {
    public let width: Int
    public let height: Int
    public let channels: Int
    public private(set) var samples: [Sample]

    public init(width: Int, height: Int, channels: Int = 1, samples: [Sample]) throws {
        guard width > 0, height > 0, channels > 0, samples.count == width * height * channels else {
            throw IsiXPluginError.dimensionMismatch
        }
        self.width = width
        self.height = height
        self.channels = channels
        self.samples = samples
    }

    public subscript(column: Int, row: Int, channel: Int = 0) -> Sample {
        get { samples[(row * width + column) * channels + channel] }
        set { samples[(row * width + column) * channels + channel] = newValue }
    }
}

public enum IsiXPixelData: Sendable, Equatable {
    case float32(IsiXPixelBuffer<Float>)
    case rgba8(IsiXPixelBuffer<UInt8>)
}

public struct IsiXImageVersion: Hashable, Sendable {
    public let viewer: IsiXViewerID
    public let slice: Int
    public let phase: Int
}

public struct IsiXImage: Sendable {
    public let version: IsiXImageVersion
    public let geometry: IsiXImageGeometry
    public let attributes: IsiXImageAttributes
    public let pixels: IsiXPixelData

    public var viewerID: IsiXViewerID { version.viewer }
    public var slice: Int { version.slice }
    public var phase: Int { version.phase }
    public var scalarPixels: IsiXPixelBuffer<Float>? {
        if case .float32(let buffer) = pixels { return buffer }
        return nil
    }
}

public struct IsiXWindowLevel: Hashable, Sendable {
    public var center: Double
    public var width: Double

    public init(center: Double, width: Double) {
        self.center = center
        self.width = width
    }
}

public struct IsiXSeriesSummary: Hashable, Sendable {
    public var sliceCount: Int
    public var phaseCount: Int
    public var currentSlice: Int
    public var currentPhase: Int
    public var studyInstanceUID: String?
    public var seriesInstanceUID: String?
    public var seriesDescription: String?
    public var modality: String?

    public init(stubSliceCount: Int, currentSlice: Int = 0, studyInstanceUID: String?, seriesInstanceUID: String?,
                seriesDescription: String?, modality: String?) {
        self.sliceCount = stubSliceCount
        self.phaseCount = 1
        self.currentSlice = currentSlice
        self.currentPhase = 0
        self.studyInstanceUID = studyInstanceUID
        self.seriesInstanceUID = seriesInstanceUID
        self.seriesDescription = seriesDescription
        self.modality = modality
    }
}

public struct IsiXViewerID: Hashable, Sendable, CustomStringConvertible {
    public let rawValue: UUID
    public var description: String { rawValue.uuidString }

    public init(stubRawValue: UUID = UUID()) { rawValue = stubRawValue }
}

public struct IsiXSlicePosition: Hashable, Sendable {
    public var slice: Int
    public var phase: Int

    public init(slice: Int, phase: Int) {
        self.slice = slice
        self.phase = phase
    }
}

// MARK: - ROIs

public struct IsiXROIID: Hashable, Sendable, CustomStringConvertible {
    public let rawValue: UUID
    public var description: String { rawValue.uuidString }

    public init(stubRawValue: UUID = UUID()) { rawValue = stubRawValue }
}

public enum IsiXROIKind: Hashable, Sendable {
    case point
    case line
    case rectangle
    case oval
    case polygon
    case polyline
    case angle
    case text
    case brush
    case other
}

public struct IsiXROI: Hashable, Sendable {
    public var id: IsiXROIID
    public var kind: IsiXROIKind
    public var name: String
    public var comment: String
    public var slice: Int
    public var phase: Int
    public var points: [IsiXPixelPoint]
    public var patientPoints: [IsiXVector3]
    public var isSelected: Bool
    public var showsTextBox: Bool

    public init(stubKind: IsiXROIKind, name: String, slice: Int, points: [IsiXPixelPoint], patientPoints: [IsiXVector3],
                isSelected: Bool = false) {
        self.id = IsiXROIID()
        self.kind = stubKind
        self.name = name
        self.comment = ""
        self.slice = slice
        self.phase = 0
        self.points = points
        self.patientPoints = patientPoints
        self.isSelected = isSelected
        self.showsTextBox = true
    }
}

public struct IsiXROIUpdate: Hashable, Sendable {
    public var points: [IsiXPixelPoint]?
    public var kind: IsiXROIKind?
    public var name: String?
    public var comment: String?
    public var isSelected: Bool?
    public var showsTextBox: Bool?

    public init(points: [IsiXPixelPoint]? = nil, kind: IsiXROIKind? = nil, name: String? = nil, comment: String? = nil,
                isSelected: Bool? = nil, showsTextBox: Bool? = nil) {
        self.points = points
        self.kind = kind
        self.name = name
        self.comment = comment
        self.isSelected = isSelected
        self.showsTextBox = showsTextBox
    }
}

public struct IsiXROIDraft: Hashable, Sendable {
    public var kind: IsiXROIKind
    public var points: [IsiXPixelPoint]
    public var name: String?
    public var slice: Int?
    public var phase: Int?

    public init(kind: IsiXROIKind, points: [IsiXPixelPoint], name: String? = nil, slice: Int? = nil, phase: Int? = nil) {
        self.kind = kind
        self.points = points
        self.name = name
        self.slice = slice
        self.phase = phase
    }
}

public struct IsiXROIStatistics: Hashable, Sendable {
    public var mean: Double
    public var standardDeviation: Double
    public var minimum: Double
    public var maximum: Double
    public var sum: Double
    public var area: Double?
    public var length: Double?

    init(mean: Double, standardDeviation: Double, minimum: Double, maximum: Double, sum: Double, area: Double?, length: Double?) {
        self.mean = mean; self.standardDeviation = standardDeviation; self.minimum = minimum; self.maximum = maximum
        self.sum = sum; self.area = area; self.length = length
    }

    /// Só do stub: a média, o desvio padrão e a área (mm²).
    public init(stubMean mean: Double, deviation: Double, area: Double) {
        self.init(mean: mean, standardDeviation: deviation, minimum: mean - 2 * deviation, maximum: mean + 2 * deviation, sum: 0, area: area, length: nil)
    }
}

// MARK: - Erros

public struct IsiXCapability: RawRepresentable, Hashable, Sendable, CustomStringConvertible {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public var description: String { rawValue }

    public static let viewerRead = IsiXCapability(rawValue: "viewer.read")
    public static let viewerMPR = IsiXCapability(rawValue: "viewer.mpr")
    public static let viewerWrite = IsiXCapability(rawValue: "viewer.write")
    public static let roi = IsiXCapability(rawValue: "roi")
    public static let databaseRead = IsiXCapability(rawValue: "database.read")
    public static let databaseImport = IsiXCapability(rawValue: "database.import")
    public static let databaseWrite = IsiXCapability(rawValue: "database.write")
    public static let networkSend = IsiXCapability(rawValue: "network.send")
    public static let networkQuery = IsiXCapability(rawValue: "network.query")
    public static let xmlRPC = IsiXCapability(rawValue: "xmlrpc")
}

public enum IsiXPluginError: Error, Sendable, Equatable {
    case viewerClosed
    case capabilityNotDeclared(IsiXCapability)
    case pluginInactive
    case sliceOutOfRange(Int)
    case phaseOutOfRange(Int)
    case staleImage
    case dimensionMismatch
    case roiNotFound
    case unsupportedROIKind(IsiXROIKind)
    case invalidROI(String)
    case invalidCommand(String)
    case commandAlreadyRegistered(String)
    case noDatabase
    case hostFailure(String)
    case notFound(String)
    case invalidValue(String)
    case nodeNotConfigured(String)
    case networkFailure(String)
}

extension IsiXPluginError: LocalizedError {
    public var errorDescription: String? { "IsiXPluginError: \(self)" }
}

// MARK: - Rede

public struct IsiXDICOMNode: Hashable, Sendable {
    public var id: String
    public var name: String
    public var aeTitle: String
    public var host: String
    public var port: Int
    public var usesTLS: Bool
    public var acceptsSend: Bool
    public var acceptsQuery: Bool

    public init(stubName: String, acceptsQuery: Bool = true) {
        id = "no-" + stubName
        name = stubName
        aeTitle = stubName.uppercased()
        host = "127.0.0.1"
        port = 11112
        usesTLS = false
        acceptsSend = true
        self.acceptsQuery = acceptsQuery
    }
}

public enum IsiXQueryLevel: String, Hashable, Sendable { case study, series, worklist }

public struct IsiXNetworkQuery: Hashable, Sendable {
    public var level: IsiXQueryLevel
    public var patientName: String?
    public var patientID: String?
    public var accessionNumber: String?
    public var studyInstanceUID: String?
    public var modality: String?
    public var description: String?
    public var dateFrom: Date?
    public var dateTo: Date?
    public var scheduledStationAETitle: String?
    public var limit: Int?

    public init(level: IsiXQueryLevel, patientName: String? = nil, patientID: String? = nil, accessionNumber: String? = nil,
                studyInstanceUID: String? = nil, modality: String? = nil, description: String? = nil, dateFrom: Date? = nil,
                dateTo: Date? = nil, scheduledStationAETitle: String? = nil, limit: Int? = nil) {
        self.level = level
        self.patientName = patientName
        self.patientID = patientID
        self.accessionNumber = accessionNumber
        self.studyInstanceUID = studyInstanceUID
        self.modality = modality
        self.description = description
        self.dateFrom = dateFrom
        self.dateTo = dateTo
        self.scheduledStationAETitle = scheduledStationAETitle
        self.limit = limit
    }
}

public struct IsiXQueryMatch: Hashable, Sendable {
    public var level: IsiXQueryLevel
    public var values: [String: String]
    public subscript(keyword: String) -> String? { values[keyword] }

    public init(stubValues: [String: String], level: IsiXQueryLevel = .study) {
        values = stubValues
        self.level = level
    }
}

public final class IsiXNetwork: @unchecked Sendable {
    private let lock = NSLock()
    private var servers: [(node: IsiXDICOMNode, answer: [IsiXQueryMatch]?)] = []
    private var delays: [String: Double] = [:]
    private var asked: [(node: String, query: IsiXNetworkQuery)] = []

    /// Só do stub: um servidor da lista do IsiX e o que ele tem; `nil`: ele não responde. A espera, como a do kit, não se cancela.
    public func stubAdd(_ node: IsiXDICOMNode, answer: [IsiXQueryMatch]?, seconds: Double = 0) {
        lock.lock(); defer { lock.unlock() }
        servers.append((node, answer))
        delays[node.id] = seconds
    }

    /// Só do stub: as perguntas feitas.
    public var stubQueries: [(node: String, query: IsiXNetworkQuery)] {
        lock.lock(); defer { lock.unlock() }
        return asked
    }

    public func nodes() throws -> [IsiXDICOMNode] {
        lock.lock(); defer { lock.unlock() }
        return servers.map(\.node)
    }

    public func find(_ query: IsiXNetworkQuery, on nodeID: String) throws -> [IsiXQueryMatch] {
        lock.lock(); defer { lock.unlock() }
        asked.append((nodeID, query))
        guard let server = servers.first(where: { $0.node.id == nodeID }) else { throw IsiXPluginError.nodeNotConfigured(nodeID) }
        guard let answer = server.answer else { throw IsiXPluginError.networkFailure("sem resposta") }
        return answer.filter {
            $0.level == query.level && (query.patientID == nil || $0["PatientID"] == query.patientID)
                && (query.studyInstanceUID == nil || $0["StudyInstanceUID"] == query.studyInstanceUID)
        }
    }

    public func find(_ query: IsiXNetworkQuery, on nodeID: String) async throws -> [IsiXQueryMatch] {
        let seconds = stubDelay(nodeID)
        if seconds > 0 { await withCheckedContinuation { done in DispatchQueue.global().asyncAfter(deadline: .now() + seconds) { done.resume() } } }
        return try stubFind(query, nodeID)
    }

    private func stubDelay(_ nodeID: String) -> Double {
        lock.lock(); defer { lock.unlock() }
        return delays[nodeID] ?? 0
    }

    private func stubFind(_ query: IsiXNetworkQuery, _ nodeID: String) throws -> [IsiXQueryMatch] { try find(query, on: nodeID) }
}

// MARK: - Eventos e entrada

public enum IsiXROIChange: Hashable, Sendable {
    case added, modified, removed, selected
}

public struct IsiXDatabaseImage: Hashable, Sendable {
    public var sopInstanceUID: String
    public var seriesInstanceUID: String
    public var studyInstanceUID: String
    public var instanceNumber: Int?
    public var frame: Int
    public var numberOfFrames: Int
    public var file: URL?
    public var modality: String?
    public var columns: Int
    public var rows: Int
    public var sliceLocation: Double?

    public init(stubSOP: String, series: String, study: String, modality: String? = nil) {
        sopInstanceUID = stubSOP
        seriesInstanceUID = series
        studyInstanceUID = study
        instanceNumber = nil
        frame = 0
        numberOfFrames = 1
        file = nil
        self.modality = modality
        columns = 256
        rows = 256
    }
}

public struct IsiXImagesAdded: Hashable, Sendable {
    public var images: [IsiXDatabaseImage]
    public var sopInstanceUIDsByCallingAETitle: [String: [String]]
    public var isComplete: Bool

    public init(stubImages: [IsiXDatabaseImage], byCallingAETitle: [String: [String]] = [:], isComplete: Bool) {
        images = stubImages
        sopInstanceUIDsByCallingAETitle = byCallingAETitle
        self.isComplete = isComplete
    }
}

public enum IsiXEvent: Hashable, Sendable {
    case viewerOpened(IsiXViewerID)
    case viewerWillClose(IsiXViewerID)
    case sliceChanged(IsiXViewerID, IsiXSlicePosition)
    case roiChanged(IsiXViewerID, IsiXROIID, IsiXROIChange)
    case imagesAdded(IsiXImagesAdded)
}

public struct IsiXEventKinds: OptionSet, Hashable, Sendable {
    public let rawValue: UInt32
    public init(rawValue: UInt32) { self.rawValue = rawValue }
    public static let viewerOpened = IsiXEventKinds(rawValue: 1 << 0)
    public static let viewerWillClose = IsiXEventKinds(rawValue: 1 << 1)
    public static let sliceChanged = IsiXEventKinds(rawValue: 1 << 2)
    public static let roiChanged = IsiXEventKinds(rawValue: 1 << 3)
    public static let imagesAdded = IsiXEventKinds(rawValue: 1 << 4)
    public static let all: IsiXEventKinds = [.viewerOpened, .viewerWillClose, .sliceChanged, .roiChanged, .imagesAdded]
}

public final class IsiXObservation: @unchecked Sendable {
    private var active = true
    public var isActive: Bool { active }
    public func invalidate() { active = false }
    public init(stub: Void = ()) {}
}

public struct IsiXViewerInput: Sendable {
    public enum Kind: Hashable, Sendable {
        case mouseDown
        case mouseDragged
        case mouseUp
        case keyDown
    }

    public let kind: Kind
    public let viewerID: IsiXViewerID
    public let position: IsiXSlicePosition
    public let location: IsiXPixelPoint
    public let locationInWindow: CGPoint
    public let windowNumber: Int
    public let modifierFlags: NSEvent.ModifierFlags
    public let timestamp: TimeInterval
    public let clickCount: Int
    public let characters: String?
    public let keyCode: UInt16?

    public init(kind: Kind, viewerID: IsiXViewerID, position: IsiXSlicePosition, location: IsiXPixelPoint,
                locationInWindow: CGPoint = .zero, windowNumber: Int = 0, modifierFlags: NSEvent.ModifierFlags = [],
                timestamp: TimeInterval = 0, clickCount: Int = 0, characters: String? = nil, keyCode: UInt16? = nil) {
        self.kind = kind
        self.viewerID = viewerID
        self.position = position
        self.location = location
        self.locationInWindow = locationInWindow
        self.windowNumber = windowNumber
        self.modifierFlags = modifierFlags
        self.timestamp = timestamp
        self.clickCount = clickCount
        self.characters = characters
        self.keyCode = keyCode
    }
}

public struct IsiXInputKinds: OptionSet, Hashable, Sendable {
    public let rawValue: UInt32
    public init(rawValue: UInt32) { self.rawValue = rawValue }
    public static let mouseDown = IsiXInputKinds(rawValue: 1 << 0)
    public static let mouseDragged = IsiXInputKinds(rawValue: 1 << 1)
    public static let mouseUp = IsiXInputKinds(rawValue: 1 << 2)
    public static let keyDown = IsiXInputKinds(rawValue: 1 << 3)
    public static let all: IsiXInputKinds = [.mouseDown, .mouseDragged, .mouseUp, .keyDown]
}

// MARK: - Visualizador

@MainActor public final class IsiXViewer {
    public nonisolated let id: IsiXViewerID

    // Estado em memória, só do stub.
    public var stubSeries: IsiXSeriesSummary
    public var stubGeometry: IsiXImageGeometry
    public var stubROIs: [IsiXROI] = []
    public var stubWindowLevel = IsiXWindowLevel(center: 40, width: 400)
    public var stubIsOpen = true
    /// Cortes com geometria e pixels próprios (só do stub). Vazio: todos os cortes usam `stubGeometry`.
    public var stubSlices: [(geometry: IsiXImageGeometry, pixels: IsiXPixelData)] = []
    /// Tempo de eco e de repetição das imagens, em ms (só do stub).
    public var stubEchoTime: Double?
    public var stubRepetitionTime: Double?

    public init(stubSeries: IsiXSeriesSummary, geometry: IsiXImageGeometry) {
        self.id = IsiXViewerID()
        self.stubSeries = stubSeries
        self.stubGeometry = geometry
    }

    public var isOpen: Bool { stubIsOpen }

    private func checkOpen() throws {
        guard stubIsOpen else { throw IsiXPluginError.viewerClosed }
    }

    public func series() throws -> IsiXSeriesSummary {
        try checkOpen()
        return stubSeries
    }

    public func currentPosition() throws -> IsiXSlicePosition {
        try checkOpen()
        return IsiXSlicePosition(slice: stubSeries.currentSlice, phase: stubSeries.currentPhase)
    }

    public func setCurrentSlice(_ slice: Int) throws {
        try checkOpen()
        guard slice >= 0, slice < stubSeries.sliceCount else { throw IsiXPluginError.sliceOutOfRange(slice) }
        stubSeries.currentSlice = slice
    }

    private func checked(_ slice: Int?) throws -> Int {
        try checkOpen()
        let index = slice ?? stubSeries.currentSlice
        guard index >= 0, index < stubSeries.sliceCount else { throw IsiXPluginError.sliceOutOfRange(index) }
        return index
    }

    public func geometry(slice: Int? = nil, phase: Int? = nil) throws -> IsiXImageGeometry {
        let index = try checked(slice)
        return index < stubSlices.count ? stubSlices[index].geometry : stubGeometry
    }

    public func attributes(slice: Int? = nil, phase: Int? = nil) throws -> IsiXImageAttributes {
        let index = try checked(slice)
        return IsiXImageAttributes(modality: stubSeries.modality, studyInstanceUID: stubSeries.studyInstanceUID,
                                   seriesInstanceUID: stubSeries.seriesInstanceUID,
                                   sopInstanceUID: "\(stubSeries.seriesInstanceUID ?? "1.2.3").\(index + 1)",
                                   echoTime: stubEchoTime, repetitionTime: stubRepetitionTime)
    }

    public func image(slice: Int? = nil, phase: Int? = nil) throws -> IsiXImage {
        let index = try checked(slice)
        let geometry = try self.geometry(slice: index)
        let pixels: IsiXPixelData
        if index < stubSlices.count {
            pixels = stubSlices[index].pixels
        } else {
            pixels = .float32(try IsiXPixelBuffer(width: geometry.columns, height: geometry.rows,
                                                  samples: [Float](repeating: 0, count: geometry.columns * geometry.rows)))
        }
        return IsiXImage(version: IsiXImageVersion(viewer: id, slice: index, phase: 0), geometry: geometry,
                         attributes: try attributes(slice: index), pixels: pixels)
    }

    public func windowLevel() throws -> IsiXWindowLevel {
        try checkOpen()
        return stubWindowLevel
    }

    public func setWindowLevel(_ windowLevel: IsiXWindowLevel) throws {
        try checkOpen()
        stubWindowLevel = windowLevel
    }

    public func rois(slice: Int? = nil, phase: Int? = nil) throws -> [IsiXROI] {
        try checkOpen()
        let wanted = slice ?? stubSeries.currentSlice
        // Como no IsiX: a última desenhada ou clicada vem primeiro.
        return stubROIs.filter { $0.slice == wanted }.reversed()
    }

    public func addROI(_ draft: IsiXROIDraft) throws -> IsiXROI {
        try checkOpen()
        let roi = IsiXROI(stubKind: draft.kind, name: draft.name ?? "", slice: draft.slice ?? stubSeries.currentSlice,
                          points: draft.points, patientPoints: draft.points.map(stubGeometry.patientPoint(of:)))
        stubROIs.append(roi)
        return roi
    }

    public func removeROI(_ id: IsiXROIID) throws {
        try checkOpen()
        guard let index = stubROIs.firstIndex(where: { $0.id == id }) else { throw IsiXPluginError.roiNotFound }
        stubROIs.remove(at: index)
    }

    @discardableResult
    public func updateROI(_ id: IsiXROIID, _ update: IsiXROIUpdate) throws -> IsiXROI {
        try checkOpen()
        guard let index = stubROIs.firstIndex(where: { $0.id == id }) else { throw IsiXPluginError.roiNotFound }
        if let name = update.name { stubROIs[index].name = name }
        if let comment = update.comment { stubROIs[index].comment = comment }
        if let selected = update.isSelected { stubROIs[index].isSelected = selected }
        return stubROIs[index]
    }

    /// As médias das áreas (só do stub).
    public var stubStatistics: [IsiXROIID: IsiXROIStatistics] = [:]

    /// Na imitação só o comprimento de linhas é calculado; o das áreas é o que o teste disser.
    public func statistics(of id: IsiXROIID) throws -> IsiXROIStatistics {
        try checkOpen()
        guard let roi = stubROIs.first(where: { $0.id == id }) else { throw IsiXPluginError.roiNotFound }
        if let known = stubStatistics[id] { return known }
        var length: Double?
        if roi.kind == .line, let first = roi.patientPoints.first, let last = roi.patientPoints.last {
            length = (last - first).length
        }
        return IsiXROIStatistics(mean: 0, standardDeviation: 1, minimum: -2, maximum: 2, sum: 0, area: nil, length: length)
    }

    /// Quantas vezes o complemento pediu para redesenhar (só do stub).
    public var stubRedraws = 0
    public func setNeedsDisplay() { stubRedraws += 1 }

    private var stubOverlays: [(observation: IsiXObservation, draw: @MainActor @Sendable (IsiXOverlayContext) -> Void)] = []

    public func addOverlay(_ draw: @escaping @MainActor @Sendable (IsiXOverlayContext) -> Void) throws -> IsiXObservation {
        try checkOpen()
        let observation = IsiXObservation()
        stubOverlays.append((observation, draw))
        return observation
    }

    /// Só do stub: desenha um corte, como o IsiX faria.
    public func stubDraw(slice: Int? = nil) {
        let overlay = IsiXOverlayContext(stubViewer: id, position: IsiXSlicePosition(slice: slice ?? stubSeries.currentSlice, phase: 0))
        for item in stubOverlays where item.observation.isActive { item.draw(overlay) }
    }
}

public struct IsiXOverlayContext {
    public let cgContext: CGContext
    public let viewerID: IsiXViewerID
    public let position: IsiXSlicePosition
    public let pointSize: CGFloat

    public init(stubViewer: IsiXViewerID, position: IsiXSlicePosition) {
        cgContext = CGContext()
        viewerID = stubViewer
        self.position = position
        pointSize = 1
    }
}

// MARK: - Banco de dados

public struct IsiXStudy: Hashable, Sendable {
    public var studyInstanceUID: String
    public var patientID: String?
    public var patientName: String?
    public var studyDescription: String?
    public var studyDate: Date?
    public var modalities: [String]
    public var seriesCount: Int
    public var accessionNumber: String?
    public var patientBirthDate: Date?
    public var patientSex: String?
    public var state: Int = 0
    public var imageCount: Int = 0

    public init(stubUID: String, patientID: String?, name: String? = nil, birthDate: Date? = nil, studyDescription: String? = nil,
                studyDate: Date?, modalities: [String]) {
        self.studyInstanceUID = stubUID
        self.patientID = patientID
        self.patientName = name
        self.patientBirthDate = birthDate
        self.studyDescription = studyDescription
        self.studyDate = studyDate
        self.modalities = modalities
        self.seriesCount = 0
        self.accessionNumber = nil
    }
}

public struct IsiXStudyUpdate: Hashable, Sendable {
    public var comments: [Int: String]
    public var state: Int?
    public var report: String?
    public var isLocked: Bool?

    public init(comments: [Int: String] = [:], state: Int? = nil, report: String? = nil, isLocked: Bool? = nil) {
        self.comments = comments
        self.state = state
        self.report = report
        self.isLocked = isLocked
    }
}

public struct IsiXSeries: Hashable, Sendable {
    public var seriesInstanceUID: String
    public var studyInstanceUID: String
    public var seriesDescription: String?
    public var modality: String?
    public var seriesNumber: Int?
    public var imageCount: Int
    /// O que distingue as partes de uma série que o banco do IsiX divide: os ecos, ou o localizador que veio dentro dela.
    public var databaseKey: String?

    public init(stubUID: String, studyUID: String, description: String?, modality: String?, number: Int? = nil, imageCount: Int, key: String? = nil) {
        self.seriesInstanceUID = stubUID
        self.studyInstanceUID = studyUID
        self.seriesDescription = description
        self.modality = modality
        self.seriesNumber = number
        self.imageCount = imageCount
        self.databaseKey = key
    }
}

public struct IsiXDatabaseSelection: Hashable, Sendable {
    public var studies: [IsiXStudy]
    public var series: [IsiXSeries]

    public init(stubStudies: [IsiXStudy] = [], series: [IsiXSeries] = []) {
        self.studies = stubStudies
        self.series = series
    }
}

public struct IsiXStudyQuery: Hashable, Sendable {
    public var studyInstanceUID: String?
    public var patientID: String?
    public var patientName: String?
    public var accessionNumber: String?
    public var studyDescription: String?
    public var modality: String?
    public var comment: String?
    public var studyDateFrom: Date?
    public var studyDateTo: Date?
    public var state: Int?
    public var limit: Int?

    public init(studyInstanceUID: String? = nil, patientID: String? = nil, patientName: String? = nil,
                accessionNumber: String? = nil, studyDescription: String? = nil, modality: String? = nil,
                comment: String? = nil, studyDateFrom: Date? = nil, studyDateTo: Date? = nil, state: Int? = nil,
                limit: Int? = nil) {
        self.studyInstanceUID = studyInstanceUID
        self.patientID = patientID
        self.patientName = patientName
        self.accessionNumber = accessionNumber
        self.studyDescription = studyDescription
        self.modality = modality
        self.comment = comment
        self.studyDateFrom = studyDateFrom
        self.studyDateTo = studyDateTo
        self.state = state
        self.limit = limit
    }
}

@MainActor public final class IsiXDatabase {
    public var stubStudies: [IsiXStudy] = []
    public var stubSeries: [IsiXSeries] = []
    public var stubSelection = IsiXDatabaseSelection()
    /// As séries abertas por `openViewer(forSeries:)`, na ordem.
    public var stubOpened: [String] = []
    /// Séries que o IsiX não consegue abrir (para testar falhas no meio de um protocolo).
    public var stubUnopenable: Set<String> = []
    /// Só do stub: chamado antes de cada série aberta.
    public var stubWillOpen: ((String) -> Void)?
    /// Os cortes de uma série, quando importa onde está cada um.
    public var stubSeriesSlices: [String: [(geometry: IsiXImageGeometry, pixels: IsiXPixelData)]] = [:]
    /// O corte em que uma série abre, quando não é o primeiro.
    public var stubFirstSlices: [String: Int] = [:]
    /// As janelas de que o IsiX ainda não avisou: ele só avisa quando a série termina de carregar. `nil`: avisa na hora.
    public var stubLoading: [IsiXViewerID]?
    /// Só do stub: a geometria das janelas que uma série abre.
    public var stubGeometries: [String: IsiXImageGeometry] = [:]
    /// Os pedidos feitos a `writeDerivedSeries`, com os arquivos devolvidos.
    public var stubWritten: [(request: IsiXDerivedSeriesRequest, files: [URL])] = []
    private var stubImageStore: [String: [IsiXDatabaseImage]] = [:]
    weak var stubContext: IsiXPluginContext?

    public init(stub: Void = ()) {}

    public func selection() throws -> IsiXDatabaseSelection { stubSelection }

    public func selectedStudies() throws -> [IsiXStudy] { stubSelection.studies }

    public func studies(matching query: IsiXStudyQuery) throws -> [IsiXStudy] {
        // Como o kit: a modalidade é a de alguma série do exame; `limit` traz os mais novos primeiro.
        let found = stubStudies.filter { study in
            if let uid = query.studyInstanceUID, study.studyInstanceUID != uid { return false }
            if let patient = query.patientID, study.patientID != patient { return false }
            if let modality = query.modality, !study.modalities.contains(modality) { return false }
            return true
        }.sorted { ($0.studyDate ?? .distantPast) > ($1.studyDate ?? .distantPast) }
        return query.limit.map { Array(found.prefix($0)) } ?? found
    }

    public func study(withInstanceUID uid: String) throws -> IsiXStudy? {
        stubStudies.first { $0.studyInstanceUID == uid }
    }

    /// Só do stub: o banco não aceita gravação (um disco cheio, por exemplo).
    public var stubIsReadOnly = false

    @discardableResult
    public func updateStudy(_ studyInstanceUID: String, _ update: IsiXStudyUpdate) throws -> IsiXStudy {
        guard !stubIsReadOnly, let index = stubStudies.firstIndex(where: { $0.studyInstanceUID == studyInstanceUID }) else {
            throw IsiXPluginError.notFound("study \(studyInstanceUID)")
        }
        if let state = update.state { stubStudies[index].state = state }
        return stubStudies[index]
    }

    public func series(inStudy studyInstanceUID: String) throws -> [IsiXSeries] {
        stubSeries.filter { $0.studyInstanceUID == studyInstanceUID }
    }

    /// As imagens de cada série (só do stub); sem elas, a série não tem arquivo para ler.
    public var stubImages: [String: [IsiXDatabaseImage]] {
        get { stubImageStore }
        set { stubImageStore = newValue }
    }

    /// As séries cujas imagens foram pedidas, na ordem (só do stub).
    public private(set) var stubImageRequests: [String] = []

    /// Pelo identificador da série vêm as imagens de todas as partes dela; pela chave de uma parte, só as dela.
    public func images(inSeries seriesInstanceUID: String) throws -> [IsiXDatabaseImage] {
        stubImageRequests.append(seriesInstanceUID)
        if let images = stubImageStore[seriesInstanceUID] { return images }
        return stubNamed(seriesInstanceUID).compactMap(\.databaseKey).flatMap { stubImageStore[$0] ?? [] }
    }

    /// Só do stub: as séries do banco com este identificador, ou a desta chave.
    private func stubNamed(_ id: String) -> [IsiXSeries] { stubSeries.filter { $0.databaseKey == id || $0.seriesInstanceUID == id } }

    public func series(withInstanceUID uid: String) throws -> IsiXSeries? { stubNamed(uid).first }

    /// Séries que o IsiX não abre sem dizer por quê: ele mostra o próprio alerta e devolve nada (só do stub).
    public var stubSilentlyUnopenable: Set<String> = []

    @discardableResult
    public func openViewer(forSeries seriesInstanceUID: String) throws -> IsiXViewer? {
        let named = stubNamed(seriesInstanceUID)
        guard let series = named.first else { throw IsiXPluginError.notFound(seriesInstanceUID) }
        // Do IsiX 6.1.9 em diante, ele não escolhe entre as partes de uma série dividida.
        guard named.count == 1 else {
            throw IsiXPluginError.invalidValue("The database has \(named.count) series with the Series Instance UID \(seriesInstanceUID)")
        }
        stubWillOpen?(seriesInstanceUID)
        if stubUnopenable.contains(seriesInstanceUID) { throw IsiXPluginError.notFound(seriesInstanceUID) }
        if stubSilentlyUnopenable.contains(seriesInstanceUID) { return nil }
        stubOpened.append(seriesInstanceUID)
        let geometry = stubGeometries[seriesInstanceUID] ?? IsiXImageGeometry(columns: 256, rows: 256, columnSpacing: 1, rowSpacing: 1,
                                         imagePosition: IsiXVector3(x: 0, y: 0, z: 0),
                                         rowDirection: IsiXVector3(x: 1, y: 0, z: 0),
                                         columnDirection: IsiXVector3(x: 0, y: 1, z: 0),
                                         sliceThickness: 1, sliceInterval: 1, sliceLocation: 0)
        let viewer = IsiXViewer(stubSeries: IsiXSeriesSummary(stubSliceCount: max(series.imageCount, 1),
                                                              studyInstanceUID: series.studyInstanceUID,
                                                              seriesInstanceUID: series.seriesInstanceUID,
                                                              seriesDescription: series.seriesDescription,
                                                              modality: series.modality),
                                geometry: geometry)
        stubContext?.stubViewers.append(viewer)
        viewer.stubSlices = stubSeriesSlices[seriesInstanceUID] ?? []
        if let slice = stubFirstSlices[seriesInstanceUID] { try viewer.setCurrentSlice(slice) }
        if stubLoading != nil { stubLoading?.append(viewer.id) } else { stubContext?.stubEmit(.viewerOpened(viewer.id), kind: .viewerOpened) }
        return viewer
    }
}

public struct IsiXDerivedSeriesRequest: Sendable, Equatable {
    public var studyInstanceUID: String
    public var seriesDescription: String
    public var images: [IsiXPixelData]
    public var sourceSOPInstanceUID: String?
    public var seriesInstanceUID: String?
    public var seriesNumber: Int?
    public var firstInstanceNumber: Int = 1
    public var geometries: [IsiXImageGeometry]?
    public var windowLevel: IsiXWindowLevel?

    public init(studyInstanceUID: String, seriesDescription: String, images: [IsiXPixelData]) {
        self.studyInstanceUID = studyInstanceUID
        self.seriesDescription = seriesDescription
        self.images = images
    }
}

public struct IsiXImportResult: Hashable, Sendable {
    public struct Failure: Hashable, Sendable {
        public var file: URL
        public var reason: String
    }

    public var importedFiles: [URL]
    public var studyInstanceUIDs: [String]
    public var seriesInstanceUIDs: [String]
    public var failures: [Failure]
}

extension IsiXDatabase {
    /// Grava as imagens como arquivos (aqui, arquivos vazios em uma pasta temporária) e guarda o pedido em `stubWritten`.
    public func writeDerivedSeries(_ request: IsiXDerivedSeriesRequest) throws -> [URL] {
        guard !request.images.isEmpty else { throw IsiXPluginError.hostFailure("no images") }
        if let geometries = request.geometries, geometries.count != request.images.count {
            throw IsiXPluginError.dimensionMismatch
        }
        guard stubStudies.contains(where: { $0.studyInstanceUID == request.studyInstanceUID }) else {
            throw IsiXPluginError.notFound(request.studyInstanceUID)
        }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("isix-stub-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var files: [URL] = []
        for index in request.images.indices {
            let file = folder.appendingPathComponent("\(index + 1).dcm")
            try Data().write(to: file)
            files.append(file)
        }
        stubWritten.append((request: request, files: files))
        return files
    }

    /// Acrescenta ao banco uma série para cada pedido cujos arquivos estejam na lista.
    public func importFiles(at urls: [URL]) throws -> IsiXImportResult {
        var result = IsiXImportResult(importedFiles: [], studyInstanceUIDs: [], seriesInstanceUIDs: [], failures: [])
        for written in stubWritten where written.files.contains(where: { urls.contains($0) }) {
            guard written.files.allSatisfy({ FileManager.default.fileExists(atPath: $0.path) }) else {
                result.failures.append(.init(file: written.files[0], reason: "file missing"))
                continue
            }
            let uid = written.request.seriesInstanceUID ?? "9.9.\(stubSeries.count + 1)"
            stubSeries.append(IsiXSeries(stubUID: uid, studyUID: written.request.studyInstanceUID,
                                         description: written.request.seriesDescription, modality: "SC",
                                         imageCount: written.request.images.count))
            result.importedFiles += written.files
            result.seriesInstanceUIDs.append(uid)
            if !result.studyInstanceUIDs.contains(written.request.studyInstanceUID) {
                result.studyInstanceUIDs.append(written.request.studyInstanceUID)
            }
        }
        return result
    }
}

// MARK: - Tarefas

public final class IsiXTaskProgress: @unchecked Sendable {
    private let lock = NSLock()
    private var fraction = 0.0
    private var text: String?
    private var cancelled = false

    private func locked<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }

    public var fractionCompleted: Double { locked { fraction } }
    public var message: String? { locked { text } }
    public var isCancelled: Bool { locked { cancelled } }

    public func report(_ fraction: Double, message: String? = nil) {
        locked {
            self.fraction = fraction
            if let message { text = message }
        }
    }

    public func stubCancel() { locked { cancelled = true } }

    /// No kit de verdade só o IsiX cria o andamento; os testes usam esta porta.
    public static func stubMake() -> IsiXTaskProgress { IsiXTaskProgress() }
}

@MainActor public final class IsiXTask {
    public let name: String
    public let progress: IsiXTaskProgress
    public private(set) var isFinished = false
    public private(set) var error: (any Error)?
    var stubWork: Task<Void, Never>?

    init(name: String, progress: IsiXTaskProgress) {
        self.name = name
        self.progress = progress
    }

    public func cancel() {
        progress.stubCancel()
        stubWork?.cancel()
    }

    public func value() async throws {
        await stubWork?.value
        if let error { throw error }
    }

    func stubFinish(_ error: (any Error)?) {
        self.error = error
        isFinished = true
    }
}

// MARK: - Plugin e contexto

public struct IsiXPluginInfo: Sendable, Equatable {
    public let identifier: String
    public let name: String
    public let version: String
    public let bundleURL: URL
    public let capabilities: Set<IsiXCapability>

    public init(stubIdentifier: String, name: String, version: String) {
        identifier = stubIdentifier
        self.name = name
        self.version = version
        bundleURL = URL(fileURLWithPath: "/tmp/\(name).isixplugin")
        capabilities = []
    }
}

@MainActor public protocol IsiXPlugin: AnyObject {
    init()
    func activate(with context: IsiXPluginContext) throws
    func deactivate()
}

extension IsiXPlugin {
    public func deactivate() {}
}

public struct IsiXMPRPlane: Sendable {
    public enum Projection: Sendable { case slice, composite, maximum, minimum, mean }
    public let index: Int
    public let geometry: IsiXImageGeometry
    public let slabThickness: Double
    public let projection: Projection
    public let isInteractive: Bool
    public let measurements: [IsiXROI]

    public init(stubIndex: Int, geometry: IsiXImageGeometry, isInteractive: Bool = true, measurements: [IsiXROI]) {
        index = stubIndex
        self.geometry = geometry
        slabThickness = geometry.sliceThickness
        projection = .slice
        self.isInteractive = isInteractive
        self.measurements = measurements
    }
}

public struct IsiXMPRSnapshot: Sendable {
    public enum Kind: Sendable { case oblique, orthogonal, curved }
    public let kind: Kind
    public let source: IsiXViewerID
    public let phase: Int
    public let planes: [IsiXMPRPlane]
    public let cross: IsiXVector3?

    public init(stubSource: IsiXViewerID, planes: [IsiXMPRPlane], cross: IsiXVector3? = nil) {
        kind = .oblique
        source = stubSource
        phase = 0
        self.planes = planes
        self.cross = cross
    }
}

@MainActor public final class IsiXMPRWindow {
    public let id = UUID()
    public var stubSnapshot: IsiXMPRSnapshot

    public init(stubSnapshot: IsiXMPRSnapshot) { self.stubSnapshot = stubSnapshot }

    /// A janela de que ele saiu passou a mostrar outra série: o IsiX o deixa aberto, mas não diz mais nada dele.
    public var stubIsLost = false

    public func snapshot() throws -> IsiXMPRSnapshot {
        if stubIsLost { throw IsiXPluginError.viewerClosed }
        return stubSnapshot
    }

    public func setNeedsDisplay(on plane: Int) {}

    weak var stubContext: IsiXPluginContext?
    /// Só do stub: quantas vezes o complemento mexeu nesta janela.
    public private(set) var stubDrives = 0
    /// Só do stub: quantos graus a mais o IsiX gira do que se pediu. As câmeras dele têm menos casas que a conta.
    public var stubSlack = 0.0

    public func moveCross(to point: IsiXVector3) throws {
        stubDrives += 1
        stubShift(to: point)
    }

    /// Como no IsiX: a cruz vai para `a`, as linhas do plano apontam para `b`, e os três planos giram juntos até este conter `c`.
    public func align(_ plane: Int, through a: IsiXVector3, _ b: IsiXVector3, _ c: IsiXVector3) throws {
        guard let target = stubSnapshot.planes.first(where: { $0.index == plane }), stubSnapshot.cross != nil,
              let from = Self.basis(target.geometry.rowDirection, target.geometry.columnDirection), let to = Self.basis(Self.minus(b, a), Self.minus(c, a))
        else { throw IsiXPluginError.invalidValue("Invalid MPR alignment.") }
        stubDrives += 1
        stubTurn(stubSlack) { v in
            let parts = from.map { Self.dot($0, v) }
            return Self.plus(Self.plus(Self.times(to[0], parts[0]), Self.times(to[1], parts[1])), Self.times(to[2], parts[2]))
        }
        stubShift(to: a)
    }

    /// Só do stub: o usuário leva a cruz a um ponto.
    public func stubShift(to point: IsiXVector3) {
        guard let cross = stubSnapshot.cross else { return }
        let way = Self.minus(point, cross)
        stubReplace(cross: point) { geometry in geometry.imagePosition = Self.plus(geometry.imagePosition, way) }
    }

    /// Só do stub: o usuário gira os planos em torno do eixo z, em graus.
    public func stubRotate(_ degrees: Double) { stubTurn(degrees) { $0 } }

    /// Só do stub: o usuário gira as linhas desenhadas em um plano. Como no IsiX, a imagem dele fica parada, e os outros dois se inclinam.
    public func stubTurnLines(in plane: Int, _ degrees: Double) {
        guard let cross = stubSnapshot.cross, let still = stubSnapshot.planes.first(where: { $0.index == plane })?.geometry,
              let axis = Self.basis(still.rowDirection, still.columnDirection)?[2] else { return }
        let c = cos(degrees * .pi / 180), s = sin(degrees * .pi / 180)
        func turn(_ v: IsiXVector3) -> IsiXVector3 {
            let along = Self.times(axis, Self.dot(axis, v) * (1 - c)), side = Self.times(Self.cross(axis, v), s)
            return Self.plus(Self.plus(Self.times(v, c), side), along)
        }
        stubReplace(cross: cross, except: plane) { geometry in
            geometry.imagePosition = Self.plus(cross, turn(Self.minus(geometry.imagePosition, cross)))
            geometry.rowDirection = turn(geometry.rowDirection)
            geometry.columnDirection = turn(geometry.columnDirection)
        }
    }

    /// Só do stub: gira a imagem de um plano, sem mudar o corte, e a amplia.
    public func stubLook(_ plane: Int, degrees: Double = 0, zoom: Double = 1) {
        guard let cross = stubSnapshot.cross else { return }
        let c = cos(degrees * .pi / 180), s = sin(degrees * .pi / 180)
        stubReplace(cross: cross, only: plane) { geometry in
            let row = geometry.rowDirection, column = geometry.columnDirection
            geometry.rowDirection = Self.plus(Self.times(row, c), Self.times(column, s))
            geometry.columnDirection = Self.minus(Self.times(column, c), Self.times(row, s))
            geometry.columnSpacing /= zoom
            geometry.rowSpacing /= zoom
        }
    }

    private func stubTurn(_ degrees: Double, _ rotate: (IsiXVector3) -> IsiXVector3) {
        guard let cross = stubSnapshot.cross else { return }
        let angle = degrees * .pi / 180
        func turn(_ v: IsiXVector3) -> IsiXVector3 {
            let w = rotate(v)
            return IsiXVector3(x: w.x * cos(angle) - w.y * sin(angle), y: w.x * sin(angle) + w.y * cos(angle), z: w.z)
        }
        stubReplace(cross: cross) { geometry in
            geometry.imagePosition = Self.plus(cross, turn(Self.minus(geometry.imagePosition, cross)))
            geometry.rowDirection = turn(geometry.rowDirection)
            geometry.columnDirection = turn(geometry.columnDirection)
        }
    }

    private func stubReplace(cross: IsiXVector3, except still: Int? = nil, only one: Int? = nil, _ change: (inout IsiXImageGeometry) -> Void) {
        let planes = stubSnapshot.planes.map { plane -> IsiXMPRPlane in
            var geometry = plane.geometry
            if plane.index != still, one == nil || plane.index == one { change(&geometry) }
            return IsiXMPRPlane(stubIndex: plane.index, geometry: geometry, isInteractive: plane.isInteractive, measurements: plane.measurements)
        }
        stubSnapshot = IsiXMPRSnapshot(stubSource: stubSnapshot.source, planes: planes, cross: cross)
        stubContext?.stubMoved.insert(id)
    }

    private static func plus(_ a: IsiXVector3, _ b: IsiXVector3) -> IsiXVector3 { IsiXVector3(x: a.x + b.x, y: a.y + b.y, z: a.z + b.z) }
    private static func minus(_ a: IsiXVector3, _ b: IsiXVector3) -> IsiXVector3 { IsiXVector3(x: a.x - b.x, y: a.y - b.y, z: a.z - b.z) }
    private static func times(_ a: IsiXVector3, _ s: Double) -> IsiXVector3 { IsiXVector3(x: a.x * s, y: a.y * s, z: a.z * s) }
    private static func dot(_ a: IsiXVector3, _ b: IsiXVector3) -> Double { a.x * b.x + a.y * b.y + a.z * b.z }
    private static func cross(_ a: IsiXVector3, _ b: IsiXVector3) -> IsiXVector3 {
        IsiXVector3(x: a.y * b.z - a.z * b.y, y: a.z * b.x - a.x * b.z, z: a.x * b.y - a.y * b.x)
    }
    private static func basis(_ x: IsiXVector3, _ y: IsiXVector3) -> [IsiXVector3]? {
        let z = cross(x, y), a = dot(x, x).squareRoot(), b = dot(z, z).squareRoot()
        guard a > 1e-8, b > 1e-8 else { return nil }
        let u = times(x, 1 / a), n = times(z, 1 / b)
        return [u, cross(n, u), n]
    }

    private var stubOverlays: [(plane: Int, observation: IsiXObservation, draw: @MainActor @Sendable (IsiXMPRPlane, CGContext) -> Void)] = []

    public func addOverlay(on plane: Int, _ draw: @escaping @MainActor @Sendable (IsiXMPRPlane, CGContext) -> Void) throws -> IsiXObservation {
        let observation = IsiXObservation()
        stubOverlays.append((plane, observation, draw))
        return observation
    }

    /// Só do stub: desenha um plano, como o IsiX faria.
    public func stubDraw(_ plane: Int) {
        guard let shown = stubSnapshot.planes.first(where: { $0.index == plane }) else { return }
        for item in stubOverlays where item.plane == plane && item.observation.isActive { item.draw(shown, CGContext()) }
    }
}

public struct IsiXMPRInput: Sendable {
    public let windowID: UUID
    public let plane: IsiXMPRPlane
    public let kind: IsiXViewerInput.Kind
    public let location: IsiXPixelPoint
    public let modifierFlags: NSEvent.ModifierFlags
    public var patientPoint: IsiXVector3 { plane.geometry.patientPoint(of: location) }
}

public enum IsiXMPREvent: Sendable {
    case opened(UUID)
    case planesChanged(UUID)
    case willClose(UUID)
}

@MainActor public final class IsiXPluginContext {
    public typealias StubCommandHandler = @MainActor @Sendable (IsiXCommandInvocation) throws -> Void
    public typealias StubInputHandler = @MainActor @Sendable (IsiXViewerInput) -> Bool
    public typealias StubMPRInputHandler = @MainActor @Sendable (IsiXMPRInput) -> Bool

    public let info: IsiXPluginInfo

    public var stubViewers: [IsiXViewer] = []
    public var stubCommands: [(command: IsiXCommand, handler: StubCommandHandler)] = []
    public var stubInputHandlers: [(kinds: IsiXInputKinds, handler: StubInputHandler, observation: IsiXObservation)] = []
    public var stubMPRInputHandlers: [(handler: StubMPRInputHandler, observation: IsiXObservation)] = []
    public var stubMPRObservers: [@MainActor @Sendable (IsiXMPREvent) -> Void] = []
    public let stubDatabase = IsiXDatabase()
    public let stubNetwork = IsiXNetwork()
    public func network() throws -> IsiXNetwork { stubNetwork }
    public var stubTasks: [IsiXTask] = []

    public init(stubInfo: IsiXPluginInfo = IsiXPluginInfo(stubIdentifier: "app.neurolaudo.isixplugin", name: "NeuroLaudo", version: "0")) {
        info = stubInfo
        stubDatabase.stubContext = self
    }

    public func register(_ command: IsiXCommand, handler: @escaping @MainActor @Sendable (IsiXCommandInvocation) throws -> Void) throws {
        guard !stubCommands.contains(where: { $0.command.id == command.id }) else {
            throw IsiXPluginError.commandAlreadyRegistered(command.id)
        }
        stubCommands.append((command, handler))
    }

    public func unregisterCommand(id: String) {
        stubCommands.removeAll { $0.command.id == id }
    }

    public func frontmostViewer() throws -> IsiXViewer? { stubViewers.last }

    public func openViewers() throws -> [IsiXViewer] { stubViewers }

    /// Janelas de MPR abertas (só do stub).
    public var stubMPRWindows: [IsiXMPRWindow] = [] { didSet { stubMPRWindows.forEach { $0.stubContext = self } } }

    /// Os MPR que se mexeram e cujo aviso ainda não foi dado: o IsiX junta os avisos e os dá depois.
    public internal(set) var stubMoved: Set<UUID> = []

    /// Só do stub: dá os avisos que faltam, até nenhum MPR se mexer mais. Falso se eles não param de mexer um no outro.
    public func stubDeliverMPR() -> Bool {
        for _ in 0..<20 {
            guard !stubMoved.isEmpty else { return true }
            let moved = stubMoved
            stubMoved = []
            for id in moved { stubMPRObservers.forEach { $0(.planesChanged(id)) } }
        }
        return false
    }

    /// Só do stub: fecha um MPR, como o usuário faria.
    public func stubCloseMPR(_ window: IsiXMPRWindow) {
        stubMPRWindows.removeAll { $0 === window }
        stubMPRObservers.forEach { $0(.willClose(window.id)) }
    }

    public func mprWindows() throws -> [IsiXMPRWindow] { stubMPRWindows }

    public func viewer(withID id: IsiXViewerID) throws -> IsiXViewer? {
        stubViewers.first { $0.id == id }
    }

    public var stubObservers: [(kinds: IsiXEventKinds, handler: @MainActor @Sendable (IsiXEvent) -> Void)] = []

    public func observe(_ kinds: IsiXEventKinds = .all, _ handler: @escaping @MainActor @Sendable (IsiXEvent) -> Void) throws -> IsiXObservation {
        stubObservers.append((kinds, handler))
        return IsiXObservation()
    }

    /// Só do stub: entrega um evento a quem o observa, como o IsiX faria.
    public func stubEmit(_ event: IsiXEvent, kind: IsiXEventKinds) {
        for observer in stubObservers where observer.kinds.contains(kind) {
            observer.handler(event)
        }
    }

    public func database() throws -> IsiXDatabase { stubDatabase }

    @discardableResult
    public func startTask(named name: String, _ operation: @escaping @Sendable (IsiXTaskProgress) async throws -> Void) throws -> IsiXTask {
        let progress = IsiXTaskProgress()
        let task = IsiXTask(name: name, progress: progress)
        task.stubWork = Task.detached {
            var failure: (any Error)?
            do { try await operation(progress) } catch { failure = error }
            let outcome = failure
            await MainActor.run { task.stubFinish(outcome) }
        }
        stubTasks.append(task)
        return task
    }

    public func interceptInput(_ kinds: IsiXInputKinds = .all,
                               _ handler: @escaping @MainActor @Sendable (IsiXViewerInput) -> Bool) throws -> IsiXObservation {
        let observation = IsiXObservation()
        stubInputHandlers.append((kinds, handler, observation))
        return observation
    }

    public func interceptMPRInput(_ handler: @escaping @MainActor @Sendable (IsiXMPRInput) -> Bool) throws -> IsiXObservation {
        let observation = IsiXObservation()
        stubMPRInputHandlers.append((handler, observation))
        return observation
    }

    public func observeMPR(_ handler: @escaping @MainActor @Sendable (IsiXMPREvent) -> Void) throws -> IsiXObservation {
        stubMPRObservers.append(handler)
        return IsiXObservation()
    }

    /// Só do stub: abre uma janela de MPR, como o usuário faria.
    public func stubOpenMPR(_ window: IsiXMPRWindow) {
        stubMPRWindows.append(window)
        stubMPRObservers.forEach { $0(.opened(window.id)) }
    }

    /// Só do stub: um clique (ou um arrasto, com `through`) sobre a imagem; verdadeiro se o complemento ficou com ele.
    @discardableResult
    public func stubClick(_ viewer: IsiXViewer, _ x: Double, _ y: Double, slice: Int? = nil, through: [IsiXPixelPoint] = [],
                          modifiers: NSEvent.ModifierFlags = []) -> Bool {
        let position = IsiXSlicePosition(slice: slice ?? viewer.stubSeries.currentSlice, phase: 0), down = IsiXPixelPoint(x: x, y: y)
        func send(_ kind: IsiXViewerInput.Kind, _ mask: IsiXInputKinds, _ point: IsiXPixelPoint) -> Bool {
            let event = IsiXViewerInput(kind: kind, viewerID: viewer.id, position: position, location: point, modifierFlags: modifiers, clickCount: 1)
            return stubInputHandlers.filter { $0.observation.isActive && $0.kinds.contains(mask) }.map { $0.handler(event) }.contains(true)
        }
        let taken = send(.mouseDown, .mouseDown, down)
        for point in through { _ = send(.mouseDragged, .mouseDragged, point) }
        _ = send(.mouseUp, .mouseUp, through.last ?? down)
        return taken
    }

    /// Só do stub: um clique em um plano do MPR.
    @discardableResult
    public func stubClick(_ window: IsiXMPRWindow, plane: Int, _ x: Double, _ y: Double) -> Bool {
        guard let shown = window.stubSnapshot.planes.first(where: { $0.index == plane }) else { return false }
        func send(_ kind: IsiXViewerInput.Kind) -> Bool {
            let event = IsiXMPRInput(windowID: window.id, plane: shown, kind: kind, location: IsiXPixelPoint(x: x, y: y), modifierFlags: [])
            return stubMPRInputHandlers.filter { $0.observation.isActive }.map { $0.handler(event) }.contains(true)
        }
        let taken = send(.mouseDown)
        _ = send(.mouseUp)
        return taken
    }

    /// Só do stub: aperta uma tecla sobre a imagem; verdadeiro se o complemento ficou com ela.
    @discardableResult
    public func stubPress(_ characters: String, code: UInt16 = 0, modifiers: NSEvent.ModifierFlags = [],
                          viewer: IsiXViewer? = nil, at timestamp: TimeInterval = 0) -> Bool {
        guard let target = viewer ?? stubViewers.last else { return false }
        let event = IsiXViewerInput(kind: .keyDown, viewerID: target.id, position: IsiXSlicePosition(slice: 0, phase: 0),
                                    location: IsiXPixelPoint(x: 0, y: 0), modifierFlags: modifiers, timestamp: timestamp,
                                    characters: characters, keyCode: code)
        return stubInputHandlers.contains { $0.observation.isActive && $0.kinds.contains(.keyDown) && $0.handler(event) }
    }

    /// Só do stub: fecha uma janela, como o usuário faria.
    public func stubClose(_ viewer: IsiXViewer) {
        viewer.stubIsOpen = false
        stubViewers.removeAll { $0 === viewer }
        stubEmit(.viewerWillClose(viewer.id), kind: .viewerWillClose)
    }

    /// Só do stub: executa um comando registrado, como o menu faria.
    public func stubRun(_ id: String, viewer: IsiXViewer? = nil) throws {
        guard let entry = stubCommands.first(where: { $0.command.id == id }) else {
            throw IsiXPluginError.invalidCommand(id)
        }
        try entry.handler(IsiXCommandInvocation(stubCommand: entry.command, viewer: viewer ?? stubViewers.last))
    }
}
