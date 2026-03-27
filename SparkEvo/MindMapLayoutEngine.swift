//
//  MindMapLayoutEngine.swift
//  SparkEvo
//

import Foundation
import CoreGraphics

enum MindMapLayoutEngine {
    static func rebalanced(document: MindMapDocument) -> MindMapDocument {
        guard let root = document.rootNode else {
            return document
        }

        var positions: [UUID: MindMapPoint] = [root.id: .zero]
        assignChildren(
            of: root.id,
            in: document,
            positions: &positions,
            level: 1,
            angleRange: (-CGFloat.pi, CGFloat.pi)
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

    private static func assignChildren(
        of parentID: UUID,
        in document: MindMapDocument,
        positions: inout [UUID: MindMapPoint],
        level: Int,
        angleRange: (CGFloat, CGFloat)
    ) {
        let children = document.children(of: parentID)
        guard children.isEmpty == false else { return }

        let span = angleRange.1 - angleRange.0
        let step = span / CGFloat(children.count)
        let radius = CGFloat(170 + ((level - 1) * 118))

        for (index, child) in children.enumerated() {
            let angle = angleRange.0 + (step * (CGFloat(index) + 0.5))
            let x = cos(angle) * radius
            let y = sin(angle) * radius * (level == 1 ? 0.72 : 0.88)
            positions[child.id] = MindMapPoint(x: x, y: y)

            let childSpan = max(CGFloat.pi / 10, step * 0.74)
            assignChildren(
                of: child.id,
                in: document,
                positions: &positions,
                level: level + 1,
                angleRange: (angle - childSpan, angle + childSpan)
            )
        }
    }
}
