import Foundation

enum CompressionError: Error { case encodeFailed, decodeFailed }

/// Delta-encode Int32 array relative to the first element and return compressed Data.
func compressDeltaEncoded(_ first: Int32, deltas: [Int32]) throws -> Data {
    var buffer = Data()
    var firstLE = first.littleEndian
    withUnsafeBytes(of: &firstLE) { buffer.append(contentsOf: $0) }
    var countLE = Int32(deltas.count).littleEndian
    withUnsafeBytes(of: &countLE) { buffer.append(contentsOf: $0) }
    var tmp = deltas
    let data = tmp.withUnsafeMutableBytes { Data($0) }

    let compressed: Data
    do {
        compressed = try data.compressed(using: .lzfse)
    } catch {
        compressed = try data.compressed(using: .zlib)
    }

    buffer.append(compressed)
    return buffer
}

/// Decompress and reconstruct (first, deltas) from Data produced by compressDeltaEncoded.
func decompressDeltaEncoded(_ data: Data) throws -> (first: Int32, deltas: [Int32]) {
    guard data.count >= 8 else { throw CompressionError.decodeFailed }
    let first = data.prefix(4).withUnsafeBytes { $0.load(as: Int32.self) }.littleEndian
    let count = data.dropFirst(4).prefix(4).withUnsafeBytes { $0.load(as: Int32.self) }.littleEndian
    let payload = data.dropFirst(8)

    let raw: Data
    do {
        raw = try payload.decompressed(using: .lzfse)
    } catch {
        raw = try payload.decompressed(using: .zlib)
    }

    var deltas: [Int32] = Array(repeating: 0, count: Int(count))
    _ = deltas.withUnsafeMutableBytes { raw.copyBytes(to: $0) }
    return (first, deltas)
}

extension Data {
    @available(macOS 10.15, *)
    func compressed(using algorithm: NSData.CompressionAlgorithm) throws -> Data {
        try (self as NSData).compressed(using: algorithm) as Data
    }
    @available(macOS 10.15, *)
    func decompressed(using algorithm: NSData.CompressionAlgorithm) throws -> Data {
        try (self as NSData).decompressed(using: algorithm) as Data
    }
}
