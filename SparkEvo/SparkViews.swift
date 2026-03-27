//
//  SparkViews.swift
//  SparkEvo
//

import SwiftUI

struct AppShellView: View {
    @Namespace private var detailTransition
    @State private var appModel = SparkAppModel()
    @State private var selectedTab: AppTab = .gallery
    @State private var selectedIdea: InspirationIdea?

    var body: some View {
        ZStack {
            SparkBackground()

            currentScreen
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if selectedIdea == nil, appModel.activeMap == nil, selectedTab != .gallery, selectedTab != .spark {
                TopBarView(isGallery: selectedTab == .gallery)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 16) {
                if selectedTab != .spark, selectedIdea == nil, appModel.activeMap == nil {
                    HStack {
                        Spacer()

                        FloatingAddButtonView {
                            selectedTab = .spark
                            selectedIdea = nil
                        }
                    }
                    .frame(width: SparkTheme.contentWidth)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 12)
            .padding(.bottom, 12)
            .background(.clear)
        }
        .background(SparkTheme.canvas)
    }

    @ViewBuilder
    private var currentScreen: some View {
        switch selectedTab {
        case .gallery:
            ZStack {
                GalleryScreen(
                    ideas: InspirationIdea.sampleIdeas,
                    recentMaps: appModel.recentMaps,
                    selectedIdeaSlug: selectedIdea?.slug,
                    namespace: detailTransition,
                    onIdeaTap: { idea in
                        withAnimation(.spring(response: 0.5, dampingFraction: 0.88)) {
                            selectedIdea = idea
                        }
                    },
                    onCreateTap: {
                        selectedTab = .spark
                        selectedIdea = nil
                    },
                    onMapTap: { map in
                        withAnimation(.spring(response: 0.5, dampingFraction: 0.88)) {
                            appModel.openMap(map)
                        }
                    }
                )

                if appModel.activeMap != nil {
                    MindMapDetailScreen(model: appModel) {
                        withAnimation(.spring(response: 0.5, dampingFraction: 0.9)) {
                            appModel.closeMap()
                        }
                    }
                    .zIndex(2)
                } else if let idea = selectedIdea {
                    EvolutionScreen(
                        idea: idea,
                        namespace: detailTransition,
                        onBack: {
                            withAnimation(.spring(response: 0.5, dampingFraction: 0.9)) {
                                selectedIdea = nil
                            }
                        }
                    )
                    .zIndex(1)
                }
            }
        case .spark:
            NewSparkScreen(
                text: $appModel.sparkDraft,
                isSubmitting: appModel.isGeneratingMap,
                errorMessage: appModel.errorMessage,
                onBack: {
                    selectedTab = .gallery
                    selectedIdea = nil
                },
                onSubmit: {
                    Task {
                        await appModel.createMindMapFromDraft()
                        if appModel.activeMap != nil {
                            selectedTab = .gallery
                        }
                    }
                }
            )
        case .favorites:
            PlaceholderScreen(
                title: "Favorites Coming Soon",
                message: "Save the concepts you want to revisit and continue evolving later.",
                symbol: "heart.fill"
            )
        case .profile:
            PlaceholderScreen(
                title: "Profile Coming Soon",
                message: "Personal settings, your history, and Spark preferences will live here.",
                symbol: "person.crop.circle.fill"
            )
        }
    }
}

struct TopBarView: View {
    let isGallery: Bool
    var motion: GalleryMotion.HeaderState = .rest

    var body: some View {
        ZStack {
            HStack(spacing: 10) {
                Image(systemName: "sparkles")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(SparkTheme.dark)

                Text("INSPIRIT")
                    .font(SparkTypography.title(20, weight: .black))
                    .foregroundStyle(SparkTheme.dark)
                    .tracking(-0.8)
            }
            .compositingGroup()
            .offset(y: motion.offsetY)
            .mask(alignment: .top) {
                GeometryReader { proxy in
                    let visibleHeight = proxy.size.height * motion.visibleFraction
                    let fadeStart = min(visibleHeight, proxy.size.height * motion.fadeStartFraction)
                    let fadeHeight = max(1, visibleHeight - fadeStart)

                    ZStack(alignment: .top) {
                        Rectangle()
                            .frame(height: fadeStart)

                        LinearGradient(
                            colors: [.white, .clear],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: fadeHeight)
                        .offset(y: fadeStart)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: SparkTheme.headerHeight)
        .accessibilityIdentifier("inspirit-header")
    }
}

struct FloatingComposerView: View {
    let placeholder: String
    @Binding var text: String
    let onSend: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .font(SparkTypography.body(14, weight: .medium))
                .foregroundStyle(SparkTheme.ink)
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .accessibilityIdentifier("composer-input")

            Button(action: onSend) {
                Circle()
                    .fill(SparkTheme.dark)
                    .frame(width: 44, height: 44)
                    .overlay(
                        Image(systemName: "sparkles")
                            .font(.system(size: 17, weight: .medium))
                            .foregroundStyle(.white)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(11)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().stroke(Color.black.opacity(0.07), lineWidth: 1))
        .shadow(color: .black.opacity(0.08), radius: 20, y: 12)
    }
}

struct FloatingAddButtonView: View {
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            ZStack {
                Circle()
                    .fill(.ultraThinMaterial)

                Circle()
                    .fill(SparkTheme.dark.opacity(0.28))

                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: 56, height: 56)
            .overlay(
                Circle()
                    .stroke(Color.white.opacity(0.34), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .shadow(color: .black.opacity(0.18), radius: 24, y: 14)
        .accessibilityIdentifier("new-sparking-button")
    }
}

struct IdeaCardView: View {
    let idea: InspirationIdea
    let namespace: Namespace.ID
    let isHidden: Bool
    var motion: GalleryMotion.CardState = .rest
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 0) {
                ZStack(alignment: .topTrailing) {
                    Image(idea.imageName)
                        .resizable()
                        .scaledToFill()
                        .frame(height: 224)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: SparkTheme.cardRadius, style: .continuous))
                        .matchedGeometryEffect(id: "image-\(idea.slug)", in: namespace)

                    Text(idea.stage.badgeText)
                        .font(SparkTypography.body(10, weight: .bold))
                        .foregroundStyle(Color.primary.opacity(0.85))
                        .textCase(.uppercase)
                        .tracking(1.0)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 5)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(Capsule().stroke(Color.black.opacity(0.05), lineWidth: 1))
                        .padding(16)
                        .matchedGeometryEffect(id: "badge-\(idea.slug)", in: namespace)
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text(idea.title)
                        .font(SparkTypography.title(20, weight: .bold))
                        .foregroundStyle(Color(red: 0.1, green: 0.1, blue: 0.1))

                    Text(idea.summary)
                        .font(SparkTypography.body(14))
                        .foregroundStyle(Color(red: 0.37, green: 0.39, blue: 0.41))
                        .lineSpacing(5)

                    HStack(spacing: 16) {
                        HStack(spacing: 6) {
                            Image(systemName: "calendar")
                            Text(idea.dateText)
                        }

                        HStack(spacing: 6) {
                            Image(systemName: "heart")
                            Text(idea.statText)
                        }
                    }
                    .font(SparkTypography.body(12, weight: .medium))
                    .foregroundStyle(SparkTheme.softText)
                }
                .padding(32)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: SparkTheme.cardRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: SparkTheme.cardRadius, style: .continuous)
                    .stroke(SparkTheme.border, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.04), radius: 18, y: 8)
            .matchedGeometryEffect(id: "card-\(idea.slug)", in: namespace)
        }
        .buttonStyle(.plain)
        .opacity(isHidden ? 0 : 1)
        .scaleEffect(x: 1, y: motion.scaleY, anchor: .top)
        .offset(y: motion.offsetY)
        .accessibilityIdentifier("idea-card-\(idea.slug)")
    }
}

struct GalleryScreen: View {
    private static let baseCardSpacing: CGFloat = 32

    let ideas: [InspirationIdea]
    let recentMaps: [MindMapDocument]
    let selectedIdeaSlug: String?
    let namespace: Namespace.ID
    let onIdeaTap: (InspirationIdea) -> Void
    let onCreateTap: () -> Void
    let onMapTap: (MindMapDocument) -> Void
    @State private var cardMinYBySlug: [String: CGFloat] = [:]
    @State private var cardHeightBySlug: [String: CGFloat] = [:]

    var body: some View {
        let headerMotion = GalleryMotion.headerState(
            topCardMinY: cardMinYBySlug.values.min() ?? .infinity,
            headerHeight: SparkTheme.headerHeight
        )

        ZStack(alignment: .top) {
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    if recentMaps.isEmpty == false {
                        VStack(alignment: .leading, spacing: 16) {
                            Text("Recent Mind Maps")
                                .font(SparkTypography.title(28, weight: .black))
                                .foregroundStyle(SparkTheme.ink)

                            Text("Open the generated maps from your recent sparks and continue editing them on the canvas.")
                                .font(SparkTypography.body(14, weight: .medium))
                                .foregroundStyle(SparkTheme.muted)
                                .lineSpacing(5)

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 18) {
                                    ForEach(recentMaps) { map in
                                        RecentMindMapCardView(map: map) {
                                            onMapTap(map)
                                        }
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }

                    LazyVStack(spacing: 0) {
                        ForEach(Array(ideas.enumerated()), id: \.element.id) { index, idea in
                            let motion = GalleryMotion.cardState(
                                cardMinY: cardMinYBySlug[idea.slug] ?? .infinity,
                                index: index,
                                headerHeight: SparkTheme.headerHeight
                            )
                            let spacingAfter = GalleryMotion.spacingAfterCard(
                                baseSpacing: Self.baseCardSpacing,
                                cardHeight: cardHeightBySlug[idea.slug] ?? 0,
                                motion: motion
                            )

                            IdeaCardView(
                                idea: idea,
                                namespace: namespace,
                                isHidden: selectedIdeaSlug == idea.slug,
                                motion: motion
                            ) {
                                onIdeaTap(idea)
                            }
                            .background {
                                GeometryReader { proxy in
                                    Color.clear
                                        .preference(
                                            key: GalleryCardMinYPreferenceKey.self,
                                            value: [idea.slug: proxy.frame(in: .named("galleryScroll")).minY]
                                        )
                                        .preference(
                                            key: GalleryCardHeightPreferenceKey.self,
                                            value: [idea.slug: proxy.size.height]
                                        )
                                }
                            }
                            .padding(.bottom, spacingAfter)
                            .zIndex(Double(ideas.count - index))
                        }

                        NewConceptPlaceholder(onTap: onCreateTap)
                    }
                }
                .frame(width: SparkTheme.contentWidth)
                .padding(.top, SparkTheme.headerHeight + 16)
                .padding(.bottom, 180)
                .frame(maxWidth: .infinity)
            }
            .coordinateSpace(name: "galleryScroll")
            .scrollIndicators(.hidden)
            .onPreferenceChange(GalleryCardMinYPreferenceKey.self) { cardMinYBySlug = $0 }
            .onPreferenceChange(GalleryCardHeightPreferenceKey.self) { cardHeightBySlug = $0 }

            TopBarView(isGallery: true, motion: headerMotion)
                .zIndex(10)
        }
    }
}

private struct GalleryCardMinYPreferenceKey: PreferenceKey {
    static var defaultValue: [String: CGFloat] = [:]

    static func reduce(value: inout [String: CGFloat], nextValue: () -> [String: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

private struct GalleryCardHeightPreferenceKey: PreferenceKey {
    static var defaultValue: [String: CGFloat] = [:]

    static func reduce(value: inout [String: CGFloat], nextValue: () -> [String: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

struct EvolutionScreen: View {
    let idea: InspirationIdea
    let namespace: Namespace.ID
    let onBack: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            DetailTopBarView(idea: idea, onBack: onBack)

            ScrollView {
                VStack {
                    VStack(alignment: .leading, spacing: 24) {
                        ZStack(alignment: .topTrailing) {
                            Image(idea.imageName)
                                .resizable()
                                .scaledToFill()
                                .frame(height: 280)
                                .frame(maxWidth: .infinity)
                                .clipShape(RoundedRectangle(cornerRadius: SparkTheme.cardRadius, style: .continuous))
                                .matchedGeometryEffect(id: "image-\(idea.slug)", in: namespace)

                            Text(idea.stage.badgeText)
                                .font(SparkTypography.body(10, weight: .bold))
                                .foregroundStyle(Color.primary.opacity(0.85))
                                .textCase(.uppercase)
                                .tracking(1.0)
                                .padding(.horizontal, 13)
                                .padding(.vertical, 5)
                                .background(.ultraThinMaterial, in: Capsule())
                                .overlay(Capsule().stroke(Color.black.opacity(0.05), lineWidth: 1))
                                .padding(16)
                                .matchedGeometryEffect(id: "badge-\(idea.slug)", in: namespace)
                        }

                        VStack(alignment: .leading, spacing: 14) {
                            Text(idea.detailTitle)
                                .font(SparkTypography.title(24, weight: .bold))
                                .foregroundStyle(SparkTheme.ink)

                            Text(idea.summary)
                                .font(SparkTypography.body(14))
                                .foregroundStyle(SparkTheme.muted)
                                .lineSpacing(8)

                            HStack(spacing: 16) {
                                HStack(spacing: 6) {
                                    Image(systemName: "calendar")
                                    Text(idea.dateText)
                                }

                                HStack(spacing: 6) {
                                    Image(systemName: "heart")
                                    Text(idea.statText)
                                }
                            }
                            .font(SparkTypography.body(12, weight: .medium))
                            .foregroundStyle(SparkTheme.softText)
                        }

                        if !idea.targetMarket.isEmpty || !idea.keyUSP.isEmpty {
                            HStack(spacing: 16) {
                                DetailChip(title: "Target Market", value: idea.targetMarket)
                                DetailChip(title: "Key USP", value: idea.keyUSP)
                            }
                        }

                        Text(idea.longDescription)
                            .font(SparkTypography.body(14, weight: .medium))
                            .foregroundStyle(SparkTheme.muted)
                            .lineSpacing(9)
                    }
                    .padding(32)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: SparkTheme.largeCardRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: SparkTheme.largeCardRadius, style: .continuous)
                            .stroke(SparkTheme.border, lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.05), radius: 24, y: 8)
                    .matchedGeometryEffect(id: "card-\(idea.slug)", in: namespace)
                }
                .frame(width: SparkTheme.contentWidth)
                .padding(.top, 16)
                .padding(.bottom, 180)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .background(SparkTheme.canvas.ignoresSafeArea())
        .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
    }
}

struct DetailTopBarView: View {
    let idea: InspirationIdea
    let onBack: () -> Void

    var body: some View {
        HStack {
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(SparkTheme.dark)
                    .frame(width: 36, height: 36)
                    .background(Color.white.opacity(0.9), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("detail-back-button")

            Spacer()

            ShareLink(item: "\(idea.detailTitle)\n\n\(idea.longDescription)") {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(SparkTheme.dark)
                    .frame(width: 36, height: 36)
                    .background(Color.white.opacity(0.9), in: Circle())
            }
            .accessibilityIdentifier("detail-share-button")
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(.ultraThinMaterial)
    }
}

struct NewSparkScreen: View {
    @Binding var text: String
    let isSubmitting: Bool
    let errorMessage: String?
    let onBack: () -> Void
    let onSubmit: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 18) {
                    Circle()
                        .fill(SparkTheme.accentFill)
                        .frame(width: 64, height: 64)
                        .overlay(
                            Image(systemName: "sparkles")
                                .font(.system(size: 28, weight: .medium))
                                .foregroundStyle(SparkTheme.accent)
                        )

                    Text("New Sparking")
                        .font(SparkTypography.title(30, weight: .black))
                        .foregroundStyle(SparkTheme.ink)

                    Text("Describe your daily thought, then let Spark expand it into an actionable, editable mind map.")
                        .font(SparkTypography.body(18, weight: .medium))
                        .foregroundStyle(SparkTheme.muted)
                        .multilineTextAlignment(.center)
                        .lineSpacing(7)
                        .frame(maxWidth: 334)
                }

                VStack(alignment: .leading, spacing: 14) {
                    Text("Today’s Spark")
                        .font(SparkTypography.body(12, weight: .bold))
                        .foregroundStyle(SparkTheme.muted)
                        .textCase(.uppercase)
                        .tracking(1)

                    TextField(
                        "Describe the idea, opportunity, question, or tension you want to expand...",
                        text: $text,
                        axis: .vertical
                    )
                    .textFieldStyle(.plain)
                    .font(SparkTypography.body(16, weight: .medium))
                    .lineLimit(8...14)
                    .padding(20)
                    .accessibilityIdentifier("composer-input")
                    .background(Color.white.opacity(0.92), in: RoundedRectangle(cornerRadius: SparkTheme.cardRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: SparkTheme.cardRadius, style: .continuous)
                            .stroke(SparkTheme.border, lineWidth: 1)
                    )

                    HStack(spacing: 12) {
                        Label("AI analysis", systemImage: "brain")
                        Label("Canvas detail", systemImage: "point.3.connected.trianglepath.dotted")
                    }
                    .font(SparkTypography.body(12, weight: .semibold))
                    .foregroundStyle(SparkTheme.softText)

                    if let errorMessage, errorMessage.isEmpty == false {
                        Text(errorMessage)
                            .font(SparkTypography.body(13, weight: .semibold))
                            .foregroundStyle(.red)
                    }

                    Button(action: onSubmit) {
                        HStack(spacing: 12) {
                            if isSubmitting {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Image(systemName: "sparkles")
                            }

                            Text(isSubmitting ? "Generating..." : "Generate Mind Map")
                        }
                        .font(SparkTypography.body(15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(SparkTheme.dark, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSubmitting)
                    .accessibilityIdentifier("generate-mindmap-button")
                }
                .frame(width: SparkTheme.contentWidth)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 132)
            .padding(.bottom, 180)
            .padding(.horizontal, SparkTheme.outerPadding)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(SparkTheme.dark)
                        .frame(width: 36, height: 36)
                        .background(Color.white.opacity(0.9), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("new-sparking-back-button")

                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 8)
            .background(.clear)
        }
    }
}

struct PlaceholderScreen: View {
    let title: String
    let message: String
    let symbol: String

    var body: some View {
        VStack(spacing: 20) {
            Circle()
                .fill(Color.white.opacity(0.9))
                .frame(width: 72, height: 72)
                .overlay(
                    Image(systemName: symbol)
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(SparkTheme.accent)
                )

            Text(title)
                .font(SparkTypography.title(28, weight: .black))
                .foregroundStyle(SparkTheme.ink)

            Text(message)
                .font(SparkTypography.body(17, weight: .medium))
                .foregroundStyle(SparkTheme.muted)
                .multilineTextAlignment(.center)
                .lineSpacing(6)
                .frame(maxWidth: 320)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.top, 128)
        .padding(.bottom, 220)
        .padding(.horizontal, SparkTheme.outerPadding)
    }
}

struct DetailChip: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(SparkTypography.body(10, weight: .bold))
                .foregroundStyle(SparkTheme.muted)
                .textCase(.uppercase)
                .tracking(1)

            Text(value)
                .font(SparkTypography.body(14, weight: .semibold))
                .foregroundStyle(SparkTheme.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(17)
        .background(
            RoundedRectangle(cornerRadius: SparkTheme.largeCardRadius, style: .continuous)
                .fill(SparkTheme.softCard)
        )
        .overlay(
            RoundedRectangle(cornerRadius: SparkTheme.largeCardRadius, style: .continuous)
                .stroke(Color.black.opacity(0.03), lineWidth: 1)
        )
    }
}

struct PillLabel: View {
    let text: String
    let foreground: Color
    let fill: Color

    var body: some View {
        Text(text)
            .font(SparkTypography.body(12, weight: .bold))
            .foregroundStyle(foreground)
            .textCase(.uppercase)
            .tracking(0.6)
            .padding(.horizontal, 17)
            .padding(.vertical, 8)
            .background(fill, in: Capsule())
            .overlay(Capsule().stroke(foreground.opacity(0.12), lineWidth: 1))
    }
}

struct NewConceptPlaceholder: View {
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 16) {
                Circle()
                    .fill(Color(.systemGray6))
                    .frame(width: 64, height: 64)
                    .overlay(
                        Image(systemName: "plus")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(.secondary)
                    )

                Text("NEW CONCEPT")
                    .font(SparkTypography.body(12, weight: .bold))
                    .foregroundStyle(Color(red: 0.15, green: 0.15, blue: 0.15))
                    .tracking(1.2)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 196)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: SparkTheme.cardRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: SparkTheme.cardRadius, style: .continuous)
                    .stroke(Color(.systemGray4), style: StrokeStyle(lineWidth: 2, dash: [8, 8]))
            )
        }
        .buttonStyle(.plain)
    }
}

struct SparkBackground: View {
    var body: some View {
        ZStack {
            SparkTheme.canvas.ignoresSafeArea()

            Circle()
                .fill(SparkTheme.accent.opacity(0.06))
                .blur(radius: 60)
                .frame(width: 180, height: 440)
                .offset(x: -150, y: -220)

            Circle()
                .fill(SparkTheme.dark.opacity(0.04))
                .blur(radius: 60)
                .frame(width: 180, height: 440)
                .offset(x: 150, y: 420)
        }
        .ignoresSafeArea()
    }
}
