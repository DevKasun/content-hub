import SwiftUI

struct Brand: Identifiable, Hashable, Codable {
    var id: String
    var name: String
    var desc: String = ""
    var emoji: String = "🏷️"
    var hex: String = "#6366f1"
    var gradient: [String] = ["#6366f1", "#6366f1"]

    var color: Color { Color(hex: hex) }
    var gradientColors: [Color] { gradient.map { Color(hex: $0) } }

    static let defaults: [Brand] = [
        Brand(id: "devkasun", name: "DevKasun", desc: "Official developer and personal content", emoji: "👨‍💻", hex: "#3b82f6", gradient: ["#2563eb", "#60a5fa"]),
        Brand(id: "studio", name: "DevKasun Studio", desc: "Digital agency", emoji: "🏢", hex: "#8b5cf6", gradient: ["#7c3aed", "#c084fc"]),
        Brand(id: "kasun", name: "Kasun Lakshitha", desc: "Real life content: travel and vlogs", emoji: "🌍", hex: "#10b981", gradient: ["#059669", "#34d399"]),
        Brand(id: "ayko", name: "AYKO", desc: "Products for content creators", emoji: "🛍️", hex: "#f59e0b", gradient: ["#ea580c", "#fbbf24"])
    ]

    static var all: [Brand] { BrandStore.shared.brands }

    static func byID(_ id: String?) -> Brand? {
        guard let id else { return nil }
        return all.first { $0.id == id }
    }
}

/// Mirrors ImageStore.shared: an in-memory cache of the current brand list, kept in sync by
/// AppStore so views that read `Brand.all`/`Brand.byID` without a store reference stay current.
final class BrandStore {
    static let shared = BrandStore()
    private init() {}
    private(set) var brands: [Brand] = Brand.defaults
    func replace(_ list: [Brand]) { brands = list.isEmpty ? Brand.defaults : list }
}

enum ContentStatus: String, CaseIterable, Codable, Identifiable, Hashable {
    case pending, working, scheduled, published
    var id: String { rawValue }

    var name: String {
        switch self {
        case .pending: return "Pending"
        case .working: return "Working on it"
        case .scheduled: return "Scheduled"
        case .published: return "Published"
        }
    }
    var emoji: String {
        switch self {
        case .pending: return "🟡"
        case .working: return "🔵"
        case .scheduled: return "⏳"
        case .published: return "✅"
        }
    }
    var hex: String {
        switch self {
        case .pending: return "#eab308"
        case .working: return "#3b82f6"
        case .scheduled: return "#ec4899"
        case .published: return "#10b981"
        }
    }
    var color: Color { Color(hex: hex) }

    static func byID(_ id: String) -> ContentStatus { ContentStatus(rawValue: id) ?? .pending }
}

enum Catalog {
    static let topics = ["Hot", "Deep talk", "YT Short", "Updates/News", "Tutorial", "Vlog", "Product", "Service", "Behind the scenes"]
    static let platforms = ["YouTube", "YouTube Shorts", "TikTok", "Instagram", "Facebook", "LinkedIn", "Blog"]
    static let formats = ["Long video", "Short or Reel", "Post", "Carousel", "Story", "Article"]
}
