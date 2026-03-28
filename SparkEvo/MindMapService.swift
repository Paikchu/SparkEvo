//
//  MindMapService.swift
//  SparkEvo
//

import Foundation
import OSLog
import Supabase

protocol MindMapServicing: AnyObject {
    func bootstrapMaps() async throws -> [MindMapDocument]
    func generateMindMap(from prompt: String) async throws -> MindMapDocument
    func chatWithMap(_ document: MindMapDocument, prompt: String) async throws -> MindMapMutationResult
    func chatWithNode(_ document: MindMapDocument, nodeID: UUID, prompt: String) async throws -> MindMapMutationResult
    func addChildNode(to document: MindMapDocument, parentID: UUID, prompt: String) async throws -> MindMapMutationResult
    func deleteNode(from document: MindMapDocument, nodeID: UUID, prompt: String) async throws -> MindMapMutationResult
}

final class SupabaseMindMapService: MindMapServicing {
    private let client: SupabaseClient
    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "SparkEvo", category: "MindMapService")

    init(client: SupabaseClient = SupabaseClientProvider.shared) {
        self.client = client
    }

    func bootstrapMaps() async throws -> [MindMapDocument] {
        let response: MindMapDocumentsResponse = try await invokeLogged(
            "mind-map-list",
            decode: MindMapDocumentsResponse.decode(from:)
        )
        return response.documents.map(MindMapLayoutEngine.rebalanced)
    }

    func generateMindMap(from prompt: String) async throws -> MindMapDocument {
        struct Request: Encodable { let prompt: String }
        let response: MindMapDocumentResponse = try await invokeLogged(
            "create-mind-map",
            options: FunctionInvokeOptions(body: Request(prompt: prompt)),
            decode: MindMapDocumentResponse.decode(from:)
        )
        return MindMapLayoutEngine.rebalanced(document: response.document)
    }

    func chatWithMap(_ document: MindMapDocument, prompt: String) async throws -> MindMapMutationResult {
        struct Request: Encodable {
            let mapId: UUID
            let prompt: String
        }

        let response: MindMapMutationResult = try await invokeLogged(
            "mind-map-chat",
            options: FunctionInvokeOptions(body: Request(mapId: document.id, prompt: prompt)),
            decode: MindMapMutationResult.decode(from:)
        )
        return response.rebalanced()
    }

    func chatWithNode(_ document: MindMapDocument, nodeID: UUID, prompt: String) async throws -> MindMapMutationResult {
        struct Request: Encodable {
            let mapId: UUID
            let nodeId: UUID
            let prompt: String
        }

        let response: MindMapMutationResult = try await invokeLogged(
            "mind-map-node-chat",
            options: FunctionInvokeOptions(body: Request(mapId: document.id, nodeId: nodeID, prompt: prompt)),
            decode: MindMapMutationResult.decode(from:)
        )
        return response.rebalanced()
    }

    func addChildNode(to document: MindMapDocument, parentID: UUID, prompt: String) async throws -> MindMapMutationResult {
        struct Request: Encodable {
            let mapId: UUID
            let parentId: UUID
            let prompt: String
        }

        let response: MindMapMutationResult = try await invokeLogged(
            "mind-map-add-node",
            options: FunctionInvokeOptions(body: Request(mapId: document.id, parentId: parentID, prompt: prompt)),
            decode: MindMapMutationResult.decode(from:)
        )
        return response.rebalanced()
    }

    func deleteNode(from document: MindMapDocument, nodeID: UUID, prompt: String) async throws -> MindMapMutationResult {
        struct Request: Encodable {
            let mapId: UUID
            let nodeId: UUID
            let prompt: String
        }

        let response: MindMapMutationResult = try await invokeLogged(
            "mind-map-delete-node",
            options: FunctionInvokeOptions(body: Request(mapId: document.id, nodeId: nodeID, prompt: prompt)),
            decode: MindMapMutationResult.decode(from:)
        )
        return response.rebalanced()
    }

    private func invokeLogged<Response: Sendable>(
        _ functionName: String,
        options: FunctionInvokeOptions = .init(),
        decode: @escaping (Data) throws -> Response
    ) async throws -> Response {
        do {
            return try await client.functions.invoke(functionName, options: options) { data, httpResponse in
                let body = Self.string(from: data)
                self.logger.log(
                    "Function \(functionName, privacy: .public) responded with status \(httpResponse.statusCode, privacy: .public): \(body, privacy: .public)"
                )

                do {
                    return try decode(data)
                } catch {
                    self.logger.error(
                        "Function \(functionName, privacy: .public) decode failed: \(String(describing: error), privacy: .public)"
                    )
                    throw error
                }
            }
        } catch let error as FunctionsError {
            switch error {
            case .httpError(let code, let data):
                logger.error(
                    "Function \(functionName, privacy: .public) HTTP error \(code, privacy: .public): \(Self.string(from: data), privacy: .public)"
                )
            case .relayError:
                logger.error("Function \(functionName, privacy: .public) relay error")
            }
            throw error
        } catch {
            logger.error(
                "Function \(functionName, privacy: .public) unexpected error: \(String(describing: error), privacy: .public)"
            )
            throw error
        }
    }

    private static func string(from data: Data) -> String {
        if let utf8 = String(data: data, encoding: .utf8), utf8.isEmpty == false {
            return utf8
        }
        return "<\(data.count) bytes>"
    }
}

final class MockMindMapService: MindMapServicing {
    func bootstrapMaps() async throws -> [MindMapDocument] {
        [
            buildInitialMap(from: "Eco-friendly cafe for urban professionals with zero-waste operations, modular interiors, and a membership ritual that turns repeat visits into community events.")
        ]
    }

    func generateMindMap(from prompt: String) async throws -> MindMapDocument {
        try await Task.sleep(for: .milliseconds(160))
        return buildInitialMap(from: prompt)
    }

    func chatWithMap(_ document: MindMapDocument, prompt: String) async throws -> MindMapMutationResult {
        try await Task.sleep(for: .milliseconds(120))

        let normalized = prompt.lowercased()

        if normalized.contains("why") || normalized.contains("what") || normalized.contains("summarize") || normalized.contains("explain") {
            let patch = MindMapPatch(
                mapId: document.id,
                baseVersion: document.version,
                scope: .mapEdit,
                assistantMessage: summary(for: document),
                operations: []
            )
            let updated = try document.applying(patch: patch, actor: .ai)
            return MindMapMutationResult(document: updated, patch: patch)
        }

        let newNodes = makeBranchTitles(from: prompt, fallbackPrefix: "New Branch", count: 2)
        let operations = newNodes.map { branch in
            MindMapOperation.addNode(
                tempID: UUID(),
                parentID: document.rootNodeID,
                kind: branch.kind,
                title: branch.title,
                summary: branch.summary,
                relationFromParent: branch.kind == .action ? .leadsTo : .expands,
                style: style(for: branch.kind),
                importance: 0.72
            )
        }

        let patch = MindMapPatch(
            mapId: document.id,
            baseVersion: document.version,
            scope: .mapEdit,
            assistantMessage: "I expanded the full map with \(operations.count) new branches and tightened the structure around your latest direction.",
            operations: operations
        )
        let updated = try document.applying(patch: patch, actor: .ai)
        return MindMapMutationResult(document: updated, patch: patch)
    }

    func chatWithNode(_ document: MindMapDocument, nodeID: UUID, prompt: String) async throws -> MindMapMutationResult {
        try await Task.sleep(for: .milliseconds(120))

        guard let node = document.node(id: nodeID) else {
            throw MindMapError.nodeNotFound(nodeID)
        }

        let refinedSummary = refinedSummary(for: node, prompt: prompt)
        let childSuggestions = makeBranchTitles(from: prompt, fallbackPrefix: "Follow-up", count: 2)

        var operations: [MindMapOperation] = [
            .updateNode(
                nodeID: nodeID,
                title: nil,
                summary: refinedSummary,
                kind: node.kind == .idea && prompt.lowercased().contains("action") ? .action : nil,
                style: nil,
                importance: min(1, node.importance + 0.05)
            )
        ]

        operations += childSuggestions.map {
            .addNode(
                tempID: UUID(),
                parentID: nodeID,
                kind: $0.kind,
                title: $0.title,
                summary: $0.summary,
                relationFromParent: $0.kind == .question ? .questions : .expands,
                style: style(for: $0.kind),
                importance: 0.66
            )
        }

        let patch = MindMapPatch(
            mapId: document.id,
            baseVersion: document.version,
            scope: .nodeEdit,
            assistantMessage: "I refined that branch and added concrete follow-up nodes to make it easier to act on.",
            operations: operations
        )
        let updated = try document.applying(patch: patch, actor: .ai)
        return MindMapMutationResult(document: updated, patch: patch)
    }

    func addChildNode(to document: MindMapDocument, parentID: UUID, prompt: String) async throws -> MindMapMutationResult {
        try await Task.sleep(for: .milliseconds(90))

        let branch = makeBranchTitles(from: prompt, fallbackPrefix: "Added Node", count: 1).first
            ?? (title: "Added Node", summary: prompt, kind: MindMapNodeKind.note)

        let patch = MindMapPatch(
            mapId: document.id,
            baseVersion: document.version,
            scope: .nodeEdit,
            assistantMessage: "I added a new child node under the selected branch.",
            operations: [
                .addNode(
                    tempID: UUID(),
                    parentID: parentID,
                    kind: branch.kind,
                    title: branch.title,
                    summary: branch.summary,
                    relationFromParent: branch.kind == .action ? .leadsTo : .expands,
                    style: style(for: branch.kind),
                    importance: 0.65
                )
            ]
        )
        let updated = try document.applying(patch: patch, actor: .ai)
        return MindMapMutationResult(document: updated, patch: patch)
    }

    func deleteNode(from document: MindMapDocument, nodeID: UUID, prompt: String) async throws -> MindMapMutationResult {
        let patch = MindMapPatch(
            mapId: document.id,
            baseVersion: document.version,
            scope: .nodeEdit,
            assistantMessage: "Deleted that branch and rebalanced the map.",
            operations: [.deleteNode(nodeID: nodeID, cascade: true)]
        )
        let updated = try document.applying(patch: patch, actor: .user)
        return MindMapMutationResult(document: updated, patch: patch)
    }

    private func buildInitialMap(from prompt: String) -> MindMapDocument {
        let now = Date()
        let mapID = UUID()
        let rootID = UUID()

        var nodes: [MindMapNode] = [
            MindMapNode(
                id: rootID,
                mapID: mapID,
                parentID: nil,
                kind: .root,
                title: rootTitle(for: prompt),
                summary: prompt.trimmingCharacters(in: .whitespacesAndNewlines),
                position: .zero,
                style: .root,
                importance: 1,
                source: .ai,
                metadata: [:],
                createdAt: now,
                updatedAt: now
            )
        ]
        var edges: [MindMapEdge] = []

        let branches = makeBranchTitles(from: prompt, fallbackPrefix: "Insight", count: 4)
        for branch in branches {
            let branchID = UUID()
            nodes.append(
                MindMapNode(
                    id: branchID,
                    mapID: mapID,
                    parentID: rootID,
                    kind: branch.kind,
                    title: branch.title,
                    summary: branch.summary,
                    position: .zero,
                    style: style(for: branch.kind),
                    importance: branch.kind == .action ? 0.82 : 0.7,
                    source: .ai,
                    metadata: [:],
                    createdAt: now,
                    updatedAt: now
                )
            )
            edges.append(
                MindMapEdge(
                    id: UUID(),
                    mapID: mapID,
                    from: rootID,
                    to: branchID,
                    relation: branch.kind == .action ? .leadsTo : .expands,
                    createdAt: now
                )
            )

            let childIdeas = makeChildren(for: branch, mapID: mapID, parentID: branchID, date: now)
            nodes.append(contentsOf: childIdeas.nodes)
            edges.append(contentsOf: childIdeas.edges)
        }

        var document = MindMapDocument(
            id: mapID,
            title: rootTitle(for: prompt),
            status: .ready,
            version: 1,
            rootNodeID: rootID,
            nodes: nodes,
            edges: edges,
            chatMessages: [
                MindMapChatMessage(
                    id: UUID(),
                    mapID: mapID,
                    scope: .map,
                    nodeID: nil,
                    role: .assistant,
                    content: "I expanded your spark into a hybrid map with idea branches and an action layer.",
                    createdAt: now
                )
            ],
            createdAt: now,
            updatedAt: now
        )
        document = MindMapLayoutEngine.rebalanced(document: document)
        return document
    }

    private func rootTitle(for prompt: String) -> String {
        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed
            .split(whereSeparator: { ".!?\n".contains($0) })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.isEmpty == false }

        if let first = parts.first {
            return String(first.prefix(42))
        }

        return "Untitled Spark"
    }

    private func makeBranchTitles(
        from prompt: String,
        fallbackPrefix: String,
        count: Int
    ) -> [(title: String, summary: String, kind: MindMapNodeKind)] {
        let sanitized = prompt.replacingOccurrences(of: "\n", with: " ")
        let components = sanitized
            .split(whereSeparator: { ".!?,".contains($0) })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.count > 3 }

        let seedKinds: [MindMapNodeKind] = [.idea, .insight, .question, .action, .risk, .task]

        let derived = components.prefix(count).enumerated().map { index, component in
            let kind = seedKinds[index % seedKinds.count]
            return (
                title: normalizedTitle(from: component, fallback: "\(fallbackPrefix) \(index + 1)"),
                summary: component,
                kind: kind
            )
        }

        if derived.count == count {
            return Array(derived)
        }

        var filled = Array(derived)
        while filled.count < count {
            let index = filled.count + 1
            let kind = seedKinds[index % seedKinds.count]
            filled.append((
                title: "\(fallbackPrefix) \(index)",
                summary: "A focused \(kind.rawValue) branch derived from the spark.",
                kind: kind
            ))
        }

        return filled
    }

    private func makeChildren(
        for branch: (title: String, summary: String, kind: MindMapNodeKind),
        mapID: UUID,
        parentID: UUID,
        date: Date
    ) -> (nodes: [MindMapNode], edges: [MindMapEdge]) {
        let childKinds: [MindMapNodeKind]
        switch branch.kind {
        case .action, .task:
            childKinds = [.task, .task]
        case .question:
            childKinds = [.insight, .action]
        case .risk:
            childKinds = [.question, .action]
        default:
            childKinds = [.insight, .action]
        }

        let childSummaries = [
            "Clarify what makes this branch valuable in the final product.",
            "Translate this branch into a visible next step the user can take."
        ]

        let nodes = childKinds.enumerated().map { index, kind in
            MindMapNode(
                id: UUID(),
                mapID: mapID,
                parentID: parentID,
                kind: kind,
                title: kind == .task ? "Ship \(branch.title)" : "\(branch.title) \(index == 0 ? "Angle" : "Next Step")",
                summary: childSummaries[index],
                position: .zero,
                style: style(for: kind),
                importance: kind == .task ? 0.78 : 0.58,
                source: .ai,
                metadata: [:],
                createdAt: date,
                updatedAt: date
            )
        }

        let edges = nodes.map {
            MindMapEdge(
                id: UUID(),
                mapID: mapID,
                from: parentID,
                to: $0.id,
                relation: $0.kind == .task ? .leadsTo : .supports,
                createdAt: date
            )
        }

        return (nodes, edges)
    }

    private func normalizedTitle(from text: String, fallback: String) -> String {
        let words = text
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)
            .filter { $0.count > 1 }
        guard words.isEmpty == false else { return fallback }
        return words.prefix(4).joined(separator: " ").capitalized
    }

    private func refinedSummary(for node: MindMapNode, prompt: String) -> String {
        "\(node.summary) Refined with focus on: \(prompt.trimmingCharacters(in: .whitespacesAndNewlines))."
    }

    private func style(for kind: MindMapNodeKind) -> MindMapNodeStyle {
        switch kind {
        case .root: .root
        case .idea, .insight: .idea
        case .question: .question
        case .action, .task: .action
        case .risk: .risk
        case .note: .note
        }
    }

    private func summary(for document: MindMapDocument) -> String {
        let actionCount = document.nodes.filter { $0.kind == .action || $0.kind == .task }.count
        return "This map currently has \(document.nodes.count) nodes, \(actionCount) action-oriented items, and a root theme of “\(document.title)”. The strongest branches are the ones closest to execution."
    }
}

private extension MindMapMutationResult {
    func rebalanced() -> MindMapMutationResult {
        MindMapMutationResult(
            document: MindMapLayoutEngine.rebalanced(document: document),
            patch: patch
        )
    }
}
