//
//  SparkEvoTests.swift
//  SparkEvoTests
//
//  Created by max on 2026/3/25.
//

import CoreFoundation
import Testing
@testable import SparkEvo

@MainActor
struct SparkEvoTests {

    @Test func ideaStageBadgeTextMatchesDesignLanguage() async throws {
        #expect(IdeaStage.ideation.badgeText == "V1 - Ideation")
        #expect(IdeaStage.refining.badgeText == "V2 - Refining")
        #expect(IdeaStage.finalizing.badgeText == "V4 - Finalizing")
    }

    @Test func sampleIdeasProvideExpectedGalleryContent() async throws {
        let ideas = InspirationIdea.sampleIdeas

        #expect(ideas.count == 5)
        #expect(ideas.first?.title == "Eco-friendly Cafe")
        #expect(ideas.first?.stage == .refining)
        #expect(ideas.last?.title == "Analog OS")
    }

    @Test func featuredIdeaMatchesEvolutionScreen() async throws {
        let featuredIdea = InspirationIdea.featuredIdea

        #expect(featuredIdea.title == "Eco-friendly Cafe Idea")
        #expect(featuredIdea.tagline == "Active Concept")
        #expect(featuredIdea.category == "Sustainable")
        #expect(featuredIdea.targetMarket == "Urban Professionals")
        #expect(featuredIdea.keyUSP == "Zero-Waste Operations")
    }

    @Test func layoutRatiosMatchCurrentDesignDirection() async throws {
        #expect(Int(SparkTheme.contentWidthRatio * 100) == 90)
        #expect(SparkTheme.contentWidth > 0)
    }

    @Test func selectedNodePromptInfersDeleteIntent() async throws {
        let intent = MindMapPromptIntent.resolve(
            prompt: "请删除这个节点，并清理它下面的内容",
            hasSelectedNode: true,
            isRootNodeSelected: false
        )

        #expect(intent == .deleteNode)
    }

    @Test func selectedNodePromptInfersAddChildIntent() async throws {
        let intent = MindMapPromptIntent.resolve(
            prompt: "给这个节点加一个子节点，写成会员裂变活动",
            hasSelectedNode: true,
            isRootNodeSelected: false
        )

        #expect(intent == .addChild)
    }

    @Test func userVisibleChatMessagesHideUserPrompts() async throws {
        let map = MindMapDocument.fixture()
            .appendingChatMessage(role: .user, content: "delete this node", scope: .node)
            .appendingChatMessage(role: .assistant, content: "I deleted that node.", scope: .node)

        #expect(map.userVisibleChatMessages.count == 1)
        #expect(map.userVisibleChatMessages.first?.role == .assistant)
        #expect(map.userVisibleChatMessages.first?.content == "I deleted that node.")
    }

    @Test func composerPlaceholderReflectsSelectionContext() async throws {
        #expect(MindMapComposerPresentation.placeholder(selectedNode: nil) == "Describe a brand new idea...")
        #expect(MindMapComposerPresentation.placeholder(selectedNode: "Insight 4") == "Describe what to do with the selected node...")
    }

    @Test func mindMapCanvasUsesAvailableScreenHeight() async throws {
        let canvasHeight = MindMapDetailLayout.canvasMinHeight(for: 844)

        #expect(canvasHeight > 430)
        #expect(canvasHeight == 772)
    }

    @Test func mindMapComposerKeepsReservedCanvasSpace() async throws {
        #expect(MindMapDetailLayout.composerReservedHeight >= 140)
    }

    @Test func galleryExperienceOnlyShowsMindMaps() async throws {
        #expect(GalleryExperience.sampleIdeasEnabled == false)
        #expect(GalleryExperience.ideaDetailEnabled == false)
    }

    @Test func galleryHeaderRespondsToTopCardIntrusion() async throws {
        let state = GalleryMotion.headerState(
            topCardMinY: 20,
            headerHeight: SparkTheme.headerHeight
        )

        #expect(state.visibleFraction == 0)
        #expect(state.offsetY < 0)
        #expect(state.pushProgress == 1)
    }
}
