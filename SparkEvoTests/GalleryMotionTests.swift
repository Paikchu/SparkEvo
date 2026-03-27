//
//  GalleryMotionTests.swift
//  SparkEvoTests
//

import CoreFoundation
import Testing
@testable import SparkEvo

struct GalleryMotionTests {

    @Test func headerRemainsFullyVisibleWhenCardsAreBelowChrome() async throws {
        let state = GalleryMotion.headerState(topCardMinY: 148, headerHeight: SparkTheme.headerHeight)

        #expect(state.pushProgress == 0)
        #expect(state.offsetY == 0)
        #expect(state.visibleFraction == 1)
        #expect(state.fadeStartFraction == 1)
    }

    @Test func headerLiftsAndFadesAsCardPushesIntoIt() async throws {
        let state = GalleryMotion.headerState(topCardMinY: 20, headerHeight: SparkTheme.headerHeight)

        #expect(state.pushProgress > 0.95)
        #expect(state.offsetY < -20)
        #expect(state.visibleFraction == 0)
        #expect(state.fadeStartFraction == 0)
    }

    @Test func cardsNearTheTopCompressMoreThanCardsLowerInTheStack() async throws {
        let topCard = GalleryMotion.cardState(cardMinY: 48, index: 0, headerHeight: SparkTheme.headerHeight)
        let deeperCard = GalleryMotion.cardState(cardMinY: 48, index: 3, headerHeight: SparkTheme.headerHeight)

        #expect(topCard.pushProgress > deeperCard.pushProgress)
        #expect(topCard.offsetY < deeperCard.offsetY)
        #expect(topCard.scaleY < deeperCard.scaleY)
    }

    @Test func cardMotionIsClampedWhenFarAboveHeader() async throws {
        let state = GalleryMotion.cardState(cardMinY: -220, index: 0, headerHeight: SparkTheme.headerHeight)

        #expect(state.pushProgress == 1)
        #expect(state.scaleY >= 0.9)
        #expect(state.offsetY == -18)
    }

    @Test func spacingCompensationShrinksGapForCompressedCards() async throws {
        let motion = GalleryMotion.cardState(cardMinY: 48, index: 0, headerHeight: SparkTheme.headerHeight)
        let spacing = GalleryMotion.spacingAfterCard(baseSpacing: 32, cardHeight: 420, motion: motion)

        #expect(spacing < 32)
        #expect(spacing >= 0)
    }
}
