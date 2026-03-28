//
//  MindMapViews.swift
//  SparkEvo
//

import SwiftUI
import Observation

enum MindMapDetailLayout {
    static let topBarHeight: CGFloat = 72
    static let minimumCanvasHeight: CGFloat = 430
    static let composerReservedHeight: CGFloat = 168

    static func canvasMinHeight(for screenHeight: CGFloat) -> CGFloat {
        max(minimumCanvasHeight, screenHeight - topBarHeight)
    }
}

struct RecentMindMapCardView: View {
    let map: MindMapDocument
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 14) {
                Text(map.title)
                    .font(SparkTypography.title(20, weight: .black))
                    .foregroundStyle(SparkTheme.ink)
                    .multilineTextAlignment(.leading)

                if let summary = map.rootNode?.summary, summary.isEmpty == false {
                    Text(summary)
                        .font(SparkTypography.body(13, weight: .medium))
                        .foregroundStyle(SparkTheme.muted)
                        .lineSpacing(5)
                        .multilineTextAlignment(.leading)
                        .lineLimit(3)
                }
            }
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: SparkTheme.cardRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: SparkTheme.cardRadius, style: .continuous)
                    .stroke(SparkTheme.border, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.06), radius: 18, y: 8)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("mindmap-card-\(map.id.uuidString)")
    }
}

struct GalleryMindMapCardView: View {
    let map: MindMapDocument
    var motion: GalleryMotion.CardState = .rest
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 14) {
                    Text(map.title)
                        .font(SparkTypography.title(20, weight: .black))
                        .foregroundStyle(SparkTheme.ink)
                        .multilineTextAlignment(.leading)

                    if let summary = map.rootNode?.summary, summary.isEmpty == false {
                        Text(summary)
                            .font(SparkTypography.body(14, weight: .medium))
                            .foregroundStyle(SparkTheme.muted)
                            .lineSpacing(6)
                            .multilineTextAlignment(.leading)
                            .lineLimit(5)
                    }
                }
                .padding(32)
                .frame(maxWidth: .infinity, minHeight: 228, alignment: .topLeading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: SparkTheme.cardRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: SparkTheme.cardRadius, style: .continuous)
                    .stroke(SparkTheme.border, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.04), radius: 18, y: 8)
        }
        .buttonStyle(.plain)
        .scaleEffect(x: 1, y: motion.scaleY, anchor: .top)
        .offset(y: motion.offsetY)
        .accessibilityIdentifier("mindmap-card-\(map.id.uuidString)")
    }
}

struct MindMapDetailScreen: View {
    @Bindable var model: SparkAppModel
    let onBack: () -> Void

    @State private var mapPrompt = ""

    var body: some View {
        if let map = model.activeMap {
            GeometryReader { proxy in
                let canvasMinHeight = MindMapDetailLayout.canvasMinHeight(for: proxy.size.height)

                VStack(spacing: 0) {
                    HStack(spacing: 12) {
                        Button(action: onBack) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(SparkTheme.dark)
                                .frame(width: 38, height: 38)
                                .background(Color.white.opacity(0.92), in: Circle())
                        }
                        .buttonStyle(.plain)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(map.title)
                                .font(SparkTypography.title(20, weight: .black))
                                .foregroundStyle(SparkTheme.ink)
                                .lineLimit(1)
                        }

                        Spacer()

                        if model.isMutatingMap || model.isGeneratingMap {
                            ProgressView()
                                .controlSize(.small)
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 14)
                    .padding(.bottom, 14)
                    .background(.ultraThinMaterial)
                    .accessibilityIdentifier("mindmap-detail-screen")

                    ZStack(alignment: .bottom) {
                        MindMapCanvasView(
                            document: map,
                            selectedNodeID: model.selectedNodeID,
                            bottomInset: MindMapDetailLayout.composerReservedHeight,
                            onNodeTap: { nodeID in
                                model.selectNode(model.selectedNodeID == nodeID ? nil : nodeID)
                            }
                        )
                        .frame(width: SparkTheme.contentWidth)
                        .frame(maxHeight: .infinity, alignment: .top)
                        .frame(minHeight: canvasMinHeight, alignment: .top)
                        .padding(.top, 18)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .background(SparkTheme.canvas)

                        VStack(alignment: .leading, spacing: 12) {
                            if let errorMessage = model.errorMessage {
                                Text(errorMessage)
                                    .font(SparkTypography.body(13, weight: .semibold))
                                    .foregroundStyle(.red)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }

                            if let selectedNode = model.selectedNode, let activeMap = model.activeMap {
                                HStack(spacing: 10) {
                                    Button {
                                        mapPrompt = "Add a child node with a clear next step under \(selectedNode.title)."
                                        Task {
                                            let prompt = mapPrompt
                                            mapPrompt = ""
                                            await model.addChildNode(prompt: prompt)
                                        }
                                    } label: {
                                        Label("Add Child", systemImage: "plus.circle.fill")
                                            .font(SparkTypography.body(13, weight: .bold))
                                            .foregroundStyle(SparkTheme.ink)
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 10)
                                            .background(Color.white.opacity(0.92), in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityIdentifier("mindmap-add-child-button")

                                    if selectedNode.id != activeMap.rootNodeID {
                                        Button(role: .destructive) {
                                            Task {
                                                await model.deleteSelectedNode(prompt: "Delete the selected node.")
                                            }
                                        } label: {
                                            Label("Delete", systemImage: "trash.fill")
                                                .font(SparkTypography.body(13, weight: .bold))
                                                .foregroundStyle(.red)
                                                .padding(.horizontal, 14)
                                                .padding(.vertical, 10)
                                                .background(Color.white.opacity(0.92), in: Capsule())
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityIdentifier("mindmap-delete-node-button")
                                    }
                                }
                            }

                            ZStack(alignment: .trailing) {
                                TextField(
                                    MindMapComposerPresentation.placeholder(
                                        selectedNode: model.selectedNode?.title
                                    ),
                                    text: $mapPrompt,
                                    axis: .vertical
                                )
                                .textFieldStyle(.plain)
                                .font(SparkTypography.body(14, weight: .medium))
                                .lineLimit(1...2)
                                .padding(.leading, 22)
                                .padding(.trailing, 84)
                                .padding(.vertical, 18)
                                .accessibilityIdentifier("mindmap-chat-input")
                                .background(Color.white, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                                        .stroke(SparkTheme.border.opacity(0.5), lineWidth: 1)
                                )

                                Button {
                                    let prompt = mapPrompt
                                    mapPrompt = ""
                                    Task {
                                        await model.submitMindMapPrompt(prompt)
                                    }
                                } label: {
                                    Image(systemName: "paperplane.fill")
                                        .font(.system(size: 18, weight: .bold))
                                        .foregroundStyle(.white)
                                        .frame(width: 58, height: 58)
                                        .background(Color.black.opacity(0.9), in: Circle())
                                        .shadow(color: .black.opacity(0.14), radius: 12, y: 6)
                                }
                                .buttonStyle(.plain)
                                .disabled(mapPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                                .accessibilityIdentifier("mindmap-chat-send-button")
                                .padding(.trailing, 6)
                            }
                        }
                        .frame(width: SparkTheme.contentWidth)
                        .padding(.bottom, 24)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .clipped()
                }
                .background(SparkTheme.canvas)
            }
            .background(SparkTheme.canvas.ignoresSafeArea())
        }
    }
}

private struct MindMapCanvasView: View {
    let document: MindMapDocument
    let selectedNodeID: UUID?
    let bottomInset: CGFloat
    let onNodeTap: (UUID) -> Void

    @State private var scale: CGFloat = 1
    @State private var panOffset: CGSize = .zero
    @State private var gestureScale: CGFloat = 1
    @State private var gestureOffset: CGSize = .zero

    var body: some View {
        GeometryReader { proxy in
            let renderedScale = max(0.72, min(gestureScale, 1.8))
            let renderedOffset = CGSize(
                width: panOffset.width + gestureOffset.width,
                height: panOffset.height + gestureOffset.height
            )

            ZStack {
                Canvas { context, size in
                    for edge in document.edges {
                        guard
                            let fromNode = document.node(id: edge.from),
                            let toNode = document.node(id: edge.to)
                        else { continue }

                        let fromCenter = project(fromNode.position, in: size, scale: renderedScale, offset: renderedOffset)
                        let toCenter = project(toNode.position, in: size, scale: renderedScale, offset: renderedOffset)
                        let fromRect = MindMapNodeLayoutMetrics.frame(for: fromNode, at: fromCenter, scale: renderedScale)
                        let toRect = MindMapNodeLayoutMetrics.frame(for: toNode, at: toCenter, scale: renderedScale)
                        let from = MindMapConnectorGeometry.borderAnchor(for: fromRect, toward: toCenter)
                        let to = MindMapConnectorGeometry.borderAnchor(for: toRect, toward: fromCenter)
                        var path = Path()
                        path.move(to: from)

                        let controlOffset = max(36, abs(to.x - from.x) * 0.34)
                        let direction = to.x >= from.x ? CGFloat(1) : CGFloat(-1)
                        path.addCurve(
                            to: to,
                            control1: CGPoint(x: from.x + (controlOffset * direction), y: from.y),
                            control2: CGPoint(x: to.x - (controlOffset * direction), y: to.y)
                        )

                        context.stroke(
                            path,
                            with: .color(edgeColor(edge.relation)),
                            style: StrokeStyle(lineWidth: selectedNodeID == edge.to ? 3 : 2, lineCap: .round)
                        )
                    }
                }

                ForEach(document.nodes) { node in
                    Button {
                        onNodeTap(node.id)
                    } label: {
                        MindMapNodeView(node: node, isSelected: node.id == selectedNodeID)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(nodeAccessibilityID(for: node))
                    .position(project(node.position, in: proxy.size, scale: renderedScale, offset: renderedOffset))
                    .scaleEffect(renderedScale)
                    .animation(.spring(response: 0.28, dampingFraction: 0.86), value: node.position)
                    .accessibilityLabel(node.title)
                    .accessibilityHint("Tap to select this node")
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture()
                    .onChanged { value in
                        gestureOffset = value.translation
                    }
                    .onEnded { value in
                        panOffset.width += value.translation.width
                        panOffset.height += value.translation.height
                        gestureOffset = .zero
                    }
            )
            .simultaneousGesture(
                MagnificationGesture()
                    .onChanged { value in
                        gestureScale = scale * value
                    }
                    .onEnded { value in
                        scale = max(0.72, min(scale * value, 1.8))
                        gestureScale = scale
                    }
            )
            .onAppear {
                gestureScale = scale
            }
        }
    }

    private func project(_ point: MindMapPoint, in size: CGSize, scale: CGFloat, offset: CGSize) -> CGPoint {
        let visibleHeight = max(0, size.height - bottomInset)
        return CGPoint(
            x: (size.width / 2) + (point.x * scale) + offset.width,
            y: (visibleHeight / 2) + (point.y * scale) + offset.height
        )
    }

    private func edgeColor(_ relation: MindMapEdgeRelation) -> Color {
        switch relation {
        case .expands, .supports:
            SparkTheme.accent.opacity(0.38)
        case .leadsTo:
            Color.mint.opacity(0.55)
        case .questions:
            Color.orange.opacity(0.5)
        case .dependsOn:
            Color.pink.opacity(0.42)
        case .contradicts:
            Color.red.opacity(0.42)
        }
    }

    private func nodeAccessibilityID(for node: MindMapNode) -> String {
        let slug = node.title
            .lowercased()
            .replacingOccurrences(of: " ", with: "-")
            .replacingOccurrences(of: "/", with: "-")
        return "mindmap-node-\(slug)"
    }
}

private struct MindMapNodeView: View {
    let node: MindMapNode
    let isSelected: Bool

    var body: some View {
        let nodeSize = MindMapNodeLayoutMetrics.size(for: node)

        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                Image(systemName: node.style.icon)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Color.white)
                    .frame(width: 22, height: 22)
                    .background(nodeColor.opacity(0.95), in: Circle())

                Text(node.title)
                    .font(SparkTypography.body(node.kind == .root ? 15 : 13, weight: .bold))
                    .foregroundStyle(SparkTheme.ink)
                    .lineLimit(2)
            }

            if node.summary.isEmpty == false {
                Text(node.summary)
                    .font(SparkTypography.body(11, weight: .medium))
                    .foregroundStyle(SparkTheme.muted)
                    .lineLimit(3)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(width: nodeSize.width, alignment: .leading)
        .frame(minHeight: nodeSize.height, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(isSelected ? nodeColor.opacity(0.18) : Color.white.opacity(0.92))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(isSelected ? nodeColor : SparkTheme.border, lineWidth: isSelected ? 2 : 1)
        )
        .shadow(color: .black.opacity(isSelected ? 0.12 : 0.06), radius: isSelected ? 18 : 12, y: 7)
        .scaleEffect(isSelected ? 1.03 : 1)
    }

    private var nodeColor: Color {
        switch node.style.color {
        case "mint":
            .mint
        case "amber":
            .orange
        case "rose":
            .pink
        case "slate":
            .gray
        case "indigo":
            .indigo
        default:
            SparkTheme.accent
        }
    }
}

private struct ChatBubbleView: View {
    let message: MindMapChatMessage

    var body: some View {
        HStack {
            if message.role == .assistant {
                bubble(fill: Color.white.opacity(0.92), foreground: SparkTheme.ink)
                Spacer(minLength: 36)
            } else {
                Spacer(minLength: 36)
                bubble(fill: SparkTheme.dark, foreground: .white)
            }
        }
    }

    private func bubble(fill: Color, foreground: Color) -> some View {
        Text(message.content)
            .font(SparkTypography.body(13, weight: .medium))
            .foregroundStyle(foreground)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(fill, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

enum MindMapComposerPresentation {
    static func placeholder(selectedNode: String?) -> String {
        if selectedNode == nil {
            return "Describe a brand new idea..."
        }

        return "Describe what to do with the selected node..."
    }
}
