import Foundation
import Testing
@testable import SparkEvo

struct MindMapDTOTests {

    @Test func documentDTOMapsSnakeCasePayloadIntoDomainModel() throws {
        let json = """
        {
          "document": {
            "id": "B11A5A7C-1B1A-4B14-9A8C-4A6C5451DDB3",
            "title": "Launch AI journaling",
            "status": "ready",
            "version": 3,
            "root_node_id": "AD41A69A-D023-4698-BEBB-3B4A6B7A1A1A",
            "nodes": [
              {
                "id": "AD41A69A-D023-4698-BEBB-3B4A6B7A1A1A",
                "map_id": "B11A5A7C-1B1A-4B14-9A8C-4A6C5451DDB3",
                "parent_id": null,
                "kind": "root",
                "title": "Launch AI journaling",
                "summary": "Root summary",
                "position": { "x": 0, "y": 0 },
                "style": { "color": "indigo", "icon": "brain.head.profile" },
                "importance": 1,
                "source": "ai",
                "metadata": {},
                "created_at": "2026-03-27T14:31:14Z",
                "updated_at": "2026-03-27T14:31:14Z"
              }
            ],
            "edges": [],
            "chat_messages": [],
            "created_at": "2026-03-27T14:31:14Z",
            "updated_at": "2026-03-27T14:31:14Z"
          }
        }
        """

        let response = try MindMapDocumentResponse.decode(from: Data(json.utf8))

        #expect(response.document.title == "Launch AI journaling")
        #expect(response.document.rootNodeID.uuidString == "AD41A69A-D023-4698-BEBB-3B4A6B7A1A1A")
        #expect(response.document.nodes.count == 1)
        #expect(response.document.status == .ready)
    }

    @Test func patchDTORejectsUnsupportedOperationKinds() throws {
        let json = """
        {
          "patch": {
            "map_id": "B11A5A7C-1B1A-4B14-9A8C-4A6C5451DDB3",
            "base_version": 3,
            "scope": "map_edit",
            "assistant_message": "Changed the map.",
            "operations": [
              {
                "type": "move_node",
                "node_id": "AD41A69A-D023-4698-BEBB-3B4A6B7A1A1A"
              }
            ]
          }
        }
        """

        #expect(throws: Error.self) {
            _ = try MindMapPatchResponse.decode(from: Data(json.utf8))
        }
    }
}
