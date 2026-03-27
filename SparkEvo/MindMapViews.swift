//
//  MindMapViews.swift
//  SparkEvo
//

import SwiftUI
import Observation

struct RecentMindMapCardView: View {
    let map: MindMapDocument
    let onTap: () -> Void

    private var nodeCountText: String {
        "\(map.nodes.count) nodes"
    }

    private var actionCountText: String {
        let actionCount = map.nodes.filter { $0.kind == .action || $0.kind == .task }.count
        return "\(actionCount) action items"
    }

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    PillLabel(
                        text: map.status.rawValue,
                        foreground: SparkTheme.accent,
                        fill: SparkTheme.accentFill
                    )

                    Spacer()

                    Text(map.updatedAt.formatted(date: .abbreviated, time: .shortened))
                        .font(SparkTypography.body(11, weight: .semibold))
                        .foregroundStyle(SparkTheme.softText)
                }

                Text(map.title)
                    .font(SparkTypography.title(20, weight: .black))
                    .foregroundStyle(SparkTheme.ink)
                    .multilineTextAlignment(.leading)

                Text(map.rootNode?.summary ?? "Open this map to continue evolving the spark.")
                    .font(SparkTypography.body(13, weight: .medium))
                    .foregroundStyle(SparkTheme.muted)
                    .lineSpacing(5)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)

                HStack(spacing: 12) {
                    Label(nodeCountText, systemImage: "point.3.connected.trianglepath.dotted")
                    Label(actionCountText, systemImage: "checkmark.circle")
                }
                .font(SparkTypography.body(11, weight: .semibold))
                .foregroundStyle(SparkTheme.softText)
            }
            .padding(22)
            .frame(width: min(320, SparkTheme.contentWidth), alignment: .leading)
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

struct MindMapDetailScreen: View {
    @Bindable var model: SparkAppModel
    let onBack: () -> Void

    @State private var mapPrompt = ""
    @State private var nodePrompt = ""
    @State private var addPrompt = ""
    @State private var selectedMode: ChatMode = .map
    @State private var showingNodePromptSheet = false
    @State private var showingAddNodeSheet = false

    private enum ChatMode: String, CaseIterable, Identifiable {
        case map = "Whole Map"
        case node = "Selected Node"

        var id: String { rawValue }
    }

    var body: some View {
        if let map = model.activeMap {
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

                        Text("Canvas mind map with AI chat, node edit, add, delete, and auto rebalance.")
                            .font(SparkTypography.body(12, weight: .medium))
                            .foregroundStyle(SparkTheme.muted)
                            .lineLimit(2)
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

                ScrollView {
                    VStack(spacing: 18) {
                        MindMapCanvasView(
                            document: map,
                            selectedNodeID: model.selectedNodeID,
                            onNodeTap: { nodeID in
                                model.selectNode(nodeID)
                                selectedMode = .node
                            }
                        )
                        .frame(height: 430)
                        .background(
                            RoundedRectangle(cornerRadius: SparkTheme.largeCardRadius, style: .continuous)
                                .fill(Color.white.opacity(0.72))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: SparkTheme.largeCardRadius, style: .continuous)
                                .stroke(SparkTheme.border, lineWidth: 1)
                        )

                        if let selectedNode = model.selectedNode {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Text("Selected Node")
                                        .font(SparkTypography.body(12, weight: .bold))
                                        .foregroundStyle(SparkTheme.muted)
                                        .textCase(.uppercase)
                                        .tracking(1)

                                    Spacer()

                                    Button("Clear") {
                                        model.selectNode(nil)
                                        selectedMode = .map
                                    }
                                    .font(SparkTypography.body(12, weight: .semibold))
                                    .foregroundStyle(SparkTheme.accent)
                                }

                                Text(selectedNode.title)
                                    .font(SparkTypography.title(19, weight: .bold))
                                    .foregroundStyle(SparkTheme.ink)

                                Text(selectedNode.summary)
                                    .font(SparkTypography.body(14, weight: .medium))
                                    .foregroundStyle(SparkTheme.muted)
                                    .lineSpacing(6)

                                HStack(spacing: 12) {
                                    Button("Edit With AI") {
                                        nodePrompt = ""
                                        showingNodePromptSheet = true
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .accessibilityIdentifier("selected-node-edit-button")

                                    Button("Add Child") {
                                        addPrompt = ""
                                        showingAddNodeSheet = true
                                    }
                                    .buttonStyle(.bordered)
                                    .accessibilityIdentifier("selected-node-add-button")

                                    Button("Delete") {
                                        model.deleteSelectedNode()
                                    }
                                    .buttonStyle(.bordered)
                                    .tint(.red)
                                    .disabled(selectedNode.id == map.rootNodeID)
                                    .accessibilityIdentifier("selected-node-delete-button")
                                }
                            }
                            .padding(20)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: SparkTheme.cardRadius, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: SparkTheme.cardRadius, style: .continuous)
                                    .stroke(SparkTheme.border, lineWidth: 1)
                            )
                        }

                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("AI Chat")
                                    .font(SparkTypography.body(12, weight: .bold))
                                    .foregroundStyle(SparkTheme.muted)
                                    .textCase(.uppercase)
                                    .tracking(1)

                                Spacer()
                            }

                            if model.selectedNode != nil {
                                Picker("Mode", selection: $selectedMode) {
                                    ForEach(ChatMode.allCases) { mode in
                                        Text(mode.rawValue).tag(mode)
                                    }
                                }
                                .pickerStyle(.segmented)
                            }

                            LazyVStack(spacing: 10) {
                                ForEach(model.activeMap?.chatMessages ?? []) { message in
                                    ChatBubbleView(message: message)
                                }
                            }

                            HStack(alignment: .bottom, spacing: 12) {
                                TextField(
                                    selectedMode == .node ? "Tell AI how to modify the selected node..." : "Chat with the whole map...",
                                    text: $mapPrompt,
                                    axis: .vertical
                                )
                                .textFieldStyle(.plain)
                                .font(SparkTypography.body(14, weight: .medium))
                                .lineLimit(1...4)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 14)
                                .accessibilityIdentifier("mindmap-chat-input")
                                .background(Color.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                                Button {
                                    let prompt = mapPrompt
                                    mapPrompt = ""
                                    Task {
                                        if selectedMode == .node, model.selectedNode != nil {
                                            await model.sendNodePrompt(prompt)
                                        } else {
                                            await model.sendMapPrompt(prompt)
                                        }
                                    }
                                } label: {
                                    Image(systemName: "paperplane.fill")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(.white)
                                        .frame(width: 46, height: 46)
                                        .background(SparkTheme.dark, in: Circle())
                                }
                                .buttonStyle(.plain)
                                .disabled(mapPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                                .accessibilityIdentifier("mindmap-chat-send-button")
                            }
                        }
                        .padding(20)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: SparkTheme.cardRadius, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: SparkTheme.cardRadius, style: .continuous)
                                .stroke(SparkTheme.border, lineWidth: 1)
                        )

                        if let errorMessage = model.errorMessage {
                            Text(errorMessage)
                                .font(SparkTypography.body(13, weight: .semibold))
                                .foregroundStyle(.red)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .frame(width: SparkTheme.contentWidth)
                    .padding(.top, 18)
                    .padding(.bottom, 44)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
                .background(SparkTheme.canvas)
            }
            .background(SparkTheme.canvas.ignoresSafeArea())
            .sheet(isPresented: $showingNodePromptSheet) {
                        PromptSheetView(
                    title: "Edit Selected Node",
                    message: "Describe how AI should modify this branch.",
                    text: $nodePrompt,
                    actionLabel: "Apply",
                    action: {
                        let prompt = nodePrompt
                        nodePrompt = ""
                        showingNodePromptSheet = false
                        Task { await model.sendNodePrompt(prompt) }
                    }
                        )
                        .presentationDetents([.medium])
                    }
            .sheet(isPresented: $showingAddNodeSheet) {
                        PromptSheetView(
                    title: "Add Child Node",
                    message: "Describe the node or branch you want AI to create under the selected node.",
                    text: $addPrompt,
                    actionLabel: "Create",
                    action: {
                        let prompt = addPrompt
                        addPrompt = ""
                        showingAddNodeSheet = false
                        Task { await model.addChildNode(prompt: prompt) }
                    }
                        )
                        .presentationDetents([.medium])
                    }
        }
    }
}

private struct MindMapCanvasView: View {
    let document: MindMapDocument
    let selectedNodeID: UUID?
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

                        let from = project(fromNode.position, in: size, scale: renderedScale, offset: renderedOffset)
                        let to = project(toNode.position, in: size, scale: renderedScale, offset: renderedOffset)
                        var path = Path()
                        path.move(to: from)

                        let controlOffset = abs(to.x - from.x) * 0.32
                        path.addCurve(
                            to: to,
                            control1: CGPoint(x: from.x + controlOffset, y: from.y),
                            control2: CGPoint(x: to.x - controlOffset, y: to.y)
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
        CGPoint(
            x: (size.width / 2) + (point.x * scale) + offset.width,
            y: (size.height / 2) + (point.y * scale) + offset.height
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
        .frame(width: node.kind == .root ? 228 : 178, alignment: .leading)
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

private struct PromptSheetView: View {
    let title: String
    let message: String
    @Binding var text: String
    let actionLabel: String
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(title)
                .font(SparkTypography.title(22, weight: .black))
                .foregroundStyle(SparkTheme.ink)

            Text(message)
                .font(SparkTypography.body(14, weight: .medium))
                .foregroundStyle(SparkTheme.muted)
                .lineSpacing(6)

            TextField("Type here...", text: $text, axis: .vertical)
                .textFieldStyle(.plain)
                .font(SparkTypography.body(15, weight: .medium))
                .lineLimit(3...8)
                .padding(16)
                .accessibilityIdentifier("prompt-sheet-input")
                .background(Color.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            Button(actionLabel, action: action)
                .buttonStyle(.borderedProminent)
                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityIdentifier("prompt-sheet-submit-button")

            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(SparkTheme.canvas)
    }
}
