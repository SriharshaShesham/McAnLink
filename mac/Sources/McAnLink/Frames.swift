import Foundation

/// Phase 0 wire format shared with android/.../net/Frames.kt:
/// 4-byte big-endian length, then a UTF-8 JSON object whose keys mirror
/// proto/mcanlink.proto. Finishing Phase 0 swaps the body for a protobuf Envelope.
enum Frames {
    static let protocolVersion = 1
    static let maxFrame = 1 << 20

    static func encode(_ body: [String: Any]) throws -> Data {
        let json = try JSONSerialization.data(withJSONObject: body, options: [.sortedKeys])
        precondition(json.count <= maxFrame, "frame too large")
        var length = UInt32(json.count).bigEndian
        var out = Data(bytes: &length, count: 4)
        out.append(json)
        return out
    }

    static func envelope(_ type: String, id: UInt64, replyTo: UInt64 = 0, body: [String: Any] = [:]) -> [String: Any] {
        ["protocol_version": protocolVersion, "id": id, "reply_to": replyTo, type: body]
    }

    /// Pulls complete frames off the front of `buffer`, leaving any partial tail.
    static func drain(_ buffer: inout Data) throws -> [[String: Any]] {
        var frames: [[String: Any]] = []
        while buffer.count >= 4 {
            let length = Int(buffer.prefix(4).reduce(UInt32(0)) { ($0 << 8) | UInt32($1) })
            guard length > 0, length <= maxFrame else { throw FrameError.badLength(length) }
            guard buffer.count >= 4 + length else { break }
            let body = buffer.subdata(in: 4..<(4 + length))
            buffer.removeSubrange(0..<(4 + length))
            guard let object = try JSONSerialization.jsonObject(with: body) as? [String: Any] else {
                throw FrameError.notAnObject
            }
            frames.append(object)
        }
        return frames
    }

    /// Pulls one complete frame off the front of `buffer`, or nil if incomplete.
    static func next(_ buffer: inout Data) throws -> [String: Any]? {
        guard buffer.count >= 4 else { return nil }
        let start = buffer.startIndex
        let length = Int(buffer[start..<(start + 4)].reduce(UInt32(0)) { ($0 << 8) | UInt32($1) })
        guard length > 0, length <= maxFrame else { throw FrameError.badLength(length) }
        guard buffer.count >= 4 + length else { return nil }
        let body = buffer.subdata(in: (start + 4)..<(start + 4 + length))
        buffer.removeSubrange(start..<(start + 4 + length))
        guard let object = try JSONSerialization.jsonObject(with: body) as? [String: Any] else { throw FrameError.notAnObject }
        return object
    }

    enum FrameError: Error {
        case badLength(Int)
        case notAnObject
    }
}
