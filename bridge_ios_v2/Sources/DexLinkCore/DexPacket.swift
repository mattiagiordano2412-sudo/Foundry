import Foundation

/// Byte-for-byte DexLink v2, matching core_r7/dexlink.[ch]. One complete packet per GATT value.
public enum DexKind: UInt8, CaseIterable {
    case start = 1, audio, end, cancel, status, playback
    public var payloadSize: Int {
        switch self { case .start, .end, .cancel: return 0
        case .audio, .playback: return 44
        case .status: return 2 }
    }
}
public enum DexWireError: Error, Equatable { case malformed, badCRC, wrongAudioLength, badADPCM }
public struct DexPacket: Equatable {
    public static let headerLength = 10
    public static let maxLength = 64
    public static let maxUsedLength = 54
    public let kind: DexKind
    public let session, sequence: UInt16
    public let payload: Data
    public init(kind: DexKind, session: UInt16, sequence: UInt16, payload: Data = Data()) throws {
        guard session != 0, payload.count == kind.payloadSize else { throw DexWireError.malformed }
        self.kind = kind; self.session = session; self.sequence = sequence; self.payload = payload
    }
    public func packed() -> Data {
        var bytes: [UInt8] = [0x44, 0x58, 2, kind.rawValue,
            UInt8(truncatingIfNeeded: session), UInt8(truncatingIfNeeded: session >> 8),
            UInt8(truncatingIfNeeded: sequence), UInt8(truncatingIfNeeded: sequence >> 8), UInt8(payload.count)]
        bytes.append(contentsOf: payload)
        bytes.append(Self.crc8(bytes))
        return Data(bytes)
    }
    public static func unpack(_ raw: Data) throws -> DexPacket {
        guard raw.count >= headerLength, raw.count <= maxLength else { throw DexWireError.malformed }
        let b = Array(raw)
        guard b[0] == 0x44, b[1] == 0x58, b[2] == 2,
              let kind = DexKind(rawValue: b[3]), Int(b[8]) == kind.payloadSize,
              raw.count == headerLength + Int(b[8]) else { throw DexWireError.malformed }
        guard crc8(b.dropLast()) == b[b.count - 1] else { throw DexWireError.badCRC }
        return try DexPacket(kind: kind, session: UInt16(b[4]) | UInt16(b[5]) << 8,
                             sequence: UInt16(b[6]) | UInt16(b[7]) << 8, payload: Data(b[9..<(b.count - 1)]))
    }
    public static func crc8<S: Sequence>(_ bytes: S) -> UInt8 where S.Element == UInt8 {
        var crc: UInt8 = 0
        for byte in bytes {
            crc ^= byte
            for _ in 0..<8 { let carry = (crc & 0x80) != 0; crc = crc &<< 1; if carry { crc ^= 7 } }
        }
        return crc
    }
}

/// Independent 5 ms IMA ADPCM frames, 80 PCM16LE samples at 16 kHz, 44 bytes.
public enum DexADPCM {
    public static let samples = 80
    public static let pcmBytes = 160
    public static let frameBytes = 44
    private static let steps = [7,8,9,10,11,12,13,14,16,17,19,21,23,25,28,31,34,37,41,45,50,55,60,66,73,80,88,97,107,118,130,143,157,173,190,209,230,253,279,307,337,371,408,449,494,544,598,658,724,796,876,963,1060,1166,1282,1411,1552,1707,1878,2066,2272,2499,2749,3024,3327,3660,4026,4428,4871,5358,5894,6484,7132,7845,8630,9493,10442,11487,12635,13899,15289,16818,18500,20350,22385,24623,27086,29794,32767]
    private static let delta = [-1,-1,-1,-1,2,4,6,8]
    private static func clamp(_ value: Int, _ minimum: Int, _ maximum: Int) -> Int { min(max(value, minimum), maximum) }
    private static func apply(_ predictor: Int, index: inout Int, code: Int) -> Int {
        let step = steps[index]
        var d = step >> 3
        if code & 4 != 0 { d += step }
        if code & 2 != 0 { d += step >> 1 }
        if code & 1 != 0 { d += step >> 2 }
        let p = clamp(predictor + (code & 8 != 0 ? -d : d), -32768, 32767)
        index = clamp(index + delta[code & 7], 0, 88)
        return p
    }
    public static func pcmSamples(_ data: Data) throws -> [Int16] {
        guard data.count == pcmBytes else { throw DexWireError.wrongAudioLength }
        let b = Array(data)
        return stride(from: 0, to: b.count, by: 2).map { Int16(bitPattern: UInt16(b[$0]) | UInt16(b[$0+1]) << 8) }
    }
    public static func pcmData(_ pcm: [Int16]) -> Data {
        var bytes = Data(); bytes.reserveCapacity(pcm.count * 2)
        for p in pcm { let raw = UInt16(bitPattern: p); bytes.append(UInt8(truncatingIfNeeded: raw)); bytes.append(UInt8(truncatingIfNeeded: raw >> 8)) }
        return bytes
    }
    public static func encode(_ pcm: Data) throws -> Data {
        let values = try pcmSamples(pcm).map(Int.init)
        var p = values[0], index = 0, sum = 0, peak = 0
        for i in 1..<samples { let d = abs(values[i] - values[i-1]); sum += d; peak = max(peak, d) }
        let target = max(sum / (samples-1), peak / 3)
        while index < 88 && steps[index] < target { index += 1 }
        var result = [UInt8](repeating: 0, count: frameBytes)
        let initial = UInt16(bitPattern: Int16(p))
        result[0] = UInt8(truncatingIfNeeded: initial); result[1] = UInt8(truncatingIfNeeded: initial >> 8); result[2] = UInt8(index)
        for i in 1..<samples {
            var d = values[i] - p, code = 0
            let s = steps[index]
            if d < 0 { code = 8; d = -d }
            if d >= s { code |= 4; d -= s }
            if d >= s/2 { code |= 2; d -= s/2 }
            if d >= s/4 { code |= 1 }
            p = apply(p, index: &index, code: code)
            result[4 + (i-1)/2] |= UInt8(code << (((i-1)&1)*4))
        }
        return Data(result)
    }
    public static func decode(_ encoded: Data) throws -> Data {
        guard encoded.count == frameBytes else { throw DexWireError.wrongAudioLength }
        let b = Array(encoded)
        var index = Int(b[2]); guard index <= 88, b[3] == 0 else { throw DexWireError.badADPCM }
        var p = Int(Int16(bitPattern: UInt16(b[0]) | UInt16(b[1]) << 8))
        var values: [Int16] = [Int16(p)]; values.reserveCapacity(samples)
        for i in 1..<samples {
            let code = Int((b[4 + (i-1)/2] >> (((i-1)&1)*4)) & 15)
            p = apply(p, index: &index, code: code); values.append(Int16(p))
        }
        return pcmData(values)
    }
    public static func energy(_ pcm: Data) throws -> UInt8 {
        let values = try pcmSamples(pcm)
        return UInt8(min(255, values.reduce(0) { $0 + abs(Int($1)) } / samples / 16))
    }
}
