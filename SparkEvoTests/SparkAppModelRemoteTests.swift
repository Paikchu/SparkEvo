import Foundation
import Testing
@testable import SparkEvo

@MainActor
struct SparkAppModelRemoteTests {

    @Test func loadMapsPullsRemoteDocumentsIntoGallery() async throws {
        let expected = MindMapDocument.fixture()
        let service = RecordingMindMapService(
            bootstrapMapsResult: [expected],
            generateMindMapResult: expected
        )
        let model = SparkAppModel(service: service)
        model.authState = .signedIn(email: "tester@sparking.app")

        await model.loadMaps()

        #expect(model.generatedMaps == [expected])
        #expect(model.recentMaps.first?.id == expected.id)
        #expect(service.bootstrapCallCount == 1)
    }

    @Test func createMindMapFromDraftStoresRemoteDocument() async throws {
        let expected = MindMapDocument.fixtureWithNestedBranch()
        let service = RecordingMindMapService(
            bootstrapMapsResult: [],
            generateMindMapResult: expected
        )
        let model = SparkAppModel(service: service)
        model.sparkDraft = "Build an AI journaling app"

        await model.createMindMapFromDraft()

        #expect(model.activeMap == nil)
        #expect(model.generatedMaps.contains(where: { $0.id == expected.id }))
        #expect(model.recentMaps.first?.id == expected.id)
        #expect(service.generatePrompts == ["Build an AI journaling app"])
    }

    @Test func recentMapsSortNewestDocumentFirst() async throws {
        var older = MindMapDocument.fixture()
        older.updatedAt = Date(timeIntervalSince1970: 100)
        var newer = MindMapDocument.fixtureWithNestedBranch()
        newer.updatedAt = Date(timeIntervalSince1970: 200)
        let service = RecordingMindMapService(
            bootstrapMapsResult: [older, newer],
            generateMindMapResult: newer
        )
        let model = SparkAppModel(service: service)
        model.authState = AuthenticationState.signedIn(email: "tester@sparking.app")

        await model.loadMaps()

        #expect(model.recentMaps.map { $0.id } == [newer.id, older.id])
    }
}

@MainActor
private final class RecordingMindMapService: MindMapServicing {
    private(set) var bootstrapCallCount = 0
    private(set) var generatePrompts: [String] = []

    var bootstrapMapsResult: [MindMapDocument]
    var generateMindMapResult: MindMapDocument

    init(
        bootstrapMapsResult: [MindMapDocument],
        generateMindMapResult: MindMapDocument
    ) {
        self.bootstrapMapsResult = bootstrapMapsResult
        self.generateMindMapResult = generateMindMapResult
    }

    func bootstrapMaps() async throws -> [MindMapDocument] {
        bootstrapCallCount += 1
        return bootstrapMapsResult
    }

    func generateMindMap(from prompt: String) async throws -> MindMapDocument {
        generatePrompts.append(prompt)
        return generateMindMapResult
    }

    func chatWithMap(_ document: MindMapDocument, prompt: String) async throws -> MindMapMutationResult {
        throw TestDoubleError.unimplemented
    }

    func chatWithNode(_ document: MindMapDocument, nodeID: UUID, prompt: String) async throws -> MindMapMutationResult {
        throw TestDoubleError.unimplemented
    }

    func addChildNode(to document: MindMapDocument, parentID: UUID, prompt: String) async throws -> MindMapMutationResult {
        throw TestDoubleError.unimplemented
    }

    func deleteNode(from document: MindMapDocument, nodeID: UUID, prompt: String) async throws -> MindMapMutationResult {
        throw TestDoubleError.unimplemented
    }
}

private enum TestDoubleError: Error {
    case unimplemented
}
