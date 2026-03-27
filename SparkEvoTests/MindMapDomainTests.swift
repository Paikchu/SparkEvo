//
//  MindMapDomainTests.swift
//  SparkEvoTests
//

import CoreFoundation
import Foundation
import Testing
@testable import SparkEvo

struct MindMapDomainTests {

    @Test func applyingAddNodeOperationCreatesChildAndEdge() async throws {
        let map = MindMapDocument.fixture()
        let newNodeID = UUID()

        let patch = MindMapPatch(
            mapId: map.id,
            baseVersion: map.version,
            scope: .nodeEdit,
            assistantMessage: "Added a concrete follow-up.",
            operations: [
                .addNode(
                    tempID: newNodeID,
                    parentID: map.rootNodeID,
                    kind: .action,
                    title: "Prototype landing page",
                    summary: "Build a one-screen test for the idea.",
                    relationFromParent: .leadsTo,
                    style: .init(color: "mint", icon: "hammer"),
                    importance: 0.8
                )
            ]
        )

        let updated = try map.applying(patch: patch, actor: .ai)

        #expect(updated.version == map.version + 1)
        #expect(updated.nodes.contains(where: { $0.id == newNodeID }))
        #expect(updated.edges.contains(where: { $0.from == map.rootNodeID && $0.to == newNodeID }))
    }

    @Test func applyingDeleteNodeOperationRemovesDescendantsAndEdges() async throws {
        let map = MindMapDocument.fixtureWithNestedBranch()
        let branchRoot = try #require(map.nodes.first(where: { $0.title == "Problem Space" }))

        let patch = MindMapPatch(
            mapId: map.id,
            baseVersion: map.version,
            scope: .nodeEdit,
            assistantMessage: "Removed that branch.",
            operations: [
                .deleteNode(nodeID: branchRoot.id, cascade: true)
            ]
        )

        let updated = try map.applying(patch: patch, actor: .user)

        #expect(updated.nodes.contains(where: { $0.id == branchRoot.id }) == false)
        #expect(updated.edges.contains(where: { $0.from == branchRoot.id || $0.to == branchRoot.id }) == false)
        #expect(updated.nodes.count < map.nodes.count)
    }

    @Test func rebalancingLayoutMovesChildrenAwayFromRootWithStableSpread() async throws {
        let map = MindMapDocument.fixtureForLayout()

        let rebalanced = MindMapLayoutEngine.rebalanced(document: map)
        let root = try #require(rebalanced.rootNode)
        let children = rebalanced.children(of: root.id)

        #expect(children.count >= 3)
        #expect(children.allSatisfy { $0.position != root.position })
        #expect(Set(children.map(\.position)).count == children.count)
    }
}
