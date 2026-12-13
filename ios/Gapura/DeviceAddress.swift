import Foundation
import Network

struct DeviceAddress: Hashable, Codable {
    let url: URL
    private let origin: Origin

    var usesHTTP: Bool { origin.scheme == "http" }

    init?(_ input: String) {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var components = URLComponents(string: trimmed),
              let scheme = components.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              components.user == nil, components.password == nil,
              let host = components.host,
              let normalizedHost = Self.normalizedHost(host)
        else { return nil }

        let port = components.port ?? (scheme == "https" ? 443 : 80)
        guard (1...65535).contains(port) else { return nil }
        components.scheme = scheme
        guard let url = components.url else { return nil }

        self.url = url
        origin = Origin(scheme: scheme, host: normalizedHost, port: port)
    }

    func hasSameOrigin(as url: URL) -> Bool {
        DeviceAddress(url.absoluteString)?.origin == origin
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let saved = try container.decode(String.self)
        guard let address = DeviceAddress(saved) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid device address")
        }
        self = address
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(url.absoluteString)
    }

    private struct Origin: Hashable {
        let scheme: String
        let host: String
        let port: Int
    }

    private static func normalizedHost(_ value: String) -> String? {
        let host = value.lowercased()
        if host.contains(":") {
            let literal = host.hasPrefix("[") && host.hasSuffix("]") ? String(host.dropFirst().dropLast()) : host
            guard !literal.contains("%"), let address = IPv6Address(literal) else { return nil }
            return "[" + address.rawValue.map { String($0, radix: 16) }.joined(separator: ":") + "]"
        }

        let disallowed = CharacterSet(charactersIn: "/\\#?@%[]")
            .union(.whitespacesAndNewlines)
            .union(.controlCharacters)
        guard !host.isEmpty, host.rangeOfCharacter(from: disallowed) == nil else { return nil }

        let name = host.hasSuffix(".") ? String(host.dropLast()) : host
        let labels = name.split(separator: ".", omittingEmptySubsequences: false)
        guard let last = labels.last, labels.allSatisfy({ !$0.isEmpty }) else { return nil }
        let decimal = last.utf8.allSatisfy { (48...57).contains($0) }
        let hexadecimal = last.hasPrefix("0x") && last.dropFirst(2).allSatisfy(\.isHexDigit)
        if decimal || hexadecimal {
            // Require standard dotted IPv4 so WebKit does not reinterpret shorthand addresses.
            guard labels.count == 4, labels.allSatisfy({ octet in
                guard let number = UInt8(octet) else { return false }
                return String(number) == String(octet)
            }) else { return nil }
            return name
        }
        return host
    }
}
