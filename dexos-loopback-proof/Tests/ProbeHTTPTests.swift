import XCTest
@testable import DexLoopbackProof
final class ProbeHTTPTests:XCTestCase {
    let nonce="abcdef1234"
    func req(_ path:String,host:String="127.0.0.1:49152",method:String="GET") -> Data {
        Data("\(method) \(path) HTTP/1.1\r\nHost: \(host)\r\n\r\n".utf8)
    }
    func testExactLocalRoutes(){
        XCTAssertEqual(ProbeHTTP.route(req("/start?state="+nonce),port:49152,nonce:nonce),.start)
        XCTAssertEqual(ProbeHTTP.route(req("/auth/callback?state="+nonce),port:49152,nonce:nonce),.callback)
    }
    func testRejectWrongNonceHostAndMethods(){
        for data in [req("/auth/callback?state=wrong"),req("/auth/callback?state="+nonce+"&state=wrong"),req("/auth/callback?state="+nonce,host:"localhost:49152"),req("/auth/callback?state="+nonce,method:"POST"),req("/auth/callback?state="+nonce,host:"127.0.0.1:49153")] {
            XCTAssertEqual(ProbeHTTP.route(data,port:49152,nonce:nonce),.reject)
        }
    }
    func testIncompleteAndOversize(){
        XCTAssertEqual(ProbeHTTP.route(Data("GET /start HTTP/1.1\r\n".utf8),port:49152,nonce:nonce),.reject)
        XCTAssertEqual(ProbeHTTP.route(Data(repeating:65,count:8192),port:49152,nonce:nonce),.reject)
    }
    func testResponsePrivacy(){
        let data=ProbeHTTP.reply(body:"ciao")
        let s=String(decoding:data,as:UTF8.self)
        XCTAssertTrue(s.contains("Cache-Control: no-store"))
        XCTAssertTrue(s.contains("Content-Length: 4"))
        XCTAssertTrue(s.hasSuffix("\r\n\r\nciao"))
    }
}
