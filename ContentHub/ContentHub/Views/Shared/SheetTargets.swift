import Foundation

struct IdeaSheetTarget: Identifiable {
    let id = UUID()
    var ideaId: String? = nil
    var presetBrand: String = ""
}

struct ContentSheetTarget: Identifiable {
    let id = UUID()
    var contentId: String? = nil
    var presetBrand: String = ""
    var presetStatus: ContentStatus? = nil
    var presetDate: String = ""
}

struct PromptSheetTarget: Identifiable {
    let id = UUID()
    var brandId: String
    var promptId: String? = nil
}
