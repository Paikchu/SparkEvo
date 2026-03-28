//
//  GalleryMotion.swift
//  SparkEvo
//

import CoreGraphics

enum GalleryMotion {
    static let headerHideDistance: CGFloat = 48

    struct HeaderState: Equatable {
        let pushProgress: CGFloat
        let offsetY: CGFloat
        let visibleFraction: CGFloat
        let fadeStartFraction: CGFloat

        static let rest = HeaderState(
            pushProgress: 0,
            offsetY: 0,
            visibleFraction: 1,
            fadeStartFraction: 1
        )
    }

    struct CardState: Equatable {
        let pushProgress: CGFloat
        let offsetY: CGFloat
        let scaleY: CGFloat

        static let rest = CardState(pushProgress: 0, offsetY: 0, scaleY: 1)
    }

    static func headerState(scrollOffsetY: CGFloat) -> HeaderState {
        guard scrollOffsetY.isFinite, scrollOffsetY > 0 else {
            return .rest
        }

        let progress = clamp(scrollOffsetY / headerHideDistance)

        return HeaderState(
            pushProgress: progress,
            offsetY: -26 * progress,
            visibleFraction: 1 - progress,
            fadeStartFraction: max(0, 1 - (1.05 * progress))
        )
    }

    static func headerState(topCardMinY: CGFloat, headerHeight: CGFloat) -> HeaderState {
        guard topCardMinY.isFinite else {
            return .rest
        }

        let triggerTop = headerHeight + 28
        let progress = clamp((triggerTop - topCardMinY) / 60)

        return HeaderState(
            pushProgress: progress,
            offsetY: -26 * progress,
            visibleFraction: 1 - progress,
            fadeStartFraction: max(0, 1 - (1.05 * progress))
        )
    }

    static func cardState(cardMinY: CGFloat, index: Int, headerHeight: CGFloat) -> CardState {
        guard cardMinY.isFinite else {
            return .rest
        }

        let depthFactor = max(0.35, 1 - (CGFloat(index) * 0.16))
        let intrusion = max(0, (headerHeight + 28) - cardMinY)
        let progress = clamp((intrusion / 92) * depthFactor)

        return CardState(
            pushProgress: progress,
            offsetY: -18 * progress,
            scaleY: 1 - (0.08 * progress)
        )
    }

    static func spacingAfterCard(
        baseSpacing: CGFloat,
        cardHeight: CGFloat,
        motion: CardState
    ) -> CGFloat {
        let visualBottomRise = (-motion.offsetY) + (cardHeight * (1 - motion.scaleY))
        return max(0, baseSpacing - visualBottomRise)
    }

    private static func clamp(_ value: CGFloat) -> CGFloat {
        min(max(value, 0), 1)
    }
}
