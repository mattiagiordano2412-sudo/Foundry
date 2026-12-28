import Foundation

/// Strict local-only diagnostic, not an OAuth callback implementation.
enum ProbeHTTP {
    enum Route: Equatable { case start, callback, reject }
    static let maxHeader = 4096
    static func route(_ bytes: Data, port: UInt16, nonce: String) -> Route {
        guard bytes.count <= maxHeader,
              let request = String(data:bytes,encoding:.utf8),
              let end = request.range(of:"\r\n\r\n") else { return .reject }
        let lines = String(request[..<end.lowerBound]).components(separatedBy:"\r\n")
        guard let line = lines.first else { return .reject }
        let fields = line.split(separator:" ",omittingEmptySubsequences:false)
        guard fields.count == 3,fields[0] == "GET",
              fields[2] == "HTTP/1.1" || fields[2] == "HTTP/1.0" else { return .reject }
        let hostHeaders = lines.dropFirst().filter { $0.lowercased().hasPrefix("host:") }
        guard hostHeaders.count == 1,
              String(hostHeaders[0].dropFirst(5)).trimmingCharacters(in:.whitespaces) == "127.0.0.1:\(port)" else { return .reject }
        let exactStart = "/start?state="+nonce
        let exactCallback = "/auth/callback?state="+nonce
        switch String(fields[1]) {
        case exactStart: return .start
        case exactCallback: return .callback
        default: return .reject
        }
    }
    static func reply(status:String="200 OK",body:String) -> Data {
        let response = "HTTP/1.1 \(status)\r\nContent-Type: text/html; charset=utf-8\r\nCache-Control: no-store\r\nReferrer-Policy: no-referrer\r\nContent-Security-Policy: default-src 'none'; script-src 'none'; base-uri 'none'; form-action 'none'\r\nX-Content-Type-Options: nosniff\r\nConnection: close\r\nContent-Length: \(body.utf8.count)\r\n\r\n"+body
        return Data(response.utf8)
    }
}
