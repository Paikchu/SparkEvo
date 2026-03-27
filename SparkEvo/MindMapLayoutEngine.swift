//
//  MindMapLayoutEngine.swift
//  SparkEvo
//

import Foundation
import CoreGraphics

enum MindMapNodeLayoutMetrics {
    static let rootWidth: CGFloat = 236
    static let branchWidth: CGFloat = 184
    static let rootMinimumHeight: CGFloat = 124
    static let branchMinimumHeight: CGFloat = 98
    static let rootTitleCharsPerLine = 18
    static let branchTitleCharsPerLine = 15
    static let rootSummaryCharsPerLine = 25
    static let branchSummaryCharsPerLine = 20

    static func size(for node: MindMapNode) -> CGSize {
        let isRoot = node.kind == .root
        let width = isRoot ? rootWidth : branchWidth
        let minimumHeight = isRoot ? rootMinimumHeight : branchMinimumHeight
        let titleLineHeight: CGFloat = isRoot ? 20 : 18
        let summaryLineHeight: CGFloat = isRoot ? 17 : 15
        let titleCharsPerLine = isRoot ? rootTitleCharsPerLine : branchTitleCharsPerLine
        let summaryCharsPerLine = isRoot ? rootSummaryCharsPerLine : branchSummaryCharsPerLine

        let titleLines = estimatedLineCount(
            for: node.title,
            charactersPerLine: titleCharsPerLine,
            maximumLines: 2
        )
        let summaryLines = node.summary.isEmpty
            ? 0
            : estimatedLineCount(
                for: node.summary,
                charactersPerLine: summaryCharsPerLine,
                maximumLines: 3
            )

        let contentHeight =
            24
            + max(22, CGFloat(titleLines) * titleLineHeight)
            + (summaryLines > 0 ? 7 + (CGFloat(summaryLines) * summaryLineHeight) : 0)
            + 24

        return CGSize(width: width, height: max(minimumHeight, ceil(contentHeight)))
    }

    static func frame(for node: MindMapNode, at center: CGPoint, scale: CGFloat = 1) -> CGRect {
        let size = size(for: node)
        let scaledSize = CGSize(width: size.width * scale, height: size.height * scale)
        return CGRect(
            x: center.x - (scaledSize.width / 2),
            y: center.y - (scaledSize.height / 2),
            width: scaledSize.width,
            height: scaledSize.height
        )
    }

    private static func estimatedLineCount(
        for text: String,
        charactersPerLine: Int,
        maximumLines: Int
    ) -> Int {
        guard text.isEmpty == false else { return 0 }
        let normalizedLength = text
            .split(whereSeparator: \.isNewline)
            .reduce(0) { partialResult, segment in
                partialResult + max(1, Int(ceil(Double(segment.count) / Double(charactersPerLine))))
            }

        return max(1, min(maximumLines, normalizedLength))
    }
}

enum MindMapConnectorGeometry {
    static func borderAnchor(for rect: CGRect, toward point: CGPoint) -> CGPoint {
        let deltaX = point.x - rect.midX
        let deltaY = point.y - rect.midY

        guard deltaX != 0 || deltaY != 0 else {
            return CGPoint(x: rect.midX, y: rect.midY)
        }

        let halfWidth = rect.width / 2
        let halfHeight = rect.height / 2
        let scale = 1 / max(abs(deltaX) / halfWidth, abs(deltaY) / halfHeight)

        return CGPoint(
            x: rect.midX + (deltaX * scale),
            y: rect.midY + (deltaY * scale)
        )
    }
}

enum MindMapLayoutEngine {
    private static let rootHorizontalOffset: CGFloat = 264
    private static let levelHorizontalStep: CGFloat = 212
    private static let rootSiblingGap: CGFloat = 42
    private static let descendantSiblingGap: CGFloat = 30

    static func rebalanced(document: MindMapDocument) -> MindMapDocument {
        guard let root = document.rootNode else {
            return document
        }

        var positions: [UUID: MindMapPoint] = [root.id: .zero]
        var cachedSubtreeHeights: [UUID: CGFloat] = [:]
        let rootChildren = document.children(of: root.id)
        let groupedChildren = splitRootChildren(rootChildren, in: document, subtreeHeights: &cachedSubtreeHeights)

        placeGroup(
            groupedChildren.left,
            side: -1,
            level: 1,
            centerY: 0,
            in: document,
            positions: &positions,
            subtreeHeights: &cachedSubtreeHeights
        )

        placeGroup(
            groupedChildren.right,
            side: 1,
            level: 1,
            centerY: 0,
            in: document,
            positions: &positions,
            subtreeHeights: &cachedSubtreeHeights
        )

        var nodes = document.nodes
        for index in nodes.indices {
            if let position = positions[nodes[index].id] {
                nodes[index].position = position
                nodes[index].updatedAt = Date()
            }
        }

        var copy = document
        copy.nodes = nodes
        copy.updatedAt = Date()
        return copy
    }

    private static func splitRootChildren(
        _ children: [MindMapNode],
        in document: MindMapDocument,
        subtreeHeights: inout [UUID: CGFloat]
    ) -> (left: [MindMapNode], right: [MindMapNode]) {
        let indexedChildren = children.enumerated().map { ($0.offset, $0.element) }
        let weightedChildren = indexedChildren.sorted { lhs, rhs in
            let lhsHeight = subtreeHeight(of: lhs.1, in: document, cache: &subtreeHeights)
            let rhsHeight = subtreeHeight(of: rhs.1, in: document, cache: &subtreeHeights)
            if lhsHeight == rhsHeight {
                return lhs.0 < rhs.0
            }
            return lhsHeight > rhsHeight
        }

        var left: [(Int, MindMapNode)] = []
        var right: [(Int, MindMapNode)] = []
        var leftLoad: CGFloat = 0
        var rightLoad: CGFloat = 0

        for candidate in weightedChildren {
            let height = subtreeHeight(of: candidate.1, in: document, cache: &subtreeHeights)
            if leftLoad <= rightLoad {
                left.append(candidate)
                leftLoad += height
            } else {
                right.append(candidate)
                rightLoad += height
            }
        }

        return (
            left.sorted(by: { $0.0 < $1.0 }).map(\.1),
            right.sorted(by: { $0.0 < $1.0 }).map(\.1)
        )
    }

    private static func placeGroup(
        _ nodes: [MindMapNode],
        side: CGFloat,
        level: Int,
        centerY: CGFloat,
        in document: MindMapDocument,
        positions: inout [UUID: MindMapPoint],
        subtreeHeights: inout [UUID: CGFloat]
    ) {
        guard nodes.isEmpty == false else { return }

        let gap = siblingGap(for: level)
        let totalHeight =
            nodes.reduce(CGFloat.zero) { partialResult, node in
                partialResult + subtreeHeight(of: node, in: document, cache: &subtreeHeights)
            }
            + (CGFloat(max(0, nodes.count - 1)) * gap)

        var cursorY = centerY - (totalHeight / 2)

        for node in nodes {
            let span = subtreeHeight(of: node, in: document, cache: &subtreeHeights)
            let nodeCenterY = cursorY + (span / 2)
            placeNode(
                node,
                side: side,
                level: level,
                centerY: nodeCenterY,
                in: document,
                positions: &positions,
                subtreeHeights: &subtreeHeights
            )
            cursorY += span + gap
        }
    }

    private static func placeNode(
        _ node: MindMapNode,
        side: CGFloat,
        level: Int,
        centerY: CGFloat,
        in document: MindMapDocument,
        positions: inout [UUID: MindMapPoint],
        subtreeHeights: inout [UUID: CGFloat]
    ) {
        let x = side * horizontalOffset(for: level)
        positions[node.id] = MindMapPoint(x: x, y: centerY)

        let children = document.children(of: node.id)
        guard children.isEmpty == false else { return }

        placeGroup(
            children,
            side: side,
            level: level + 1,
            centerY: centerY,
            in: document,
            positions: &positions,
            subtreeHeights: &subtreeHeights
        )
    }

    private static func subtreeHeight(
        of node: MindMapNode,
        in document: MindMapDocument,
        cache: inout [UUID: CGFloat]
    ) -> CGFloat {
        if let cached = cache[node.id] {
            return cached
        }

        let nodeHeight = MindMapNodeLayoutMetrics.size(for: node).height
        let children = document.children(of: node.id)

        let value: CGFloat
        if children.isEmpty {
            value = nodeHeight
        } else {
            let childGap = siblingGap(for: node.parentID == nil ? 1 : 2)
            let childHeight =
                children.reduce(CGFloat.zero) { partialResult, child in
                    partialResult + subtreeHeight(of: child, in: document, cache: &cache)
                }
                + (CGFloat(max(0, children.count - 1)) * childGap)
            value = max(nodeHeight, childHeight)
        }

        cache[node.id] = value
        return value
    }

    private static func horizontalOffset(for level: Int) -> CGFloat {
        rootHorizontalOffset + (CGFloat(max(0, level - 1)) * levelHorizontalStep)
    }

    private static func siblingGap(for level: Int) -> CGFloat {
        level == 1 ? rootSiblingGap : descendantSiblingGap
    }
}
