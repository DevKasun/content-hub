import Foundation
import Combine

struct BackupFile: Codable {
    var version: Int = 2
    var ideas: [Idea] = []
    var contents: [ContentItem] = []
    var brands: [String: BrandSettings] = [:]
    var brandList: [Brand]? = nil
    var settings: AppSettings = AppSettings()
    var lastBackup: String? = nil
    var createdAt: String = ISO.now()
    var images: [String: String] = [:] // id -> data URL
}

enum ImportError: Error, LocalizedError {
    case notAContentHubBackup
    var errorDescription: String? {
        switch self {
        case .notAContentHubBackup: return "That file isn't a Content Hub backup."
        }
    }
}

@MainActor
final class AppStore: ObservableObject {
    @Published var state: AppState

    private let stateURL: URL
    private var saveWorkItem: DispatchWorkItem?

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ContentHub", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        stateURL = base.appendingPathComponent("state.json")

        if let data = try? Data(contentsOf: stateURL), let decoded = try? JSONDecoder().decode(AppState.self, from: data) {
            var s = decoded
            s.normalize()
            state = s
        } else {
            state = AppState.seeded()
        }
        syncBrandCatalog()
    }

    // MARK: Persistence
    func scheduleSave() {
        saveWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in self?.saveNow() }
        saveWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: item)
    }

    func saveNow() {
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: stateURL, options: .atomic)
    }

    // MARK: Lookups
    func brand(_ id: String) -> Brand? { Brand.byID(id) }

    func findIdea(_ id: String) -> Idea? { state.ideas.first { $0.id == id } }
    func findContent(_ id: String) -> ContentItem? { state.contents.first { $0.id == id } }
    func ideaIndex(_ id: String) -> Int? { state.ideas.firstIndex { $0.id == id } }
    func contentIndex(_ id: String) -> Int? { state.contents.firstIndex { $0.id == id } }

    func coverOf(images: [String], cover: String) -> String? {
        guard !images.isEmpty else { return nil }
        if !cover.isEmpty && images.contains(cover) { return cover }
        return images.first
    }

    func coverOfIdea(_ idea: Idea?) -> String? {
        guard let idea else { return nil }
        return coverOf(images: idea.images, cover: idea.cover)
    }

    /// Returns (imageId, fromIdea) for a content card's thumbnail: its own cover, else the linked idea's cover.
    func contentThumb(_ c: ContentItem) -> (id: String, fromIdea: Bool)? {
        if let own = coverOf(images: c.images, cover: c.cover) { return (own, false) }
        if !c.ideaId.isEmpty, let idea = findIdea(c.ideaId), let ic = coverOfIdea(idea) { return (ic, true) }
        return nil
    }

    func referencedImageIDs() -> Set<String> {
        var set = Set<String>()
        for i in state.ideas { set.formUnion(i.images) }
        for c in state.contents { set.formUnion(c.images) }
        return set
    }

    func cleanupImages() {
        let ref = referencedImageIDs()
        for id in ImageStore.shared.allIDs() where !ref.contains(id) {
            ImageStore.shared.delete(id)
        }
    }

    // MARK: Ideas
    @discardableResult
    func upsertIdea(_ idea: Idea) -> Idea {
        var idea = idea
        if let idx = ideaIndex(idea.id) {
            state.ideas[idx] = idea
        } else {
            if idea.created.isEmpty { idea.created = ISO.now() }
            state.ideas.append(idea)
        }
        scheduleSave()
        return idea
    }

    func deleteIdea(_ id: String) {
        state.ideas.removeAll { $0.id == id }
        for i in state.contents.indices where state.contents[i].ideaId == id {
            state.contents[i].ideaId = ""
        }
        cleanupImages()
        scheduleSave()
    }

    func toggleIdeaUsed(_ id: String) {
        guard let idx = ideaIndex(id) else { return }
        state.ideas[idx].used.toggle()
        scheduleSave()
    }

    /// Turns an idea into a new content item, mirroring ideaToContent() in the web app.
    @discardableResult
    func ideaToContent(_ idea: Idea) -> ContentItem {
        var c = ContentItem(id: UID.make())
        c.name = idea.name
        c.brand = idea.brand
        c.platforms = idea.platforms
        c.status = ContentStatus.pending.rawValue
        c.ideaId = idea.id
        c.notes = idea.notes
        c.created = ISO.now()
        state.contents.append(c)
        if let idx = ideaIndex(idea.id) { state.ideas[idx].used = true }
        scheduleSave()
        return c
    }

    // MARK: Content
    @discardableResult
    func upsertContent(_ item: ContentItem) -> ContentItem {
        var item = item
        if let idx = contentIndex(item.id) {
            state.contents[idx] = item
        } else {
            if item.created.isEmpty { item.created = ISO.now() }
            state.contents.append(item)
        }
        if !item.ideaId.isEmpty, let idx = ideaIndex(item.ideaId) {
            state.ideas[idx].used = true
        }
        scheduleSave()
        return item
    }

    func deleteContent(_ id: String) {
        state.contents.removeAll { $0.id == id }
        cleanupImages()
        scheduleSave()
    }

    func setContentStatus(_ id: String, status: ContentStatus) {
        guard let idx = contentIndex(id) else { return }
        state.contents[idx].status = status.rawValue
        scheduleSave()
    }

    func setContentDate(_ id: String, date: String) {
        guard let idx = contentIndex(id) else { return }
        state.contents[idx].date = date
        scheduleSave()
    }

    // MARK: Brands
    @discardableResult
    func addBrand(name: String, desc: String, emoji: String, hex: String) -> Brand {
        let brand = Brand(id: UID.make(), name: name, desc: desc, emoji: emoji, hex: hex, gradient: [hex, hex])
        state.brandList = Brand.all + [brand]
        state.brands[brand.id] = BrandSettings()
        syncBrandCatalog()
        scheduleSave()
        return brand
    }

    /// Returns false (no-op) if `id` is the only remaining brand — the app always needs at least one.
    @discardableResult
    func deleteBrand(_ id: String) -> Bool {
        guard Brand.all.count > 1 else { return false }
        state.brandList = Brand.all.filter { $0.id != id }
        state.brands.removeValue(forKey: id)
        state.ideas.removeAll { $0.brand == id }
        state.contents.removeAll { $0.brand == id }
        cleanupImages()
        syncBrandCatalog()
        scheduleSave()
        return true
    }

    private func syncBrandCatalog() {
        BrandStore.shared.replace(state.brandList ?? Brand.defaults)
    }

    // MARK: Brand settings / prompts
    func brandSettings(_ id: String) -> BrandSettings { state.brands[id] ?? BrandSettings() }

    func setBrandStyle(_ id: String, style: String) {
        var bs = brandSettings(id)
        bs.style = style
        state.brands[id] = bs
        scheduleSave()
    }

    @discardableResult
    func upsertPrompt(brand: String, prompt: PromptItem) -> PromptItem {
        var bs = brandSettings(brand)
        if let idx = bs.prompts.firstIndex(where: { $0.id == prompt.id }) {
            bs.prompts[idx] = prompt
        } else {
            bs.prompts.append(prompt)
        }
        state.brands[brand] = bs
        scheduleSave()
        return prompt
    }

    func deletePrompt(brand: String, id: String) {
        var bs = brandSettings(brand)
        bs.prompts.removeAll { $0.id == id }
        state.brands[brand] = bs
        scheduleSave()
    }

    // MARK: Appearance
    func setAppearance(_ mode: AppearanceMode) {
        state.settings.theme = mode.rawValue
        scheduleSave()
    }

    // MARK: Backup export / import (also reads the web app's backup JSON, same shape)
    func exportBackup() -> Data {
        state.lastBackup = ISO.now()
        scheduleSave()
        var out = BackupFile(version: state.version, ideas: state.ideas, contents: state.contents, brands: state.brands, brandList: state.brandList, settings: state.settings, lastBackup: state.lastBackup, createdAt: state.createdAt)
        for id in referencedImageIDs() {
            if let url = ImageStore.shared.dataURL(for: id) { out.images[id] = url }
        }
        return (try? JSONEncoder().encode(out)) ?? Data()
    }

    func importBackup(_ data: Data) throws {
        let decoder = JSONDecoder()
        guard let backup = try? decoder.decode(BackupFile.self, from: data) else {
            throw ImportError.notAContentHubBackup
        }
        ImageStore.shared.clearAll()
        for (id, dataURL) in backup.images {
            if let bytes = ImageStore.decodeDataURL(dataURL) { ImageStore.shared.storeRaw(id: id, data: bytes) }
        }
        var newState = AppState(version: backup.version, ideas: backup.ideas, contents: backup.contents, brands: backup.brands, brandList: backup.brandList, settings: backup.settings, lastBackup: backup.lastBackup, createdAt: backup.createdAt)
        newState.normalize()
        state = newState
        syncBrandCatalog()
        scheduleSave()
    }

    func eraseAll() {
        state = AppState.seeded()
        syncBrandCatalog()
        ImageStore.shared.clearAll()
        scheduleSave()
    }

    func storedBytes() -> Int {
        (try? Data(contentsOf: stateURL))?.count ?? 0
    }
}
