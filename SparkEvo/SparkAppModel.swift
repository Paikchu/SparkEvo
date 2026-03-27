//
//  SparkAppModel.swift
//  SparkEvo
//

import Foundation
import Observation

enum MindMapPromptIntent: Equatable {
    case map
    case editNode
    case addChild
    case deleteNode

    static func resolve(
        prompt: String,
        hasSelectedNode: Bool,
        isRootNodeSelected: Bool
    ) -> MindMapPromptIntent {
        guard hasSelectedNode else { return .map }

        let normalized = prompt
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        let deleteKeywords = [
            "delete", "remove", "drop", "erase",
            "删除", "移除", "删掉", "清掉", "去掉"
        ]
        if isRootNodeSelected == false, deleteKeywords.contains(where: normalized.contains) {
            return .deleteNode
        }

        let addChildKeywords = [
            "add child", "add a child", "add branch", "new child", "new branch",
            "子节点", "加一个子节点", "新增子节点", "分支", "加一个分支", "新增分支"
        ]
        if addChildKeywords.contains(where: normalized.contains) {
            return .addChild
        }

        return .editNode
    }
}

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

    func submitMindMapPrompt(_ prompt: String) async {
        guard let activeMap else { return }

        let trimmedPrompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedPrompt.isEmpty == false else { return }

        if let selectedNode {
            switch MindMapPromptIntent.resolve(
                prompt: trimmedPrompt,
                hasSelectedNode: true,
                isRootNodeSelected: selectedNode.id == activeMap.rootNodeID
            ) {
            case .map:
                await sendMapPrompt(trimmedPrompt)
            case .editNode:
                await sendNodePrompt(trimmedPrompt)
            case .addChild:
                await addChildNode(prompt: trimmedPrompt)
            case .deleteNode:
                await deleteSelectedNode(prompt: trimmedPrompt)
            }
        } else {
            await sendMapPrompt(trimmedPrompt)
        }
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
            var workingMap = activeMap
            workingMap = workingMap.appendingChatMessage(role: .user, content: trimmedPrompt, scope: .node, nodeID: parentID)
            let patch = try await service.addChildNode(to: workingMap, parentID: parentID, prompt: trimmedPrompt)
            var updated = try workingMap.applying(patch: patch, actor: .ai)
            updated = MindMapLayoutEngine.rebalanced(document: updated)
            store(updated)
            self.activeMap = updated
        } catch {
            errorMessage = error.localizedDescription
        }

        isMutatingMap = false
    }

    func deleteSelectedNode() {
        Task {
            await deleteSelectedNode(prompt: "Delete the selected node.")
        }
    }

    func deleteSelectedNode(prompt: String) async {
        guard let activeMap, let nodeID = selectedNodeID, nodeID != activeMap.rootNodeID else { return }

        let trimmedPrompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedPrompt.isEmpty == false else { return }

        isMutatingMap = true
        errorMessage = nil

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
            var workingMap = activeMap
            workingMap = workingMap.appendingChatMessage(role: .user, content: trimmedPrompt, scope: .node, nodeID: nodeID)
            var updated = try workingMap.applying(patch: patch, actor: .user)
            updated = MindMapLayoutEngine.rebalanced(document: updated)
            selectedNodeID = nil
            store(updated)
            self.activeMap = updated
        } catch {
            errorMessage = error.localizedDescription
        }

        isMutatingMap = false
    }

    private func store(_ map: MindMapDocument) {
        if let index = generatedMaps.firstIndex(where: { $0.id == map.id }) {
            generatedMaps[index] = map
        } else {
            generatedMaps.append(map)
        }
    }
}
