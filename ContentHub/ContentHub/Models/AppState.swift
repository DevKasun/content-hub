import Foundation

struct Idea: Identifiable, Codable, Equatable {
    var id: String
    var name: String = ""
    var brand: String = ""
    var topic: String = ""
    var platforms: [String] = []
    var notes: String = ""
    var used: Bool = false
    var images: [String] = []
    var cover: String = ""
    var created: String = ISO.now()
}

struct ContentItem: Identifiable, Codable, Equatable {
    var id: String
    var name: String = ""
    var brand: String = ""
    var platforms: [String] = []
    var format: String = ""
    var status: String = ContentStatus.pending.rawValue
    var date: String = ""
    var link: String = ""
    var ideaId: String = ""
    var notes: String = ""
    var images: [String] = []
    var cover: String = ""
    var created: String = ISO.now()

    var statusEnum: ContentStatus {
        get { ContentStatus.byID(status) }
        set { status = newValue.rawValue }
    }
}

struct PromptItem: Identifiable, Codable, Equatable {
    var id: String
    var title: String = ""
    var category: String = ""
    var body: String = ""
}

struct BrandSettings: Codable, Equatable {
    var style: String = ""
    var prompts: [PromptItem] = []
}

struct AppSettings: Codable, Equatable {
    var theme: String = "auto" // auto | light | dark
}

struct AppState: Codable, Equatable {
    var version: Int = 2
    var ideas: [Idea] = []
    var contents: [ContentItem] = []
    var brands: [String: BrandSettings] = [:]
    var brandList: [Brand]? = nil
    var settings: AppSettings = AppSettings()
    var lastBackup: String? = nil
    var createdAt: String = ISO.now()

    static func seeded() -> AppState {
        var s = AppState()
        s.brandList = Brand.defaults
        for b in Brand.defaults { s.brands[b.id] = BrandSettings() }
        s.brands["devkasun"]?.style = Seed.devkasunStyle
        s.brands["devkasun"]?.prompts = Seed.devkasunPrompts.map {
            PromptItem(id: UID.make(), title: $0.title, category: $0.category, body: $0.body)
        }
        return s
    }

    mutating func normalize() {
        if brandList == nil || brandList!.isEmpty { brandList = Brand.defaults }
        for b in brandList! where brands[b.id] == nil {
            brands[b.id] = BrandSettings()
        }
        version = 2
    }
}

enum ISO {
    static func now() -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.string(from: Date())
    }
}

enum UID {
    static func make() -> String {
        let t = String(Int(Date().timeIntervalSince1970 * 1000), radix: 36)
        let r = String(UUID().uuidString.lowercased().replacingOccurrences(of: "-", with: "").prefix(8))
        return t + r
    }
    static func image() -> String { "img_" + make() }
}

func todayISODate() -> String {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd"
    f.timeZone = .current
    return f.string(from: Date())
}

func formatDisplayDate(_ iso: String) -> String {
    guard !iso.isEmpty else { return "" }
    let parts = iso.split(separator: "-")
    guard parts.count == 3, let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]) else { return iso }
    var comps = DateComponents()
    comps.year = y; comps.month = m; comps.day = d
    guard let date = Calendar.current.date(from: comps) else { return iso }
    let f = DateFormatter()
    let currentYear = Calendar.current.component(.year, from: Date())
    f.dateFormat = (y != currentYear) ? "MMM d, yyyy" : "MMM d"
    return f.string(from: date)
}

private let isoDayFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd"
    f.locale = Locale(identifier: "en_US_POSIX")
    f.timeZone = .current
    return f
}()

func parseISODate(_ s: String) -> Date? {
    guard !s.isEmpty else { return nil }
    return isoDayFormatter.date(from: s)
}

func formatISODate(_ d: Date) -> String { isoDayFormatter.string(from: d) }

func safeURL(_ s: String) -> URL? {
    guard let u = URL(string: s), let scheme = u.scheme?.lowercased(), scheme == "http" || scheme == "https" else { return nil }
    return u
}
