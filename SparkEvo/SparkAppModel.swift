//
//  SparkAppModel.swift
//  SparkEvo
//

import Foundation
import Observation
import Supabase

enum MindMapPromptIntent: Equatable {
    case map
    case editNode
    case addChild
    case deleteNode

    static func resolve(
        prompt: String,
        hasSelectedNode: Bool,
        isRootNodeSelected: Bool
    ) -> MindMapPromptIntent {
        guard hasSelectedNode else { return .map }

        let normalized = prompt
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        let deleteKeywords = [
            "delete", "remove", "drop", "erase",
            "删除", "移除", "删掉", "清掉", "去掉"
        ]
        if isRootNodeSelected == false, deleteKeywords.contains(where: normalized.contains) {
            return .deleteNode
        }

        let addChildKeywords = [
            "add child", "add a child", "add branch", "new child", "new branch",
            "子节点", "加一个子节点", "新增子节点", "分支", "加一个分支", "新增分支"
        ]
        if addChildKeywords.contains(where: normalized.contains) {
            return .addChild
        }

        return .editNode
    }
}

enum AuthenticationState: Equatable {
    case loading
    case signedOut
    case awaitingCode(email: String)
    case signedIn(email: String?)

    var isSignedIn: Bool {
        if case .signedIn = self {
            return true
        }
        return false
    }
}

@Observable
@MainActor
final class SparkAppModel {
    var generatedMaps: [MindMapDocument] = []
    var activeMap: MindMapDocument?
    var sparkDraft: String = ""
    var isGeneratingMap = false
    var isMutatingMap = false
    var isLoadingMaps = false
    var errorMessage: String?
    var selectedNodeID: UUID?

    var authState: AuthenticationState = .loading
    var authEmail: String = ""
    var authCode: String = ""
    var isAuthenticating = false

    private let service: MindMapServicing
    private let supabase: SupabaseClient

    init(
        service: MindMapServicing? = nil,
        supabase: SupabaseClient? = nil
    ) {
        self.service = service ?? SupabaseMindMapService()
        self.supabase = supabase ?? SupabaseClientProvider.shared
    }

    var recentMaps: [MindMapDocument] {
        generatedMaps.sorted(by: { $0.updatedAt > $1.updatedAt })
    }

    var selectedNode: MindMapNode? {
        guard let activeMap, let selectedNodeID else { return nil }
        return activeMap.node(id: selectedNodeID)
    }

    static func emailOTPVerificationTypes(for state: AuthenticationState) -> [EmailOTPType] {
        switch state {
        case .awaitingCode:
            return [.email, .signup]
        default:
            return [.email]
        }
    }

    func restoreSession() async {
        if authState != .loading { return }
        isAuthenticating = true
        defer { isAuthenticating = false }

        if let session = try? await supabase.auth.session {
            authState = .signedIn(email: session.user.email)
            await loadMaps()
        } else {
            authState = .signedOut
        }
    }

    func sendEmailOTP() async {
        let email = authEmail.trimmingCharacters(in: .whitespacesAndNewlines)
        guard email.isEmpty == false else {
            errorMessage = "Enter your email address first."
            return
        }

        isAuthenticating = true
        errorMessage = nil

        do {
            try await supabase.auth.signInWithOTP(email: email, shouldCreateUser: true)
            authState = .awaitingCode(email: email)
        } catch {
            errorMessage = error.localizedDescription
        }

        isAuthenticating = false
    }

    func verifyEmailOTP() async {
        let email = authEmail.trimmingCharacters(in: .whitespacesAndNewlines)
        let code = authCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard email.isEmpty == false, code.isEmpty == false else {
            errorMessage = "Enter the email and 6-digit code."
            return
        }

        isAuthenticating = true
        errorMessage = nil

        do {
            let verificationTypes = Self.emailOTPVerificationTypes(for: authState)
            var lastError: Error?

            for type in verificationTypes {
                do {
                    try await supabase.auth.verifyOTP(email: email, token: code, type: type)
                    lastError = nil
                    break
                } catch {
                    lastError = error
                }
            }

            if let lastError {
                throw lastError
            }

            authCode = ""
            let session = try? await supabase.auth.session
            authState = .signedIn(email: session?.user.email ?? email)
            await loadMaps()
        } catch {
            errorMessage = error.localizedDescription
        }

        isAuthenticating = false
    }

    func signOut() async {
        do {
            try await supabase.auth.signOut()
        } catch {
            errorMessage = error.localizedDescription
        }

        generatedMaps = []
        activeMap = nil
        selectedNodeID = nil
        authState = .signedOut
    }

    func loadMaps() async {
        guard authState.isSignedIn else { return }
        isLoadingMaps = true
        errorMessage = nil

        do {
            generatedMaps = try await service.bootstrapMaps()
        } catch {
            errorMessage = error.localizedDescription
        }

        isLoadingMaps = false
    }

    func openMap(_ map: MindMapDocument) {
        activeMap = map
        selectedNodeID = nil
        errorMessage = nil
    }

    func closeMap() {
        activeMap = nil
        selectedNodeID = nil
        errorMessage = nil
    }

    func createMindMapFromDraft() async {
        let prompt = sparkDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard prompt.isEmpty == false else {
            errorMessage = "Please describe today’s spark first."
            return
        }

        isGeneratingMap = true
        errorMessage = nil

        do {
            let map = try await service.generateMindMap(from: prompt)
            sparkDraft = ""
            store(map)
            activeMap = nil
            selectedNodeID = nil
        } catch {
            errorMessage = error.localizedDescription
        }

        isGeneratingMap = false
    }

    func selectNode(_ nodeID: UUID?) {
        selectedNodeID = nodeID
    }

    func sendMapPrompt(_ prompt: String) async {
        guard let activeMap else { return }
        let trimmedPrompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedPrompt.isEmpty == false else { return }

        isMutatingMap = true
        errorMessage = nil

        do {
            let result = try await service.chatWithMap(activeMap, prompt: trimmedPrompt)
            store(result.document)
            self.activeMap = result.document
        } catch {
            errorMessage = error.localizedDescription
        }

        isMutatingMap = false
    }

    func submitMindMapPrompt(_ prompt: String) async {
        guard let activeMap else { return }

        let trimmedPrompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedPrompt.isEmpty == false else { return }

        if let selectedNode {
            switch MindMapPromptIntent.resolve(
                prompt: trimmedPrompt,
                hasSelectedNode: true,
                isRootNodeSelected: selectedNode.id == activeMap.rootNodeID
            ) {
            case .map:
                await sendMapPrompt(trimmedPrompt)
            case .editNode:
                await sendNodePrompt(trimmedPrompt)
            case .addChild:
                await addChildNode(prompt: trimmedPrompt)
            case .deleteNode:
                await deleteSelectedNode(prompt: trimmedPrompt)
            }
        } else {
            await sendMapPrompt(trimmedPrompt)
        }
    }

    func sendNodePrompt(_ prompt: String) async {
        guard let activeMap, let nodeID = selectedNodeID else { return }
        let trimmedPrompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedPrompt.isEmpty == false else { return }

        isMutatingMap = true
        errorMessage = nil

        do {
            let result = try await service.chatWithNode(activeMap, nodeID: nodeID, prompt: trimmedPrompt)
            store(result.document)
            self.activeMap = result.document
        } catch {
            errorMessage = error.localizedDescription
        }

        isMutatingMap = false
    }

    func addChildNode(prompt: String) async {
        guard let activeMap, let parentID = selectedNodeID else { return }
        let trimmedPrompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedPrompt.isEmpty == false else { return }

        isMutatingMap = true
        errorMessage = nil

        do {
            let result = try await service.addChildNode(to: activeMap, parentID: parentID, prompt: trimmedPrompt)
            store(result.document)
            self.activeMap = result.document
        } catch {
            errorMessage = error.localizedDescription
        }

        isMutatingMap = false
    }

    func deleteSelectedNode() {
        Task {
            await deleteSelectedNode(prompt: "Delete the selected node.")
        }
    }

    func deleteSelectedNode(prompt: String) async {
        guard let activeMap, let nodeID = selectedNodeID, nodeID != activeMap.rootNodeID else { return }

        let trimmedPrompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedPrompt.isEmpty == false else { return }

        isMutatingMap = true
        errorMessage = nil

        do {
            let result = try await service.deleteNode(from: activeMap, nodeID: nodeID, prompt: trimmedPrompt)
            selectedNodeID = nil
            store(result.document)
            self.activeMap = result.document
        } catch {
            errorMessage = error.localizedDescription
        }

        isMutatingMap = false
    }

    private func store(_ map: MindMapDocument) {
        if let index = generatedMaps.firstIndex(where: { $0.id == map.id }) {
            generatedMaps[index] = map
        } else {
            generatedMaps.append(map)
        }
    }
}
