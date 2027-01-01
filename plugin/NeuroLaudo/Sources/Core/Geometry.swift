//  NeuroLaudo — cálculo puro, sem dependência do IsiX nem do AppKit.
//  Este arquivo compila e é testado também em Linux (ver plugin/Package.swift).

import Foundation

/// Ponto ou vetor em coordenadas do paciente: milímetros, sistema LPS do DICOM
/// (+x para a esquerda do paciente, +y para trás, +z para cima).
struct Vec3: Equatable, Sendable {
    var x: Double
    var y: Double
    var z: Double

    init(x: Double, y: Double, z: Double) {
        self.x = x
        self.y = y
        self.z = z
    }

    static func + (a: Vec3, b: Vec3) -> Vec3 { Vec3(x: a.x + b.x, y: a.y + b.y, z: a.z + b.z) }
    static func - (a: Vec3, b: Vec3) -> Vec3 { Vec3(x: a.x - b.x, y: a.y - b.y, z: a.z - b.z) }
    static func * (a: Vec3, s: Double) -> Vec3 { Vec3(x: a.x * s, y: a.y * s, z: a.z * s) }

    func dot(_ b: Vec3) -> Double { x * b.x + y * b.y + z * b.z }
    func cross(_ b: Vec3) -> Vec3 { Vec3(x: y * b.z - z * b.y, y: z * b.x - x * b.z, z: x * b.y - y * b.x) }
    var length: Double { dot(self).squareRoot() }
}

/// Segmento de reta entre dois pontos do paciente: uma medida de comprimento.
struct Segment: Equatable, Sendable {
    var start: Vec3
    var end: Vec3

    var lengthMM: Double { (end - start).length }
}

enum Geometry {
    /// Distância de um ponto a uma reta infinita que passa por `a` e `b`, e o pé
    /// da perpendicular. `nil` se `a` e `b` coincidem.
    static func pointToLine(_ p: Vec3, through a: Vec3, and b: Vec3) -> (distance: Double, foot: Vec3)? {
        let d = b - a
        let dd = d.dot(d)
        guard dd > 1e-12 else { return nil }
        let t = (p - a).dot(d) / dd
        let foot = a + d * t
        return ((p - foot).length, foot)
    }

    /// Ângulo agudo, em graus (0 a 90), entre dois segmentos. `nil` se algum é nulo.
    static func acuteAngle(_ s1: Segment, _ s2: Segment) -> Double? {
        let u = s1.end - s1.start
        let v = s2.end - s2.start
        let lu = u.length, lv = v.length
        guard lu > 1e-9, lv > 1e-9 else { return nil }
        let c = min(1, abs(u.dot(v)) / (lu * lv))
        return acos(c) * 180 / .pi
    }

    /// O ângulo de Cobb entre as linhas de dois platôs, lidas as duas no mesmo sentido: em uma curva grande, passa de 90°. Com uma delas
    /// quase de pé, não há como saber o sentido, e vale o ângulo agudo.
    static func cobbAngle(_ s1: Segment, _ s2: Segment) -> Double? {
        guard let acute = acuteAngle(s1, s2) else { return nil }
        let u = s1.end - s1.start, v = s2.end - s2.start
        guard abs(u.z) <= 0.9 * u.length, abs(v.z) <= 0.9 * v.length else { return acute }
        let isSameWay = u.x * v.x + u.y * v.y >= 0
        return (u.dot(v) < 0) == isSameWay ? 180 - acute : acute
    }

    /// O meio das pontas destas linhas.
    static func center(_ lines: [Segment]) -> Vec3 {
        lines.flatMap { [$0.start, $0.end] }.reduce(Vec3(x: 0, y: 0, z: 0), +) * (1 / Double(max(1, 2 * lines.count)))
    }

    /// Ângulo, em graus (0 a 180), entre duas linhas de um mesmo plano, visto do ponto em que elas (ou os prolongamentos delas)
    /// se cruzam: o de um V aberto, sem importar o sentido em que cada uma foi desenhada. `nil` se alguma é nula.
    static func opening(_ s1: Segment, _ s2: Segment) -> Double? {
        guard let acute = acuteAngle(s1, s2) else { return nil }
        let u = s1.end - s1.start, v = s2.end - s2.start, w = s1.start - s2.start
        let a = u.dot(u), b = u.dot(v), c = v.dot(v), d = u.dot(w), e = v.dot(w), denominator = a * c - b * b
        // Quase paralelas: o cruzamento fica longe demais para dizer alguma coisa.
        guard denominator > 1e-9 * a * c else { return acute }
        // Em cada linha, o cruzamento fica a esta fração do comprimento; a direção é a da ponta mais distante dele.
        let first = (b * e - c * d) / denominator, second = (a * e - b * d) / denominator
        let isObtuse = (first < 0.5 ? u : u * -1).dot(second < 0.5 ? v : v * -1) < 0
        return isObtuse ? 180 - acute : acute
    }

    /// A menor distância entre dois segmentos.
    static func gap(_ s1: Segment, _ s2: Segment) -> Double {
        func distance(_ p: Vec3, to s: Segment) -> Double {
            let d = s.end - s.start, dd = d.dot(d)
            let t = dd > 1e-12 ? min(1, max(0, (p - s.start).dot(d) / dd)) : 0
            return (p - (s.start + d * t)).length
        }
        let u = s1.end - s1.start, v = s2.end - s2.start, w = s1.start - s2.start
        let a = u.dot(u), b = u.dot(v), c = v.dot(v), denominator = a * c - b * b
        if denominator > 1e-9 * a * c {
            let first = (b * v.dot(w) - c * u.dot(w)) / denominator, second = (a * v.dot(w) - b * u.dot(w)) / denominator
            if (0...1).contains(first), (0...1).contains(second) { return ((s1.start + u * first) - (s2.start + v * second)).length }
        }
        return min(distance(s1.start, to: s2), distance(s1.end, to: s2), distance(s2.start, to: s1), distance(s2.end, to: s1))
    }
}

/// Números no formato brasileiro (vírgula decimal).
enum Fmt {
    static func number(_ value: Double, decimals: Int) -> String {
        String(format: "%.\(decimals)f", value).replacingOccurrences(of: ".", with: ",")
    }

    /// "72°".
    static func degrees(_ value: Double) -> String { "\(Int(value.rounded()))°" }

    static func mm(_ value: Double) -> String { number(value, decimals: 1) + " mm" }
    static func cm(fromMM value: Double) -> String { number(value / 10, decimals: 1) + " cm" }

    /// Data como no Brasil: 21/11/2026.
    static func date(_ value: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pt_BR")
        formatter.dateFormat = "dd/MM/yyyy"
        return formatter.string(from: value)
    }
}
