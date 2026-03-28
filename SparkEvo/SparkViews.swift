//
//  SparkViews.swift
//  SparkEvo
//

import SwiftUI

enum GalleryExperience {
    static let sampleIdeasEnabled = false
    static let ideaDetailEnabled = false
}

struct AppShellView: View {
    @State private var appModel = SparkAppModel()
    @State private var selectedTab: AppTab = .gallery

    var body: some View {
        ZStack {
            SparkBackground()
            if appModel.authState.isSignedIn {
                currentScreen
            } else {
                AuthenticationScreen(model: appModel)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if appModel.authState.isSignedIn,
               appModel.activeMap == nil,
               selectedTab != .gallery,
               selectedTab != .spark {
                TopBarView(isGallery: selectedTab == .gallery)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 16) {
                if appModel.authState.isSignedIn,
                   selectedTab != .spark,
                   appModel.activeMap == nil {
                    HStack {
                        Spacer()

                        FloatingAddButtonView {
                            selectedTab = .spark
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
        .task {
            await appModel.restoreSession()
        }
    }

    @ViewBuilder
    private var currentScreen: some View {
        switch selectedTab {
        case .gallery:
            ZStack {
                GalleryScreen(
                    recentMaps: appModel.recentMaps,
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
                }
            }
        case .spark:
            NewSparkScreen(
                text: $appModel.sparkDraft,
                isSubmitting: appModel.isGeneratingMap,
                errorMessage: appModel.errorMessage,
                onBack: {
                    selectedTab = .gallery
                },
                onSubmit: {
                    Task {
                        await appModel.createMindMapFromDraft()
                        selectedTab = .gallery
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

struct AuthenticationScreen: View {
    @Bindable var model: SparkAppModel

    var body: some View {
        VStack(spacing: 22) {
            Circle()
                .fill(SparkTheme.accentFill)
                .frame(width: 68, height: 68)
                .overlay(
                    Image(systemName: "brain.head.profile")
                        .font(.system(size: 30, weight: .semibold))
                        .foregroundStyle(SparkTheme.accent)
                )

            Text("Sign in to SparkEvo")
                .font(SparkTypography.title(30, weight: .black))
                .foregroundStyle(SparkTheme.ink)

            Text("Use your email code to generate, revisit, and keep editing your mind maps across devices.")
                .font(SparkTypography.body(16, weight: .medium))
                .foregroundStyle(SparkTheme.muted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)

            VStack(spacing: 14) {
                TextField("Email address", text: $model.authEmail)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.emailAddress)
                    .autocorrectionDisabled()
                    .padding(18)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .accessibilityIdentifier("auth-email-input")

                if case .awaitingCode = model.authState {
                    TextField("6-digit code", text: $model.authCode)
                        .keyboardType(.numberPad)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(18)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .accessibilityIdentifier("auth-code-input")
                }

                if let errorMessage = model.errorMessage, errorMessage.isEmpty == false {
                    Text(errorMessage)
                        .font(SparkTypography.body(13, weight: .semibold))
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                Button {
                    Task {
                        if case .awaitingCode = model.authState {
                            await model.verifyEmailOTP()
                        } else {
                            await model.sendEmailOTP()
                        }
                    }
                } label: {
                    HStack(spacing: 12) {
                        if model.isAuthenticating {
                            ProgressView().tint(.white)
                        }
                        Text(buttonTitle)
                    }
                    .font(SparkTypography.body(15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(SparkTheme.dark, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("auth-primary-button")
            }
            .frame(width: SparkTheme.contentWidth)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, SparkTheme.outerPadding)
        .padding(.bottom, 80)
    }

    private var buttonTitle: String {
        if case .awaitingCode = model.authState {
            return "Verify Email Code"
        }
        return "Send Email Code"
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

struct GalleryScreen: View {
    private static let baseCardSpacing: CGFloat = 32

    let recentMaps: [MindMapDocument]
    let onMapTap: (MindMapDocument) -> Void
    @State private var cardMinYByID: [UUID: CGFloat] = [:]
    @State private var cardHeightByID: [UUID: CGFloat] = [:]

    var body: some View {
        let headerMotion = GalleryMotion.headerState(
            topCardMinY: cardMinYByID.values.min() ?? .infinity,
            headerHeight: SparkTheme.headerHeight
        )

        ZStack(alignment: .top) {
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(recentMaps.enumerated()), id: \.element.id) { index, map in
                            let motion = GalleryMotion.cardState(
                                cardMinY: cardMinYByID[map.id] ?? .infinity,
                                index: index,
                                headerHeight: SparkTheme.headerHeight
                            )
                            let spacingAfter = GalleryMotion.spacingAfterCard(
                                baseSpacing: Self.baseCardSpacing,
                                cardHeight: cardHeightByID[map.id] ?? 0,
                                motion: motion
                            )

                            GalleryMindMapCardView(map: map, motion: motion) {
                                onMapTap(map)
                            }
                            .background {
                                GeometryReader { proxy in
                                    Color.clear
                                        .preference(
                                            key: GalleryCardMinYPreferenceKey.self,
                                            value: [map.id: proxy.frame(in: .named("galleryScroll")).minY]
                                        )
                                        .preference(
                                            key: GalleryCardHeightPreferenceKey.self,
                                            value: [map.id: proxy.size.height]
                                        )
                                }
                            }
                            .padding(.bottom, spacingAfter)
                            .zIndex(Double(recentMaps.count - index))
                        }
                    }
                }
                .frame(width: SparkTheme.contentWidth)
                .padding(.top, SparkTheme.headerHeight + 16)
                .padding(.bottom, 180)
                .frame(maxWidth: .infinity)
            }
            .coordinateSpace(name: "galleryScroll")
            .scrollIndicators(.hidden)
            .onPreferenceChange(GalleryCardMinYPreferenceKey.self) { cardMinYByID = $0 }
            .onPreferenceChange(GalleryCardHeightPreferenceKey.self) { cardHeightByID = $0 }

            TopBarView(isGallery: true, motion: headerMotion)
                .zIndex(10)
        }
    }
}

private struct GalleryCardMinYPreferenceKey: PreferenceKey {
    static var defaultValue: [UUID: CGFloat] = [:]

    static func reduce(value: inout [UUID: CGFloat], nextValue: () -> [UUID: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

private struct GalleryCardHeightPreferenceKey: PreferenceKey {
    static var defaultValue: [UUID: CGFloat] = [:]

    static func reduce(value: inout [UUID: CGFloat], nextValue: () -> [UUID: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

struct NewSparkScreen: View {
    @Binding var text: String
    let isSubmitting: Bool
    let errorMessage: String?
    let onBack: () -> Void
    let onSubmit: () -> Void

    var body: some View {
        GeometryReader { proxy in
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
                        .background(Color.white, in: RoundedRectangle(cornerRadius: SparkTheme.cardRadius, style: .continuous))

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
                .padding(.top, max(proxy.size.height * 0.2, 132))
                .padding(.bottom, 180)
                .padding(.horizontal, SparkTheme.outerPadding)
            }
            .scrollIndicators(.hidden)
        }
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
