import Foundation

struct MindMapDocumentsResponse: Decodable, Sendable {
    let documents: [MindMapDocument]

    private enum CodingKeys: String, CodingKey {
        case documents
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let dto = try container.decode([MindMapDocumentDTO].self, forKey: .documents)
        documents = dto.map(\.domainModel)
    }

    static func decode(from data: Data) throws -> MindMapDocumentsResponse {
        try decoder.decode(Self.self, from: data)
    }
}

struct MindMapDocumentResponse: Decodable, Sendable {
    let document: MindMapDocument

    private enum CodingKeys: String, CodingKey {
        case document
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        document = try container.decode(MindMapDocumentDTO.self, forKey: .document).domainModel
    }

    static func decode(from data: Data) throws -> MindMapDocumentResponse {
        try decoder.decode(Self.self, from: data)
    }
}

struct MindMapPatchResponse: Decodable, Sendable {
    let patch: MindMapPatch

    private enum CodingKeys: String, CodingKey {
        case patch
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        patch = try container.decode(MindMapPatchDTO.self, forKey: .patch).domainModel()
    }

    static func decode(from data: Data) throws -> MindMapPatchResponse {
        try decoder.decode(Self.self, from: data)
    }
}

struct MindMapMutationResult: Decodable, Sendable {
    let document: MindMapDocument
    let patch: MindMapPatch?

    private enum CodingKeys: String, CodingKey {
        case document
        case patch
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        document = try container.decode(MindMapDocumentDTO.self, forKey: .document).domainModel
        patch = try container.decodeIfPresent(MindMapPatchDTO.self, forKey: .patch)?.domainModel()
    }

    init(document: MindMapDocument, patch: MindMapPatch?) {
        self.document = document
        self.patch = patch
    }

    static func decode(from data: Data) throws -> MindMapMutationResult {
        try decoder.decode(Self.self, from: data)
    }
}

private struct MindMapDocumentDTO: Decodable {
    let id: UUID
    let title: String
    let status: MindMapStatus
    let version: Int
    let rootNodeID: UUID
    let nodes: [MindMapNodeDTO]
    let edges: [MindMapEdgeDTO]
    let chatMessages: [MindMapChatMessageDTO]
    let createdAt: Date
    let updatedAt: Date

    private enum CodingKeys: String, CodingKey {
        case id
        case title
        case status
        case version
        case rootNodeID = "root_node_id"
        case nodes
        case edges
        case chatMessages = "chat_messages"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    var domainModel: MindMapDocument {
        MindMapDocument(
            id: id,
            title: title,
            status: status,
            version: version,
            rootNodeID: rootNodeID,
            nodes: nodes.map(\.domainModel),
            edges: edges.map(\.domainModel),
            chatMessages: chatMessages.map(\.domainModel),
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}

private struct MindMapNodeDTO: Decodable {
    let id: UUID
    let mapID: UUID
    let parentID: UUID?
    let kind: MindMapNodeKind
    let title: String
    let summary: String
    let position: MindMapPoint
    let style: MindMapNodeStyle
    let importance: Double
    let source: MindMapActorType
    let metadata: [String: String]
    let createdAt: Date
    let updatedAt: Date

    private enum CodingKeys: String, CodingKey {
        case id
        case mapID = "map_id"
        case parentID = "parent_id"
        case kind
        case title
        case summary
        case position
        case style
        case importance
        case source
        case metadata
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    var domainModel: MindMapNode {
        MindMapNode(
            id: id,
            mapID: mapID,
            parentID: parentID,
            kind: kind,
            title: title,
            summary: summary,
            position: position,
            style: style,
            importance: importance,
            source: source,
            metadata: metadata,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}

private struct MindMapEdgeDTO: Decodable {
    let id: UUID
    let mapID: UUID
    let from: UUID
    let to: UUID
    let relation: MindMapEdgeRelation
    let createdAt: Date

    private enum CodingKeys: String, CodingKey {
        case id
        case mapID = "map_id"
        case from
        case to
        case relation
        case createdAt = "created_at"
    }

    var domainModel: MindMapEdge {
        MindMapEdge(
            id: id,
            mapID: mapID,
            from: from,
            to: to,
            relation: relation,
            createdAt: createdAt
        )
    }
}

private struct MindMapChatMessageDTO: Decodable {
    let id: UUID
    let mapID: UUID
    let scope: MindMapChatMessage.Scope
    let nodeID: UUID?
    let role: MindMapChatMessage.Role
    let content: String
    let createdAt: Date

    private enum CodingKeys: String, CodingKey {
        case id
        case mapID = "map_id"
        case scope
        case nodeID = "node_id"
        case role
        case content
        case createdAt = "created_at"
    }

    var domainModel: MindMapChatMessage {
        MindMapChatMessage(
            id: id,
            mapID: mapID,
            scope: scope,
            nodeID: nodeID,
            role: role,
            content: content,
            createdAt: createdAt
        )
    }
}

private struct MindMapPatchDTO: Decodable {
    let mapId: UUID
    let baseVersion: Int
    let scope: MindMapPatchScope
    let assistantMessage: String
    let operations: [MindMapOperationDTO]

    private enum CodingKeys: String, CodingKey {
        case mapId = "map_id"
        case baseVersion = "base_version"
        case scope
        case assistantMessage = "assistant_message"
        case operations
    }

    func domainModel() throws -> MindMapPatch {
        MindMapPatch(
            mapId: mapId,
            baseVersion: baseVersion,
            scope: scope,
            assistantMessage: assistantMessage,
            operations: try operations.map { try $0.domainModel }
        )
    }
}

private struct MindMapOperationDTO: Decodable {
    enum OperationType: String, Decodable {
        case addNode = "add_node"
        case updateNode = "update_node"
        case deleteNode = "delete_node"
    }

    let type: OperationType
    let tempId: UUID?
    let parentId: UUID?
    let kind: MindMapNodeKind?
    let title: String?
    let summary: String?
    let relationFromParent: MindMapEdgeRelation?
    let style: MindMapNodeStyle?
    let importance: Double?
    let nodeId: UUID?
    let cascade: Bool?

    private enum CodingKeys: String, CodingKey {
        case type
        case tempId = "temp_id"
        case parentId = "parent_id"
        case kind
        case title
        case summary
        case relationFromParent = "relation_from_parent"
        case style
        case importance
        case nodeId = "node_id"
        case cascade
    }

    var domainModel: MindMapOperation {
        get throws {
            switch type {
            case .addNode:
                return .addNode(
                    tempID: try require(tempId, "temp_id"),
                    parentID: parentId,
                    kind: try require(kind, "kind"),
                    title: try require(title, "title"),
                    summary: try require(summary, "summary"),
                    relationFromParent: try require(relationFromParent, "relation_from_parent"),
                    style: try require(style, "style"),
                    importance: try require(importance, "importance")
                )

            case .updateNode:
                return .updateNode(
                    nodeID: try require(nodeId, "node_id"),
                    title: title,
                    summary: summary,
                    kind: kind,
                    style: style,
                    importance: importance
                )

            case .deleteNode:
                return .deleteNode(
                    nodeID: try require(nodeId, "node_id"),
                    cascade: try require(cascade, "cascade")
                )
            }
        }
    }
}

private func require<T>(_ value: T?, _ field: String) throws -> T {
    guard let value else {
        throw DecodingError.valueNotFound(
            T.self,
            DecodingError.Context(codingPath: [], debugDescription: "Missing required field '\(field)'.")
        )
    }
    return value
}

private let decoder: JSONDecoder = {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    return decoder
}()
