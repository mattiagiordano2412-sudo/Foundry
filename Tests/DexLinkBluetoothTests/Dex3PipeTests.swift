import Foundation
import XCTest
import CDexVoice
@testable import DexLinkBluetooth

final class Dex3PipeTests: XCTestCase {
    private func bytes(_ hex: String) -> Data {
        let chars = Array(hex.utf8)
        return Data(stride(from: 0, to: chars.count, by: 2).map {
            UInt8(String(decoding: chars[$0..<$0+2], as: UTF8.self), radix: 16)!
        })
    }
    private func rows() throws -> [[String]] {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "fixture", withExtension: "json"))
        return try JSONDecoder().decode([[String]].self, from: Data(contentsOf: url))
    }
    private func fresh() throws -> Dex3Pipe {
        var secret = Data((1...32).map { UInt8($0) })
        let p = try Dex3Pipe(&secret, now: 0)
        XCTAssertTrue(secret.isEmpty)
        return p
    }
    private func connected(_ r: [[String]], limit: Int = 92) throws -> Dex3Pipe {
        let p = try fresh()
        try p.configure(limit)
        XCTAssertEqual(try p.handle(.subscribed, now: 0), .write(bytes(r[0][2])))
        XCTAssertEqual(try p.handle(.notified(bytes(r[1][2])), now: 1), .none)
        XCTAssertEqual(try p.handle(.written, now: 2), .write(bytes(r[2][2])))
        XCTAssertEqual(try p.handle(.written, now: 3), .none)
        XCTAssertFalse(p.ready)
        XCTAssertEqual(try p.handle(.notified(bytes(r[3][2])), now: 4), .none)
        XCTAssertTrue(p.free)
        return p
    }
    func testRuntimeTrace() throws {
        let r = try rows()
        let p = try connected(r)
        var gate = dx_voice()
        var samples = [Int16](repeating: 0, count: 80)
        var t: UInt32 = 4
        for line in r.dropFirst(4) {
            t += 1
            let data = bytes(line[1]), wire = bytes(line[2])
            if line[0] == "W" {
                XCTAssertEqual(try p.handle(.notified(wire), now: t), .packet(data))
                let kind = data.withUnsafeBytes {
                    dx_input(&gate, $0.bindMemory(to: UInt8.self).baseAddress, $0.count, &samples)
                }
                XCTAssertEqual(kind, UInt32(data[3]))
                if kind == 4 { p.close() }
            } else {
                let mode = data[3] == 6 ? UInt32(6) : UInt32(data[9])
                var out = [UInt8](repeating: 0, count: 64)
                let n = mode == 6 ? dx_reply(&gate, mode, samples, &out) : dx_reply(&gate, mode, nil, &out)
                XCTAssertEqual(Data(out.prefix(n)), data)
                XCTAssertEqual(try p.handle(.send(data), now: t), .write(wire))
                XCTAssertFalse(p.free)
                XCTAssertEqual(try p.handle(.written, now: t), .none)
                if mode == 1 { gate = dx_voice() }
            }
        }
        XCTAssertFalse(p.ready)
    }
    func testTerminalErrors() throws {
        let r = try rows()
        let p = try connected(r)
        _ = try p.handle(.notified(bytes(r[4][2])), now: 10)
        XCTAssertThrowsError(try p.handle(.notified(bytes(r[4][2])), now: 11))
        XCTAssertFalse(p.ready)
        let q = try fresh()
        _ = try q.handle(.subscribed, now: 0)
        XCTAssertFalse(q.tick(5000))
        XCTAssertThrowsError(try q.handle(.written, now: 5001))
        let w = try connected(r)
        var bad = bytes(r[4][2]); bad[15] ^= 1
        XCTAssertThrowsError(try w.handle(.notified(bad), now: 5))
        XCTAssertFalse(w.ready)
        let e = try fresh()
        XCTAssertFalse(e.tick(30000))
        let f = try connected(r)
        XCTAssertFalse(f.tick(120004))
        var short = Data([1,2])
        XCTAssertThrowsError(try Dex3Pipe(&short, now: 0))
        XCTAssertTrue(short.isEmpty)
    }
    func testR29Fixtures() throws {
        let r = try rows()
        let url = try XCTUnwrap(Bundle.module.url(forResource: "batch", withExtension: "json"))
        let batch = try JSONDecoder().decode([[String]].self, from: Data(contentsOf: url))
        XCTAssertEqual(batch.count, 6)
        for i in 0..<3 {
            let limit = 139 + 55*i
            let playback = bytes(batch[2*i][0]), audio = bytes(batch[2*i+1][0])
            let write = bytes(batch[2*i][1]), notify = bytes(batch[2*i+1][1])
            let p = try connected(r, limit: limit)
            XCTAssertEqual(try p.handle(.sendBatch(playback), now: 5), .write(write))
            XCTAssertFalse(p.free)
            XCTAssertEqual(try p.handle(.notified(notify), now: 6), .batch(audio))
            XCTAssertEqual(try p.handle(.written, now: 7), .none)
            XCTAssertTrue(p.free)
            XCTAssertThrowsError(try p.handle(.notified(notify), now: 8))
            XCTAssertFalse(p.ready)
            let short = try connected(r, limit: limit-1)
            XCTAssertThrowsError(try short.handle(.sendBatch(playback), now: 5))
            XCTAssertFalse(short.ready)
            let narrow = try connected(r, limit: limit-1)
            XCTAssertThrowsError(try narrow.handle(.notified(notify), now: 5))
            XCTAssertFalse(narrow.ready)
            let wrong = try connected(r, limit: limit)
            XCTAssertThrowsError(try wrong.handle(.sendBatch(audio), now: 5))
            XCTAssertFalse(wrong.ready)
            let invalid = try connected(r, limit: limit)
            var broken = playback
            broken[broken.count-1] ^= 1
            XCTAssertThrowsError(try invalid.handle(.sendBatch(broken), now: 5))
            XCTAssertFalse(invalid.ready)
        }
    }
}
