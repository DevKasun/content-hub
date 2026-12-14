import AppKit
import UniformTypeIdentifiers

final class ImageStore {
    static let shared = ImageStore()

    private let dir: URL
    private var cache: [String: NSImage] = [:]

    private init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ContentHub", isDirectory: true)
        dir = base.appendingPathComponent("Images", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    private func fileURL(_ id: String) -> URL { dir.appendingPathComponent(id) }

    func image(for id: String) -> NSImage? {
        if let cached = cache[id] { return cached }
        guard let data = try? Data(contentsOf: fileURL(id)), let img = NSImage(data: data) else { return nil }
        cache[id] = img
        return img
    }

    @discardableResult
    func store(data: Data) -> String {
        let id = UID.image()
        try? data.write(to: fileURL(id))
        cache.removeValue(forKey: id)
        return id
    }

    func storeRaw(id: String, data: Data) {
        try? data.write(to: fileURL(id))
        cache.removeValue(forKey: id)
    }

    func data(for id: String) -> Data? {
        try? Data(contentsOf: fileURL(id))
    }

    func delete(_ id: String) {
        try? FileManager.default.removeItem(at: fileURL(id))
        cache.removeValue(forKey: id)
    }

    func allIDs() -> [String] {
        (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []
    }

    func clearAll() {
        for id in allIDs() { delete(id) }
    }

    func storageSizeBytes() -> Int {
        var total = 0
        for id in allIDs() {
            if let v = try? FileManager.default.attributesOfItem(atPath: fileURL(id).path)[.size] as? Int { total += v }
        }
        return total
    }

    // MARK: Import a new image from disk/clipboard, resized like the web app (max 1600px, jpeg/png)
    func importImage(from data: Data, utType: UTType?) -> String? {
        guard let resized = ImageStore.resize(data: data, utType: utType) else { return nil }
        return store(data: resized)
    }

    static func resize(data: Data, utType: UTType?) -> Data? {
        // Keep animated GIFs untouched; everything else gets capped to a sane size.
        if utType == .gif { return data }
        guard let rep = NSBitmapImageRep(data: data) else { return data }
        let maxSide: CGFloat = 1600
        let w = CGFloat(rep.pixelsWide), hgt = CGFloat(rep.pixelsHigh)
        let scale = min(1, maxSide / max(w, hgt))
        if scale >= 1 && data.count < 900 * 1024 { return data }
        let newW = max(1, Int(w * scale)), newH = max(1, Int(hgt * scale))
        guard let image = NSImage(data: data) else { return data }
        let newImage = NSImage(size: NSSize(width: newW, height: newH))
        newImage.lockFocus()
        image.draw(in: NSRect(x: 0, y: 0, width: newW, height: newH), from: .zero, operation: .copy, fraction: 1)
        newImage.unlockFocus()
        guard let tiff = newImage.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff) else { return data }
        let isPNG = utType == .png
        if isPNG {
            return bitmap.representation(using: .png, properties: [:]) ?? data
        } else {
            let jpeg = bitmap.representation(using: .jpeg, properties: [.compressionFactor: 0.86])
            if let jpeg, jpeg.count < data.count { return jpeg }
            return data
        }
    }

    // MARK: Backup helpers (data URL <-> file), compatible with the web app's export/import format
    func dataURL(for id: String) -> String? {
        guard let data = data(for: id) else { return nil }
        let mime = ImageStore.sniffMime(data)
        return "data:\(mime);base64,\(data.base64EncodedString())"
    }

    static func sniffMime(_ data: Data) -> String {
        if data.count >= 8, data[0] == 0x89, data[1] == 0x50, data[2] == 0x4E, data[3] == 0x47 { return "image/png" }
        if data.count >= 3, data[0] == 0xFF, data[1] == 0xD8 { return "image/jpeg" }
        if data.count >= 4, data[0] == 0x47, data[1] == 0x49, data[2] == 0x46 { return "image/gif" }
        return "image/jpeg"
    }

    static func decodeDataURL(_ s: String) -> Data? {
        guard let commaRange = s.range(of: ",") else { return nil }
        let meta = s[s.startIndex..<commaRange.lowerBound]
        guard meta.contains("image/") else { return nil }
        let payload = String(s[commaRange.upperBound...])
        if meta.contains(";base64") {
            return Data(base64Encoded: payload)
        }
        return payload.removingPercentEncoding?.data(using: .utf8)
    }
}
