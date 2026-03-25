//
//  InspirationModels.swift
//  SparkEvo
//

import Foundation

enum AppTab: String, CaseIterable, Identifiable {
    case spark
    case gallery
    case favorites
    case profile

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .spark: "sparkles"
        case .gallery: "safari"
        case .favorites: "heart"
        case .profile: "person"
        }
    }

    var accessibilityIdentifier: String {
        "tab-\(rawValue)"
    }
}

enum IdeaStage: Equatable {
    case ideation
    case refining
    case finalizing

    var badgeText: String {
        switch self {
        case .ideation: "V1 - Ideation"
        case .refining: "V2 - Refining"
        case .finalizing: "V4 - Finalizing"
        }
    }
}

struct InspirationIdea: Identifiable, Equatable {
    let id: UUID
    let slug: String
    let title: String
    let detailTitle: String
    let tagline: String
    let category: String
    let targetMarket: String
    let keyUSP: String
    let summary: String
    let longDescription: String
    let dateText: String
    let statText: String
    let imageName: String
    let stage: IdeaStage

    init(
        id: UUID = UUID(),
        slug: String,
        title: String,
        detailTitle: String? = nil,
        tagline: String = "Active Concept",
        category: String,
        targetMarket: String = "",
        keyUSP: String = "",
        summary: String,
        longDescription: String? = nil,
        dateText: String,
        statText: String,
        imageName: String,
        stage: IdeaStage
    ) {
        self.id = id
        self.slug = slug
        self.title = title
        self.detailTitle = detailTitle ?? title
        self.tagline = tagline
        self.category = category
        self.targetMarket = targetMarket
        self.keyUSP = keyUSP
        self.summary = summary
        self.longDescription = longDescription ?? summary
        self.dateText = dateText
        self.statText = statText
        self.imageName = imageName
        self.stage = stage
    }
}

extension InspirationIdea {
    static let sampleIdeas: [InspirationIdea] = [
        InspirationIdea(
            slug: "eco-friendly-cafe",
            title: "Eco-friendly Cafe",
            detailTitle: "Eco-friendly Cafe Idea",
            category: "Sustainable",
            targetMarket: "Urban Professionals",
            keyUSP: "Zero-Waste Operations",
            summary: "A zero-waste sanctuary using modular mycelium furniture and hydroponic herb walls integrated into the seating areas.",
            longDescription: "A neighborhood hub focused on circular economy principles, featuring compostable packaging, locally sourced organic ingredients, and a “Bring Your Own” discount program to eliminate single-use plastics.",
            dateText: "Oct 12",
            statText: "51",
            imageName: "EcoFriendlyCafe",
            stage: .refining
        ),
        InspirationIdea(
            slug: "vr-travel-app",
            title: "VR Travel App",
            category: "Immersive",
            summary: "Hyper-realistic historical tourism allowing users to witness the construction of the Great Pyramids or walk through ancient Rome.",
            dateText: "Oct 09",
            statText: "28",
            imageName: "VRTravelApp",
            stage: .ideation
        ),
        InspirationIdea(
            slug: "ai-design-partner",
            title: "AI Design Partner",
            category: "AI + Design",
            summary: "A collaborative workspace where AI suggests layout variations in real time based on emotional resonance and accessibility rules.",
            dateText: "Sep 28",
            statText: "52",
            imageName: "AIDesignPartner",
            stage: .finalizing
        ),
        InspirationIdea(
            slug: "urban-oasis-map",
            title: "Urban Oasis Map",
            category: "Wellness",
            summary: "Community-driven mapping of quiet zones and secret rooftop gardens in metropolitan areas to help reduce urban stress.",
            dateText: "Sep 15",
            statText: "09",
            imageName: "UrbanOasisMap",
            stage: .refining
        ),
        InspirationIdea(
            slug: "analog-os",
            title: "Analog OS",
            category: "Retro Tech",
            summary: "A desktop operating system skin that mimics the tactile feel of 1970s laboratory equipment with knobs, dials, and paper readouts.",
            dateText: "Aug 30",
            statText: "104",
            imageName: "AnalogOS",
            stage: .ideation
        )
    ]

    static let featuredIdea = InspirationIdea(
        id: sampleIdeas[0].id,
        slug: sampleIdeas[0].slug,
        title: "Eco-friendly Cafe Idea",
        detailTitle: "Eco-friendly Cafe Idea",
        category: sampleIdeas[0].category,
        targetMarket: sampleIdeas[0].targetMarket,
        keyUSP: sampleIdeas[0].keyUSP,
        summary: sampleIdeas[0].summary,
        longDescription: sampleIdeas[0].longDescription,
        dateText: sampleIdeas[0].dateText,
        statText: sampleIdeas[0].statText,
        imageName: sampleIdeas[0].imageName,
        stage: sampleIdeas[0].stage
    )
}
