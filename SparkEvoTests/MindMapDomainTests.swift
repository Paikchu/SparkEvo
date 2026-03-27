//
//  MindMapDomainTests.swift
//  SparkEvoTests
//

import CoreFoundation
import CoreGraphics
import Foundation
import Testing
@testable import SparkEvo

@MainActor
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

    @Test func rebalancingLayoutKeepsDenseRootBranchesFromOverlapping() async throws {
        let map = MindMapDocument.fixtureForDenseLayout()

        let rebalanced = MindMapLayoutEngine.rebalanced(document: map)
        let root = try #require(rebalanced.rootNode)
        let rootFrame = MindMapNodeLayoutMetrics.frame(for: root, at: root.position.cgPoint)

        for node in rebalanced.nodes where node.id != root.id {
            let frame = MindMapNodeLayoutMetrics.frame(for: node, at: node.position.cgPoint)
            #expect(frame.intersects(rootFrame) == false)
        }

        for lhsIndex in rebalanced.nodes.indices {
            let lhs = rebalanced.nodes[lhsIndex]
            let lhsFrame = MindMapNodeLayoutMetrics.frame(for: lhs, at: lhs.position.cgPoint)

            for rhsIndex in rebalanced.nodes.indices where rhsIndex > lhsIndex {
                let rhs = rebalanced.nodes[rhsIndex]
                let rhsFrame = MindMapNodeLayoutMetrics.frame(for: rhs, at: rhs.position.cgPoint)
                #expect(lhsFrame.intersects(rhsFrame) == false)
            }
        }
    }

    @Test func borderAnchorProjectsToNodeBoundary() async throws {
        let rect = CGRect(x: 100, y: 80, width: 180, height: 96)

        let rightAnchor = MindMapConnectorGeometry.borderAnchor(for: rect, toward: CGPoint(x: 420, y: 130))
        #expect(abs(rightAnchor.x - rect.maxX) < 0.001)
        #expect(rightAnchor.y >= rect.minY && rightAnchor.y <= rect.maxY)

        let topAnchor = MindMapConnectorGeometry.borderAnchor(for: rect, toward: CGPoint(x: 150, y: -120))
        #expect(abs(topAnchor.y - rect.minY) < 0.001)
        #expect(topAnchor.x >= rect.minX && topAnchor.x <= rect.maxX)
    }
}
