//
//  MindMapModels.swift
//  SparkEvo
//

import Foundation
import CoreGraphics

enum MindMapStatus: String, Codable, Sendable {
    case queued
    case processing
    case ready
    case failed
    case archived
}

enum MindMapNodeKind: String, Codable, CaseIterable, Sendable {
    case root
    case idea
    case insight
    case question
    case action
    case task
    case risk
    case note
}

enum MindMapEdgeRelation: String, Codable, Sendable {
    case expands
    case supports
    case questions
    case leadsTo = "leads_to"
    case dependsOn = "depends_on"
    case contradicts
}

enum MindMapActorType: String, Codable, Sendable {
    case user
    case ai
    case system
}

enum MindMapPatchScope: String, Codable, Sendable {
    case initialGenerate = "initial_generate"
    case nodeEdit = "node_edit"
    case mapEdit = "map_edit"
    case layoutOnly = "layout_only"
}

enum MindMapLayoutStrategy: String, Codable, Sendable {
    case radial
    case hierarchical
    case hybrid
}

struct MindMapPoint: Codable, Hashable, Sendable {
    var x: CGFloat
    var y: CGFloat

    static let zero = MindMapPoint(x: 0, y: 0)

    var cgPoint: CGPoint { CGPoint(x: x, y: y) }
}

struct MindMapNodeStyle: Codable, Hashable, Sendable {
    var color: String
    var icon: String

    static let root = MindMapNodeStyle(color: "indigo", icon: "brain.head.profile")
    static let idea = MindMapNodeStyle(color: "sky", icon: "lightbulb")
    static let action = MindMapNodeStyle(color: "mint", icon: "checkmark.circle")
    static let question = MindMapNodeStyle(color: "amber", icon: "questionmark.circle")
    static let risk = MindMapNodeStyle(color: "rose", icon: "exclamationmark.triangle")
    static let note = MindMapNodeStyle(color: "slate", icon: "note.text")
}

struct MindMapNode: Identifiable, Codable, Hashable, Sendable {
    var id: UUID
    var mapID: UUID
    var parentID: UUID?
    var kind: MindMapNodeKind
    var title: String
    var summary: String
    var position: MindMapPoint
    var style: MindMapNodeStyle
    var importance: Double
    var source: MindMapActorType
    var metadata: [String: String]
    var createdAt: Date
    var updatedAt: Date
}

struct MindMapEdge: Identifiable, Codable, Hashable, Sendable {
    var id: UUID
    var mapID: UUID
    var from: UUID
    var to: UUID
    var relation: MindMapEdgeRelation
    var createdAt: Date
}

struct MindMapChatMessage: Identifiable, Codable, Hashable, Sendable {
    enum Scope: String, Codable, Sendable {
        case map
        case node
    }

    enum Role: String, Codable, Sendable {
        case system
        case user
        case assistant
    }

    var id: UUID
    var mapID: UUID
    var scope: Scope
    var nodeID: UUID?
    var role: Role
    var content: String
    var createdAt: Date
}

struct MindMapPositionUpdate: Codable, Hashable, Sendable {
    var nodeID: UUID
    var position: MindMapPoint
}

enum MindMapOperation: Codable, Hashable, Sendable {
    case addNode(
        tempID: UUID,
        parentID: UUID?,
        kind: MindMapNodeKind,
        title: String,
        summary: String,
        relationFromParent: MindMapEdgeRelation,
        style: MindMapNodeStyle,
        importance: Double
    )
    case updateNode(
        nodeID: UUID,
        title: String?,
        summary: String?,
        kind: MindMapNodeKind?,
        style: MindMapNodeStyle?,
        importance: Double?
    )
    case deleteNode(nodeID: UUID, cascade: Bool)
    case moveNode(nodeID: UUID, newParentID: UUID?, position: MindMapPoint?)
    case rebalanceLayout(positions: [MindMapPositionUpdate], strategy: MindMapLayoutStrategy)
}

struct MindMapPatch: Codable, Hashable, Sendable {
    var mapId: UUID
    var baseVersion: Int
    var scope: MindMapPatchScope
    var assistantMessage: String
    var operations: [MindMapOperation]
}

enum MindMapError: Error, LocalizedError {
    case patchTargetsWrongMap
    case versionConflict(expected: Int, received: Int)
    case nodeNotFound(UUID)
    case cannotDeleteRoot

    var errorDescription: String? {
        switch self {
        case .patchTargetsWrongMap:
            "The patch targeted the wrong mind map."
        case let .versionConflict(expected, received):
            "The patch version \(received) does not match the current map version \(expected)."
        case let .nodeNotFound(nodeID):
            "The requested node \(nodeID.uuidString) could not be found."
        case .cannotDeleteRoot:
            "The root node cannot be deleted."
        }
    }
}

struct MindMapDocument: Identifiable, Codable, Hashable, Sendable {
    var id: UUID
    var title: String
    var status: MindMapStatus
    var version: Int
    var rootNodeID: UUID
    var nodes: [MindMapNode]
    var edges: [MindMapEdge]
    var chatMessages: [MindMapChatMessage]
    var createdAt: Date
    var updatedAt: Date

    var rootNode: MindMapNode? {
        nodes.first(where: { $0.id == rootNodeID })
    }

    var userVisibleChatMessages: [MindMapChatMessage] {
        chatMessages.filter { $0.role == .assistant }
    }

    func node(id: UUID) -> MindMapNode? {
        nodes.first(where: { $0.id == id })
    }

    func children(of nodeID: UUID) -> [MindMapNode] {
        nodes
            .filter { $0.parentID == nodeID }
            .sorted { lhs, rhs in
                if lhs.position.y == rhs.position.y {
                    return lhs.position.x < rhs.position.x
                }
                return lhs.position.y < rhs.position.y
            }
    }

    func descendants(of nodeID: UUID) -> [MindMapNode] {
        let childNodes = children(of: nodeID)
        return childNodes + childNodes.flatMap { descendants(of: $0.id) }
    }

    func appendingChatMessage(
        role: MindMapChatMessage.Role,
        content: String,
        scope: MindMapChatMessage.Scope,
        nodeID: UUID? = nil
    ) -> MindMapDocument {
        var copy = self
        copy.chatMessages.append(
            MindMapChatMessage(
                id: UUID(),
                mapID: id,
                scope: scope,
                nodeID: nodeID,
                role: role,
                content: content,
                createdAt: Date()
            )
        )
        copy.updatedAt = Date()
        return copy
    }

    func applying(patch: MindMapPatch, actor: MindMapActorType) throws -> MindMapDocument {
        guard patch.mapId == id else {
            throw MindMapError.patchTargetsWrongMap
        }

        guard patch.baseVersion == version else {
            throw MindMapError.versionConflict(expected: version, received: patch.baseVersion)
        }

        var next = self
        let now = Date()

        for operation in patch.operations {
            switch operation {
            case let .addNode(tempID, parentID, kind, title, summary, relationFromParent, style, importance):
                let node = MindMapNode(
                    id: tempID,
                    mapID: id,
                    parentID: parentID,
                    kind: kind,
                    title: title,
                    summary: summary,
                    position: .zero,
                    style: style,
                    importance: importance,
                    source: actor,
                    metadata: [:],
                    createdAt: now,
                    updatedAt: now
                )
                next.nodes.append(node)

                if let parentID {
                    next.edges.append(
                        MindMapEdge(
                            id: UUID(),
                            mapID: id,
                            from: parentID,
                            to: tempID,
                            relation: relationFromParent,
                            createdAt: now
                        )
                    )
                }

            case let .updateNode(nodeID, title, summary, kind, style, importance):
                guard let index = next.nodes.firstIndex(where: { $0.id == nodeID }) else {
                    throw MindMapError.nodeNotFound(nodeID)
                }

                if let title { next.nodes[index].title = title }
                if let summary { next.nodes[index].summary = summary }
                if let kind { next.nodes[index].kind = kind }
                if let style { next.nodes[index].style = style }
                if let importance { next.nodes[index].importance = importance }
                next.nodes[index].updatedAt = now

            case let .deleteNode(nodeID, cascade):
                guard nodeID != next.rootNodeID else {
                    throw MindMapError.cannotDeleteRoot
                }

                let targetIDs = Set([nodeID] + (cascade ? next.descendants(of: nodeID).map(\.id) : []))
                next.nodes.removeAll(where: { targetIDs.contains($0.id) })
                next.edges.removeAll(where: { targetIDs.contains($0.from) || targetIDs.contains($0.to) })

            case let .moveNode(nodeID, newParentID, position):
                guard let index = next.nodes.firstIndex(where: { $0.id == nodeID }) else {
                    throw MindMapError.nodeNotFound(nodeID)
                }

                next.nodes[index].parentID = newParentID
                if let position {
                    next.nodes[index].position = position
                }
                next.nodes[index].updatedAt = now

                if let newParentID {
                    next.edges.removeAll(where: { $0.to == nodeID })
                    next.edges.append(
                        MindMapEdge(
                            id: UUID(),
                            mapID: id,
                            from: newParentID,
                            to: nodeID,
                            relation: .expands,
                            createdAt: now
                        )
                    )
                }

            case let .rebalanceLayout(positions, _):
                let positionMap = Dictionary(uniqueKeysWithValues: positions.map { ($0.nodeID, $0.position) })
                for index in next.nodes.indices {
                    if let position = positionMap[next.nodes[index].id] {
                        next.nodes[index].position = position
                        next.nodes[index].updatedAt = now
                    }
                }
            }
        }

        next.version += 1
        next.status = .ready
        next.updatedAt = now

        if patch.assistantMessage.isEmpty == false {
            next = next.appendingChatMessage(
                role: .assistant,
                content: patch.assistantMessage,
                scope: patch.scope == .nodeEdit ? .node : .map
            )
        }

        return next
    }
}

extension MindMapDocument {
    static func fixture() -> MindMapDocument {
        let now = Date()
        let mapID = UUID()
        let rootID = UUID()
        let root = MindMapNode(
            id: rootID,
            mapID: mapID,
            parentID: nil,
            kind: .root,
            title: "Launch a creative OS for ideas",
            summary: "Turn captured sparks into concrete next steps.",
            position: .zero,
            style: .root,
            importance: 1,
            source: .ai,
            metadata: [:],
            createdAt: now,
            updatedAt: now
        )

        return MindMapDocument(
            id: mapID,
            title: "Creative OS",
            status: .ready,
            version: 1,
            rootNodeID: rootID,
            nodes: [root],
            edges: [],
            chatMessages: [],
            createdAt: now,
            updatedAt: now
        )
    }

    static func fixtureWithNestedBranch() -> MindMapDocument {
        let now = Date()
        let mapID = UUID()
        let rootID = UUID()
        let branchID = UUID()
        let childID = UUID()

        let root = MindMapNode(
            id: rootID,
            mapID: mapID,
            parentID: nil,
            kind: .root,
            title: "AI Journaling",
            summary: "Map ideas into action.",
            position: .zero,
            style: .root,
            importance: 1,
            source: .ai,
            metadata: [:],
            createdAt: now,
            updatedAt: now
        )

        let branch = MindMapNode(
            id: branchID,
            mapID: mapID,
            parentID: rootID,
            kind: .idea,
            title: "Problem Space",
            summary: "Why people lose momentum.",
            position: MindMapPoint(x: -180, y: -40),
            style: .idea,
            importance: 0.8,
            source: .ai,
            metadata: [:],
            createdAt: now,
            updatedAt: now
        )

        let child = MindMapNode(
            id: childID,
            mapID: mapID,
            parentID: branchID,
            kind: .question,
            title: "Where do ideas die?",
            summary: "Context loss and no next step.",
            position: MindMapPoint(x: -320, y: -70),
            style: .question,
            importance: 0.6,
            source: .ai,
            metadata: [:],
            createdAt: now,
            updatedAt: now
        )

        return MindMapDocument(
            id: mapID,
            title: "AI Journaling",
            status: .ready,
            version: 4,
            rootNodeID: rootID,
            nodes: [root, branch, child],
            edges: [
                MindMapEdge(id: UUID(), mapID: mapID, from: rootID, to: branchID, relation: .expands, createdAt: now),
                MindMapEdge(id: UUID(), mapID: mapID, from: branchID, to: childID, relation: .questions, createdAt: now)
            ],
            chatMessages: [],
            createdAt: now,
            updatedAt: now
        )
    }

    static func fixtureForLayout() -> MindMapDocument {
        let now = Date()
        let mapID = UUID()
        let rootID = UUID()
        let childIDs = (0..<4).map { _ in UUID() }

        let root = MindMapNode(
            id: rootID,
            mapID: mapID,
            parentID: nil,
            kind: .root,
            title: "Mind Map Root",
            summary: "Root summary",
            position: .zero,
            style: .root,
            importance: 1,
            source: .ai,
            metadata: [:],
            createdAt: now,
            updatedAt: now
        )

        let nodes = childIDs.enumerated().map { index, id in
            MindMapNode(
                id: id,
                mapID: mapID,
                parentID: rootID,
                kind: index.isMultiple(of: 2) ? .idea : .action,
                title: "Branch \(index + 1)",
                summary: "Branch summary \(index + 1)",
                position: .zero,
                style: index.isMultiple(of: 2) ? .idea : .action,
                importance: 0.7,
                source: .ai,
                metadata: [:],
                createdAt: now,
                updatedAt: now
            )
        }

        let edges = childIDs.map {
            MindMapEdge(id: UUID(), mapID: mapID, from: rootID, to: $0, relation: .expands, createdAt: now)
        }

        return MindMapDocument(
            id: mapID,
            title: "Layout Fixture",
            status: .ready,
            version: 2,
            rootNodeID: rootID,
            nodes: [root] + nodes,
            edges: edges,
            chatMessages: [],
            createdAt: now,
            updatedAt: now
        )
    }

    static func fixtureForDenseLayout() -> MindMapDocument {
        let now = Date()
        let mapID = UUID()
        let rootID = UUID()
        let childIDs = (0..<8).map { _ in UUID() }

        let root = MindMapNode(
            id: rootID,
            mapID: mapID,
            parentID: nil,
            kind: .root,
            title: "Eco-friendly cafe for urban professionals",
            summary: "A dense branch set used to validate non-overlapping layout behavior under long titles and summaries.",
            position: .zero,
            style: .root,
            importance: 1,
            source: .ai,
            metadata: [:],
            createdAt: now,
            updatedAt: now
        )

        let nodes = childIDs.enumerated().map { index, id in
            MindMapNode(
                id: id,
                mapID: mapID,
                parentID: rootID,
                kind: index.isMultiple(of: 3) ? .action : .idea,
                title: "Branch \(index + 1) with a longer title to force wrapping",
                summary: "This summary is intentionally verbose so the test exercises larger node heights and denser packing around the root node.",
                position: .zero,
                style: index.isMultiple(of: 3) ? .action : .idea,
                importance: 0.7,
                source: .ai,
                metadata: [:],
                createdAt: now,
                updatedAt: now
            )
        }

        let edges = childIDs.map {
            MindMapEdge(id: UUID(), mapID: mapID, from: rootID, to: $0, relation: .expands, createdAt: now)
        }

        return MindMapDocument(
            id: mapID,
            title: "Dense Layout Fixture",
            status: .ready,
            version: 1,
            rootNodeID: rootID,
            nodes: [root] + nodes,
            edges: edges,
            chatMessages: [],
            createdAt: now,
            updatedAt: now
        )
    }
}
