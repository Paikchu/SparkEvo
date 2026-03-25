//
//  SparkEvoTests.swift
//  SparkEvoTests
//
//  Created by max on 2026/3/25.
//

import CoreFoundation
import Testing
@testable import SparkEvo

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
}
