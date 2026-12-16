import Foundation
import MCP

/// The MCP tools and resources. Every change goes through AppStore, so the UI updates live
/// and saving works exactly as it does for edits made in the app.
@MainActor
final class MCPTools {
    private let store: AppStore
    private var defs: [Def] = []

    struct Def {
        var name: String
        var title: String
        var description: String
        var schema: [String: Any]
        var annotations: MCP.Tool.Annotations
        var run: (Args) throws -> Any
    }

    struct ToolError: Error { let message: String }

    nonisolated static let instructions = """
    Content Hub is a content-planning app. Data is grouped by brand: call list_brands first to get brand ids. \
    Ideas live in the idea basket; content items are tracked through the statuses pending, working, scheduled and published. \
    Dates are yyyy-MM-dd. Before writing for a brand, read its writing style with get_brand. \
    Topics, platforms and formats must come from get_catalog. Changes show up in the app straight away.
    """

    init(store: AppStore) {
        self.store = store
        defs = makeTools()
    }

    /// Registers every tool, and the brand-style resource template, on an SDK server.
    nonisolated func register(on server: Server) async {
        let tools = await MainActor.run { self.defs.map { d in
            MCP.Tool(name: d.name, description: d.description, inputSchema: Self.value(d.schema),
                     title: d.title, annotations: d.annotations)
        } }
        for tool in tools {
            let name = tool.name
            await server.addTool(tool) { [self] arguments, _ in
                await self.run(name, arguments: arguments)
            }
        }
        let template = Resource.Template(
            uriTemplate: "contenthub://brands/{brand}/style", name: "brand-style",
            title: "Brand writing style", description: "How content for a brand should be written. Use a brand id from list_brands.",
            mimeType: "text/markdown")
        _ = try? await server.addResourceTemplate(template) { [self] uri, variables, _ in
            guard let text = await self.style(variables["brand"] ?? "") else {
                throw MCPError.invalidParams("Unknown brand in \(uri)")
            }
            return ReadResource.Result(contents: [.text(text, uri: uri, mimeType: "text/markdown")])
        }
    }

    private func run(_ name: String, arguments: [String: Value]) -> CallTool.Result {
        guard let def = defs.first(where: { $0.name == name }) else { return .error("Unknown tool: \(name)") }
        do {
            return .text(Self.encode(try def.run(Args(raw: Self.plain(arguments)))))
        } catch let e as ToolError {
            return .error(e.message)
        } catch {
            return .error(error.localizedDescription)
        }
    }

    private func style(_ brandID: String) -> String? {
        guard Brand.byID(brandID) != nil else { return nil }
        return store.brandSettings(brandID).style
    }

    /// [String: Any] (JSONSerialization) -> SDK Value
    private nonisolated static func value(_ object: [String: Any]) -> Value {
        guard let data = try? JSONSerialization.data(withJSONObject: object),
              let v = try? JSONDecoder().decode(Value.self, from: data) else { return ["type": "object"] }
        return v
    }

    /// SDK arguments -> [String: Any], so the tools can read them with Args.
    private static func plain(_ arguments: [String: Value]) -> [String: Any] {
        guard let data = try? JSONEncoder().encode(arguments),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
        return object
    }

    // MARK: Tool list

    private func makeTools() -> [Def] {
        let readOnly = MCP.Tool.Annotations(readOnlyHint: true, openWorldHint: false)
        let write = MCP.Tool.Annotations(readOnlyHint: false, destructiveHint: false, openWorldHint: false)
        let destroy = MCP.Tool.Annotations(readOnlyHint: false, destructiveHint: true, idempotentHint: true, openWorldHint: false)
        let statuses = ContentStatus.allCases.map(\.rawValue)

        return [
            Def(name: "list_brands", title: "List brands",
                 description: "List every brand with its id, description and how many ideas and content items it has.",
                 schema: S.object([:]), annotations: readOnly) { [unowned self] _ in
                Brand.all.map { b in
                    ["id": b.id, "name": b.name, "description": b.desc, "emoji": b.emoji,
                     "ideas": self.store.state.ideas.filter { $0.brand == b.id }.count,
                     "content": self.store.state.contents.filter { $0.brand == b.id }.count,
                     "prompts": self.store.brandSettings(b.id).prompts.count] as [String: Any]
                }
            },

            Def(name: "get_brand", title: "Get brand",
                 description: "Get one brand's writing style and saved prompts. Read this before drafting content for the brand.",
                 schema: S.object(["brand_id": S.string("Brand id from list_brands")], required: ["brand_id"]),
                 annotations: readOnly) { [unowned self] a in
                let b = try self.brand(a.required("brand_id"))
                let bs = self.store.brandSettings(b.id)
                return ["id": b.id, "name": b.name, "description": b.desc, "emoji": b.emoji, "style": bs.style,
                        "prompts": bs.prompts.map(Self.json)] as [String: Any]
            },

            Def(name: "get_catalog", title: "Get catalog",
                 description: "The allowed topics, platforms, formats and content statuses.",
                 schema: S.object([:]), annotations: readOnly) { _ in
                ["topics": Catalog.topics, "platforms": Catalog.platforms, "formats": Catalog.formats,
                 "statuses": ContentStatus.allCases.map { ["id": $0.rawValue, "name": $0.name] }] as [String: Any]
            },

            // Ideas
            Def(name: "list_ideas", title: "List ideas",
                 description: "List ideas in the idea basket, newest first. All filters are optional.",
                 schema: S.object([
                    "brand_id": S.string("Only this brand"),
                    "used": S.bool("true: only ideas already turned into content; false: only unused ones"),
                    "topic": S.string("Only this topic"),
                    "query": S.string("Text to find in the name or notes"),
                    "limit": S.integer("Most results to return (default 100)"),
                 ]), annotations: readOnly) { [unowned self] a in
                var list = self.store.state.ideas
                if let b = a.string("brand_id") { list = list.filter { $0.brand == b } }
                if let u = a.bool("used") { list = list.filter { $0.used == u } }
                if let t = a.string("topic") { list = list.filter { $0.topic.caseInsensitiveCompare(t) == .orderedSame } }
                if let q = a.string("query") { list = list.filter { $0.name.localizedCaseInsensitiveContains(q) || $0.notes.localizedCaseInsensitiveContains(q) } }
                return list.sorted { $0.created > $1.created }.prefix(max(1, a.int("limit") ?? 100)).map(Self.json)
            },

            Def(name: "create_idea", title: "Create idea",
                 description: "Add a new idea to a brand's idea basket.",
                 schema: S.object([
                    "brand_id": S.string("Brand id from list_brands"),
                    "name": S.string("Short title of the idea"),
                    "topic": S.string("One topic from get_catalog"),
                    "platforms": S.strings("Platforms from get_catalog"),
                    "notes": S.string("Details, hooks, outline"),
                 ], required: ["brand_id", "name"]), annotations: write) { [unowned self] a in
                var idea = Idea(id: UID.make())
                idea.brand = try self.brand(a.required("brand_id")).id
                idea.name = try a.required("name")
                if let t = a.string("topic") { idea.topic = try Self.pick(t, from: Catalog.topics, field: "topic") }
                if let p = a.strings("platforms") { idea.platforms = try Self.pickAll(p, from: Catalog.platforms, field: "platform") }
                idea.notes = a.string("notes") ?? ""
                return Self.json(self.store.upsertIdea(idea))
            },

            Def(name: "update_idea", title: "Update idea",
                 description: "Change an idea. Only the fields you pass are changed.",
                 schema: S.object([
                    "id": S.string("Idea id"),
                    "brand_id": S.string("Move to this brand"),
                    "name": S.string("New title"),
                    "topic": S.string("One topic from get_catalog, or empty to clear"),
                    "platforms": S.strings("Replaces the platform list"),
                    "notes": S.string("Replaces the notes"),
                    "used": S.bool("Mark as used or unused"),
                 ], required: ["id"]), annotations: write) { [unowned self] a in
                guard var idea = self.store.findIdea(try a.required("id")) else { throw ToolError(message: "No idea with that id.") }
                if let b = a.string("brand_id") { idea.brand = try self.brand(b).id }
                if let n = a.string("name") { idea.name = n }
                if let t = a.string(allowEmpty: "topic") { idea.topic = try t.isEmpty ? "" : Self.pick(t, from: Catalog.topics, field: "topic") }
                if let p = a.strings("platforms") { idea.platforms = try Self.pickAll(p, from: Catalog.platforms, field: "platform") }
                if let n = a.string(allowEmpty: "notes") { idea.notes = n }
                if let u = a.bool("used") { idea.used = u }
                return Self.json(self.store.upsertIdea(idea))
            },

            Def(name: "delete_idea", title: "Delete idea",
                 description: "Delete an idea and its images. Content made from it is kept but unlinked. Cannot be undone.",
                 schema: S.object(["id": S.string("Idea id")], required: ["id"]), annotations: destroy) { [unowned self] a in
                let id = try a.required("id")
                guard let idea = self.store.findIdea(id) else { throw ToolError(message: "No idea with that id.") }
                self.store.deleteIdea(id)
                return ["deleted": id, "name": idea.name]
            },

            Def(name: "idea_to_content", title: "Turn idea into content",
                 description: "Create a pending content item from an idea and mark the idea as used.",
                 schema: S.object(["id": S.string("Idea id")], required: ["id"]), annotations: write) { [unowned self] a in
                guard let idea = self.store.findIdea(try a.required("id")) else { throw ToolError(message: "No idea with that id.") }
                return Self.json(self.store.ideaToContent(idea))
            },

            // Content
            Def(name: "list_content", title: "List content",
                 description: "List content items in the tracker. All filters are optional.",
                 schema: S.object([
                    "brand_id": S.string("Only this brand"),
                    "status": S.enumeration(statuses, "Only this status"),
                    "date_from": S.string("Scheduled on or after this day, yyyy-MM-dd"),
                    "date_to": S.string("Scheduled on or before this day, yyyy-MM-dd"),
                    "unscheduled": S.bool("true: only items with no date"),
                    "query": S.string("Text to find in the name or notes"),
                    "limit": S.integer("Most results to return (default 100)"),
                 ]), annotations: readOnly) { [unowned self] a in
                var list = self.store.state.contents
                if let b = a.string("brand_id") { list = list.filter { $0.brand == b } }
                if let s = a.string("status") { list = list.filter { $0.status == s } }
                if let f = a.string("date_from") { list = list.filter { !$0.date.isEmpty && $0.date >= f } }
                if let t = a.string("date_to") { list = list.filter { !$0.date.isEmpty && $0.date <= t } }
                if let u = a.bool("unscheduled") { list = list.filter { $0.date.isEmpty == u } }
                if let q = a.string("query") { list = list.filter { $0.name.localizedCaseInsensitiveContains(q) || $0.notes.localizedCaseInsensitiveContains(q) } }
                return list.sorted { ($0.date.isEmpty ? "9999" : $0.date, $0.created) < ($1.date.isEmpty ? "9999" : $1.date, $1.created) }
                    .prefix(max(1, a.int("limit") ?? 100)).map(Self.json)
            },

            Def(name: "create_content", title: "Create content",
                 description: "Add a content item to the tracker.",
                 schema: S.object([
                    "brand_id": S.string("Brand id from list_brands"),
                    "name": S.string("Title"),
                    "platforms": S.strings("Platforms from get_catalog"),
                    "format": S.string("One format from get_catalog"),
                    "status": S.enumeration(statuses, "Default pending"),
                    "date": S.string("Publish day, yyyy-MM-dd"),
                    "link": S.string("URL of the published post"),
                    "notes": S.string("Script, caption or notes"),
                    "idea_id": S.string("Link to the idea it came from"),
                 ], required: ["brand_id", "name"]), annotations: write) { [unowned self] a in
                var c = ContentItem(id: UID.make())
                c.brand = try self.brand(a.required("brand_id")).id
                c.name = try a.required("name")
                try self.apply(a, to: &c)
                return Self.json(self.store.upsertContent(c))
            },

            Def(name: "update_content", title: "Update content",
                 description: "Change a content item, such as its status, date or notes. Only the fields you pass are changed; pass an empty string to clear date, link, format or idea_id.",
                 schema: S.object([
                    "id": S.string("Content id"),
                    "brand_id": S.string("Move to this brand"),
                    "name": S.string("New title"),
                    "platforms": S.strings("Replaces the platform list"),
                    "format": S.string("One format from get_catalog"),
                    "status": S.enumeration(statuses, "New status"),
                    "date": S.string("Publish day, yyyy-MM-dd"),
                    "link": S.string("URL of the published post"),
                    "notes": S.string("Replaces the notes"),
                    "idea_id": S.string("Link to an idea"),
                 ], required: ["id"]), annotations: write) { [unowned self] a in
                guard var c = self.store.findContent(try a.required("id")) else { throw ToolError(message: "No content item with that id.") }
                if let b = a.string("brand_id") { c.brand = try self.brand(b).id }
                if let n = a.string("name") { c.name = n }
                try self.apply(a, to: &c)
                return Self.json(self.store.upsertContent(c))
            },

            Def(name: "delete_content", title: "Delete content",
                 description: "Delete a content item and its images. Cannot be undone.",
                 schema: S.object(["id": S.string("Content id")], required: ["id"]), annotations: destroy) { [unowned self] a in
                let id = try a.required("id")
                guard let c = self.store.findContent(id) else { throw ToolError(message: "No content item with that id.") }
                self.store.deleteContent(id)
                return ["deleted": id, "name": c.name]
            },

            // Brand style and prompts
            Def(name: "set_brand_style", title: "Set brand writing style",
                 description: "Replace a brand's writing style guide (markdown).",
                 schema: S.object(["brand_id": S.string("Brand id"), "style": S.string("The full style guide")], required: ["brand_id", "style"]),
                 annotations: write) { [unowned self] a in
                let b = try self.brand(a.required("brand_id"))
                self.store.setBrandStyle(b.id, style: a.string(allowEmpty: "style") ?? "")
                return ["brand_id": b.id, "style": self.store.brandSettings(b.id).style]
            },

            Def(name: "save_prompt", title: "Save prompt",
                 description: "Add a prompt to a brand, or update one by passing its id.",
                 schema: S.object([
                    "brand_id": S.string("Brand id"),
                    "id": S.string("Prompt id, to update an existing prompt"),
                    "title": S.string("Prompt title"),
                    "category": S.string("Optional category"),
                    "body": S.string("The prompt text"),
                 ], required: ["brand_id", "title", "body"]), annotations: write) { [unowned self] a in
                let b = try self.brand(a.required("brand_id"))
                var p = PromptItem(id: a.string("id") ?? UID.make())
                if a.string("id") != nil, let existing = self.store.brandSettings(b.id).prompts.first(where: { $0.id == p.id }) { p = existing }
                p.title = try a.required("title")
                p.body = try a.required("body")
                if let c = a.string(allowEmpty: "category") { p.category = c }
                return Self.json(self.store.upsertPrompt(brand: b.id, prompt: p))
            },

            Def(name: "delete_prompt", title: "Delete prompt",
                 description: "Delete one of a brand's prompts. Cannot be undone.",
                 schema: S.object(["brand_id": S.string("Brand id"), "id": S.string("Prompt id")], required: ["brand_id", "id"]),
                 annotations: destroy) { [unowned self] a in
                let b = try self.brand(a.required("brand_id"))
                let id = try a.required("id")
                guard self.store.brandSettings(b.id).prompts.contains(where: { $0.id == id }) else { throw ToolError(message: "No prompt with that id in \(b.name).") }
                self.store.deletePrompt(brand: b.id, id: id)
                return ["deleted": id]
            },
        ]
    }

    // MARK: Validation

    private func brand(_ id: String) throws -> Brand {
        guard let b = Brand.byID(id) else {
            throw ToolError(message: "Unknown brand '\(id)'. Valid ids: \(Brand.all.map(\.id).joined(separator: ", ")).")
        }
        return b
    }

    /// Optional content fields shared by create_content and update_content.
    private func apply(_ a: Args, to c: inout ContentItem) throws {
        if let p = a.strings("platforms") { c.platforms = try Self.pickAll(p, from: Catalog.platforms, field: "platform") }
        if let f = a.string(allowEmpty: "format") { c.format = try f.isEmpty ? "" : Self.pick(f, from: Catalog.formats, field: "format") }
        if let s = a.string("status") {
            guard let status = ContentStatus(rawValue: s) else {
                throw ToolError(message: "Unknown status '\(s)'. Use one of: \(ContentStatus.allCases.map(\.rawValue).joined(separator: ", ")).")
            }
            c.status = status.rawValue
        }
        if let d = a.string(allowEmpty: "date") {
            guard d.isEmpty || parseISODate(d) != nil else { throw ToolError(message: "Dates must look like 2026-12-31.") }
            c.date = d
        }
        if let l = a.string(allowEmpty: "link") { c.link = l }
        if let n = a.string(allowEmpty: "notes") { c.notes = n }
        if let i = a.string(allowEmpty: "idea_id") {
            guard i.isEmpty || store.findIdea(i) != nil else { throw ToolError(message: "No idea with id '\(i)'.") }
            c.ideaId = i
        }
    }

    private static func pick(_ value: String, from options: [String], field: String) throws -> String {
        guard let match = options.first(where: { $0.caseInsensitiveCompare(value) == .orderedSame }) else {
            throw ToolError(message: "Unknown \(field) '\(value)'. Use one of: \(options.joined(separator: ", ")).")
        }
        return match
    }

    private static func pickAll(_ values: [String], from options: [String], field: String) throws -> [String] {
        try values.map { try pick($0, from: options, field: field) }
    }

    // MARK: JSON shapes

    private static func json(_ i: Idea) -> [String: Any] {
        ["id": i.id, "brand_id": i.brand, "name": i.name, "topic": i.topic, "platforms": i.platforms,
         "notes": i.notes, "used": i.used, "created": i.created, "image_count": i.images.count]
    }

    private static func json(_ c: ContentItem) -> [String: Any] {
        ["id": c.id, "brand_id": c.brand, "name": c.name, "platforms": c.platforms, "format": c.format,
         "status": c.status, "date": c.date, "link": c.link, "idea_id": c.ideaId, "notes": c.notes,
         "created": c.created, "image_count": c.images.count]
    }

    private static func json(_ p: PromptItem) -> [String: Any] {
        ["id": p.id, "title": p.title, "category": p.category, "body": p.body]
    }

    private static func encode(_ value: Any) -> String {
        guard JSONSerialization.isValidJSONObject(value),
              let data = try? JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]) else {
            return "\(value)"
        }
        return String(decoding: data, as: UTF8.self)
    }
}

/// Typed access to a tool call's arguments.
struct Args {
    let raw: [String: Any]

    /// A non-empty trimmed string, or nil.
    func string(_ key: String) -> String? {
        guard let s = (raw[key] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty else { return nil }
        return s
    }
    /// The string as given (may be empty, to clear a field), or nil when the key is absent.
    func string(allowEmpty key: String) -> String? { raw[key] as? String }

    func required(_ key: String) throws -> String {
        guard let s = string(key) else { throw MCPTools.ToolError(message: "'\(key)' is required.") }
        return s
    }
    func strings(_ key: String) -> [String]? { raw[key] as? [String] }
    func bool(_ key: String) -> Bool? { raw[key] as? Bool }
    func int(_ key: String) -> Int? { (raw[key] as? NSNumber)?.intValue }
}

/// JSON Schema builders for tool inputs.
enum S {
    static func object(_ props: [String: [String: Any]], required: [String] = []) -> [String: Any] {
        var o: [String: Any] = ["type": "object", "properties": props, "additionalProperties": false]
        if !required.isEmpty { o["required"] = required }
        return o
    }
    static func string(_ d: String) -> [String: Any] { ["type": "string", "description": d] }
    static func strings(_ d: String) -> [String: Any] { ["type": "array", "items": ["type": "string"], "description": d] }
    static func bool(_ d: String) -> [String: Any] { ["type": "boolean", "description": d] }
    static func integer(_ d: String) -> [String: Any] { ["type": "integer", "minimum": 1, "description": d] }
    static func enumeration(_ values: [String], _ d: String) -> [String: Any] { ["type": "string", "enum": values, "description": d] }
}
