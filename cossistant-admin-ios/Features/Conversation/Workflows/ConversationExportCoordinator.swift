import Foundation
import CossistantAdmin

@MainActor
final class ConversationExportCoordinator {
  private let backendClient: () throws -> CossistantAdminClient
  private let canUseOpenAI: Bool
  private let openAIAPIKey: String
  private let workspaceName: String?
  private let selectedConversation: () -> DashboardConversation?
  private let selectedVisitor: () -> DashboardVisitor?
  private let selectedConversationID: () -> DashboardConversation.ID?
  private let website: () -> DashboardWebsite?

  init(
    backendClient: @escaping () throws -> CossistantAdminClient,
    canUseOpenAI: Bool,
    openAIAPIKey: String,
    workspaceName: String?,
    selectedConversation: @escaping () -> DashboardConversation?,
    selectedVisitor: @escaping () -> DashboardVisitor?,
    selectedConversationID: @escaping () -> DashboardConversation.ID?,
    website: @escaping () -> DashboardWebsite?
  ) {
    self.backendClient = backendClient
    self.canUseOpenAI = canUseOpenAI
    self.openAIAPIKey = openAIAPIKey
    self.workspaceName = workspaceName
    self.selectedConversation = selectedConversation
    self.selectedVisitor = selectedVisitor
    self.selectedConversationID = selectedConversationID
    self.website = website
  }

  func generateReplyDraft(from draft: String) async throws -> String? {
    let trimmedDraft = draft.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmedDraft.isEmpty else { return nil }
    guard canUseOpenAI else {
      throw ConversationAssistantError.server(
        message: "Add an OpenAI API key in settings to draft translated replies."
      )
    }

    let transcript = try await buildSelectedConversationMessagesExport()
    let client = OpenAIReplyDraftClient(apiKey: openAIAPIKey)
    return try await client.generateDraft(
      transcript: transcript,
      operatorDraft: trimmedDraft,
      conversationTitle: selectedConversation()?.displayTitle,
      websiteName: workspaceName
    )
  }

  func generateReplyFromFAQ(
    using faq: DashboardKnowledge
  ) async throws -> String {
    guard canUseOpenAI else {
      throw ConversationAssistantError.server(
        message: "Add an OpenAI API key in settings to generate FAQ-based replies."
      )
    }

    let transcript = try await buildSelectedConversationMessagesExport()
    let client = OpenAIReplyDraftClient(apiKey: openAIAPIKey)
    return try await client.generateFAQReply(
      transcript: transcript,
      faq: faq,
      conversationTitle: selectedConversation()?.displayTitle,
      websiteName: workspaceName,
      visitorLanguage: selectedConversation()?.visitorLanguage ?? selectedConversationDetailLanguage,
      visitorTitleLanguage: selectedConversation()?.visitorTitleLanguage
    )
  }

  func buildSelectedConversationMessagesExport() async throws -> String {
    let transcript = try await fetchSelectedConversationTranscript()
    return try encodeConversationTranscript(transcript)
  }

  func encodeConversationTranscript(
    _ transcript: ConversationMachineTranscript
  ) throws -> String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    let data = try encoder.encode(transcript)
    guard let string = String(data: data, encoding: .utf8) else {
      throw ConversationAssistantError.invalidTranscriptEncoding
    }

    return string
  }

  func fetchSelectedConversationTranscript(
    maxPages: Int = 20
  ) async throws -> ConversationMachineTranscript {
    guard let conversation = selectedConversation() else {
      throw ConversationAssistantError.noConversationSelected
    }

    let items = try await fetchSelectedConversationMessageItems(maxPages: maxPages)
    let messages = items.compactMap { item -> ConversationMachineTranscript.Message? in
      let text = item.renderedText?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      let attachments = attachmentLabels(for: item)

      guard !text.isEmpty || !attachments.isEmpty else {
        return nil
      }

      let sender = senderDisplay(for: transcriptSender(for: item), conversation: conversation)

      return ConversationMachineTranscript.Message(
        id: item.id,
        createdAt: item.createdAt,
        role: sender.kind.rawValue,
        sender: sender.name,
        visibility: item.visibility.rawValue,
        text: item.renderedText ?? "",
        attachments: attachments
      )
    }

    guard !messages.isEmpty else {
      throw ConversationAssistantError.noConversationMessages
    }

    return ConversationMachineTranscript(
      conversationId: conversation.id,
      title: conversation.displayTitle,
      website: workspaceName,
      exportedAt: ISO8601DateFormatter.internetDateTime.string(from: .now),
      messages: messages
    )
  }

  private func fetchSelectedConversationMessageItems(
    maxPages: Int
  ) async throws -> [DashboardTimelineItem] {
    try await fetchSelectedConversationTimelineItems(maxPages: maxPages)
      .filter { $0.type == .message && $0.deletedAt == nil }
  }

  private func fetchSelectedConversationTimelineItems(
    maxPages: Int
  ) async throws -> [DashboardTimelineItem] {
    guard let conversationID = selectedConversationID() else {
      return []
    }

    var collectedItems: [DashboardTimelineItem] = []
    var seenIDs = Set<String>()
    var cursor: String?
    var pageCount = 0
    let client = try backendClient()

    repeat {
      let page = try await client.conversations.fetchTimeline(
        conversationID: conversationID,
        limit: 100,
        cursor: cursor
      )

      for item in page.items {
        if seenIDs.insert(item.id).inserted {
          collectedItems.append(item)
        }
      }

      cursor = page.nextCursor
      pageCount += 1
    } while cursor != nil && pageCount < maxPages

    return collectedItems.sorted {
      ($0.createdAtDate ?? .distantPast) < ($1.createdAtDate ?? .distantPast)
    }
  }

  private func transcriptSender(
    for item: DashboardTimelineItem
  ) -> DashboardConversationTimelineSender {
    DashboardConversationTimelinePresentation.sender(for: item)
  }

  private func attachmentLabels(for item: DashboardTimelineItem) -> [String] {
    var labels: [String] = []
    labels.append(contentsOf: item.imageParts.compactMap {
      $0.filename?.nilIfEmpty ?? $0.url.nilIfEmpty ?? "image"
    })
    labels.append(contentsOf: item.fileParts.compactMap {
      $0.filename?.nilIfEmpty ?? $0.url.nilIfEmpty ?? "file"
    })
    return labels
  }

  private func senderDisplay(
    for sender: DashboardConversationTimelineSender,
    conversation: DashboardConversation
  ) -> (name: String, kind: DashboardConversationTimelineSenderKind) {
    switch sender.kind {
    case .visitor:
      let name = selectedVisitor()?.contact?.displayName
        ?? conversation.visitorDisplayName
      return (name, .visitor)
    case .human:
      let name = website()?.availableHumanAgents.first(where: { $0.id == sender.id })?.displayName
        ?? "Team"
      return (name, .human)
    case .ai:
      let name = website()?.availableAIAgents.first(where: { $0.id == sender.id })?.displayName
        ?? "AI"
      return (name, .ai)
    case .system:
      return ("System", .system)
    }
  }

  private var selectedConversationDetailLanguage: String? {
    selectedConversation()?.visitorLanguage
  }
}

private extension String {
  var nilIfEmpty: String? {
    let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty ? nil : trimmed
  }
}
