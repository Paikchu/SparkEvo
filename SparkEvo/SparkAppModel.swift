//
//  SparkAppModel.swift
//  SparkEvo
//

import Foundation
import Observation

@Observable
final class SparkAppModel {
    var generatedMaps: [MindMapDocument]
    var activeMap: MindMapDocument?
    var sparkDraft: String = ""
    var isGeneratingMap = false
    var isMutatingMap = false
    var errorMessage: String?
    var selectedNodeID: UUID?

    private let service: MindMapServicing

    init(service: MindMapServicing = MockMindMapService()) {
        self.service = service
        self.generatedMaps = service.bootstrapMaps()
    }

    var recentMaps: [MindMapDocument] {
        generatedMaps.sorted(by: { $0.updatedAt > $1.updatedAt })
    }

    var selectedNode: MindMapNode? {
        guard let activeMap, let selectedNodeID else { return nil }
        return activeMap.node(id: selectedNodeID)
    }

    func openMap(_ map: MindMapDocument) {
        activeMap = map
        selectedNodeID = nil
        errorMessage = nil
    }

    func closeMap() {
        activeMap = nil
        selectedNodeID = nil
        errorMessage = nil
    }

    func createMindMapFromDraft() async {
        let prompt = sparkDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard prompt.isEmpty == false else {
            errorMessage = "Please describe today’s spark first."
            return
        }

        isGeneratingMap = true
        errorMessage = nil

        do {
            let map = try await service.generateMindMap(from: prompt)
            sparkDraft = ""
            store(map)
            openMap(map)
        } catch {
            errorMessage = error.localizedDescription
        }

        isGeneratingMap = false
    }

    func selectNode(_ nodeID: UUID?) {
        selectedNodeID = nodeID
    }

    func sendMapPrompt(_ prompt: String) async {
        guard let activeMap else { return }
        let trimmedPrompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedPrompt.isEmpty == false else { return }

        isMutatingMap = true
        errorMessage = nil

        do {
            var workingMap = activeMap
            workingMap = workingMap.appendingChatMessage(role: .user, content: trimmedPrompt, scope: .map)
            let patch = try await service.chatWithMap(workingMap, prompt: trimmedPrompt)
            var updated = try workingMap.applying(patch: patch, actor: .ai)
            updated = MindMapLayoutEngine.rebalanced(document: updated)
            store(updated)
            self.activeMap = updated
        } catch {
            errorMessage = error.localizedDescription
        }

        isMutatingMap = false
    }

    func sendNodePrompt(_ prompt: String) async {
        guard let activeMap, let nodeID = selectedNodeID else { return }
        let trimmedPrompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedPrompt.isEmpty == false else { return }

        isMutatingMap = true
        errorMessage = nil

        do {
            var workingMap = activeMap
            workingMap = workingMap.appendingChatMessage(role: .user, content: trimmedPrompt, scope: .node, nodeID: nodeID)
            let patch = try await service.chatWithNode(workingMap, nodeID: nodeID, prompt: trimmedPrompt)
            var updated = try workingMap.applying(patch: patch, actor: .ai)
            updated = MindMapLayoutEngine.rebalanced(document: updated)
            store(updated)
            self.activeMap = updated
        } catch {
            errorMessage = error.localizedDescription
        }

        isMutatingMap = false
    }

    func addChildNode(prompt: String) async {
        guard let activeMap, let parentID = selectedNodeID else { return }
        let trimmedPrompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedPrompt.isEmpty == false else { return }

        isMutatingMap = true
        errorMessage = nil

        do {
            let patch = try await service.addChildNode(to: activeMap, parentID: parentID, prompt: trimmedPrompt)
            var updated = try activeMap.applying(patch: patch, actor: .ai)
            updated = MindMapLayoutEngine.rebalanced(document: updated)
            store(updated)
            self.activeMap = updated
        } catch {
            errorMessage = error.localizedDescription
        }

        isMutatingMap = false
    }

    func deleteSelectedNode() {
        guard let activeMap, let nodeID = selectedNodeID, nodeID != activeMap.rootNodeID else { return }

        let patch = MindMapPatch(
            mapId: activeMap.id,
            baseVersion: activeMap.version,
            scope: .nodeEdit,
            assistantMessage: "Deleted that branch and rebalanced the map.",
            operations: [
                .deleteNode(nodeID: nodeID, cascade: true)
            ]
        )

        do {
            var updated = try activeMap.applying(patch: patch, actor: .user)
            updated = MindMapLayoutEngine.rebalanced(document: updated)
            selectedNodeID = nil
            store(updated)
            self.activeMap = updated
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func store(_ map: MindMapDocument) {
        if let index = generatedMaps.firstIndex(where: { $0.id == map.id }) {
            generatedMaps[index] = map
        } else {
            generatedMaps.append(map)
        }
    }
}
