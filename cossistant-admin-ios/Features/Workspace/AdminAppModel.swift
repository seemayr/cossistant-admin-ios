import Foundation
import Observation
import SwiftUI
import UniformTypeIdentifiers
#if canImport(UIKit)
import UIKit
#endif
import CossistantAdmin

enum InboxScope: String, CaseIterable, Identifiable, Hashable {
  case all
  case unseen
  case open
  case humanIntervention
  case clarification
  case resolved
  case spam

  var id: String { rawValue }

  var title: String {
    switch self {
    case .all:
      "All"
    case .unseen:
      "Unseen"
    case .open:
      "Open"
    case .humanIntervention:
      "Human"
    case .clarification:
      "Clarification"
    case .resolved:
      "Resolved"
    case .spam:
      "Spam"
    }
  }
}

enum AppSidebarDestination: Hashable, Identifiable {
  case inbox(InboxScope)
  case contacts

  var id: String {
    switch self {
    case .inbox(let scope):
      "inbox-\(scope.rawValue)"
    case .contacts:
      "contacts"
    }
  }

  var title: String {
    switch self {
    case .inbox(let scope):
      scope.title
    case .contacts:
      "Contacts"
    }
  }
}

enum InboxSortMode: String, CaseIterable, Identifiable {
  case latestActivity
  case priority
  case sentiment
  case createdAt

  var id: String { rawValue }

  var title: String {
    switch self {
    case .latestActivity:
      "Latest Activity"
    case .priority:
      "Priority"
    case .sentiment:
      "Sentiment"
    case .createdAt:
      "Created"
    }
  }
}

enum InboxPriorityFilter: String, CaseIterable, Identifiable {
  case all
  case low
  case normal
  case high
  case urgent

  var id: String { rawValue }

  var title: String {
    switch self {
    case .all:
      "Any Priority"
    case .low:
      "Low"
    case .normal:
      "Normal"
    case .high:
      "High"
    case .urgent:
      "Urgent"
    }
  }

  func includes(_ priority: DashboardConversation.Priority) -> Bool {
    switch self {
    case .all:
      true
    case .low:
      priority == .low
    case .normal:
      priority == .normal
    case .high:
      priority == .high
    case .urgent:
      priority == .urgent
    }
  }
}

enum InboxSentimentFilter: String, CaseIterable, Identifiable {
  case all
  case positive
  case neutral
  case negative
  case unknown

  var id: String { rawValue }

  var title: String {
    switch self {
    case .all:
      "Any Sentiment"
    case .positive:
      "Positive"
    case .neutral:
      "Neutral"
    case .negative:
      "Negative"
    case .unknown:
      "Unknown"
    }
  }

  func includes(_ sentiment: DashboardConversationSentiment) -> Bool {
    switch self {
    case .all:
      true
    case .positive:
      sentiment == .positive
    case .neutral:
      sentiment == .neutral
    case .negative:
      sentiment == .negative
    case .unknown:
      sentiment == .unknown
    }
  }
}

enum InboxMetadataFilterKey: String, CaseIterable, Identifiable, Sendable {
  case source
  case category

  var id: String { rawValue }

  var title: String {
    rawValue.capitalized
  }
}

struct InboxMetadataFilterOption: Identifiable, Hashable, Sendable {
  let key: InboxMetadataFilterKey
  let value: JSONValue

  var id: String {
    "\(key.rawValue):\(value.dashboardPrettyPrintedJSONString ?? value.dashboardDisplayText)"
  }

  var title: String {
    value.dashboardDisplayText
  }
}

struct InboxMetadataFilterSection: Identifiable, Hashable, Sendable {
  let key: InboxMetadataFilterKey
  let options: [InboxMetadataFilterOption]

  var id: String { key.rawValue }
  var title: String { key.title }
}

enum ContactSortField: String, CaseIterable, Identifiable {
  case updatedAt
  case createdAt
  case name
  case email
  case visitorCount
  case lastSeenAt

  var id: String { rawValue }

  var dashboardValue: DashboardContactSortBy {
    switch self {
    case .updatedAt:
      .updatedAt
    case .createdAt:
      .createdAt
    case .name:
      .name
    case .email:
      .email
    case .visitorCount:
      .visitorCount
    case .lastSeenAt:
      .lastSeenAt
    }
  }

  var title: String {
    dashboardValue.label
  }
}

enum ContactSortDirection: String, CaseIterable, Identifiable {
  case descending
  case ascending

  var id: String { rawValue }

  var dashboardValue: DashboardSortOrder {
    switch self {
    case .descending:
      .desc
    case .ascending:
      .asc
    }
  }

  var title: String {
    switch self {
    case .descending:
      "Descending"
    case .ascending:
      "Ascending"
    }
  }
}

struct ProfileEditorDraft: Identifiable, Equatable {
  let id = UUID()
  var profileID: String
  var name: String
  var apiBaseURLString: String
  var privateAPIKey: String

  static func new() -> ProfileEditorDraft {
    ProfileEditorDraft(
      profileID: UUID().uuidString,
      name: "",
      apiBaseURLString: DashboardConfiguration.production.apiBaseURLString,
      privateAPIKey: ""
    )
  }

  static func edit(profile: DashboardProfile, privateAPIKey: String) -> ProfileEditorDraft {
    ProfileEditorDraft(
      profileID: profile.id,
      name: profile.name,
      apiBaseURLString: profile.apiBaseURLString,
      privateAPIKey: privateAPIKey
    )
  }

  var profile: DashboardProfile {
    DashboardProfile(
      id: profileID,
      name: name,
      apiBaseURLString: apiBaseURLString
    )
  }
}

@Observable @MainActor
final class AdminAppModel {
  private static let inboxPageSize = 100
  private static let maxInitialInboxPages = 3

  private let configurationStore: AppConfigurationStore
  private var realtimeClient: CossistantRealtimeClient?
  private var typingStateByConversationID: [String: Bool] = [:]

  var appSettings: DashboardAppSettings
  var globalServiceSettings: GlobalServiceSettings
  var profiles: [DashboardProfile] = []
  var activeProfileID: DashboardProfile.ID?
  var profileEditorDraft: ProfileEditorDraft?
  var isShowingSettings = false

  var selectedSidebarItem: AppSidebarDestination?
  var selectedConversationID: DashboardConversation.ID?
  var selectedContactID: DashboardContact.ID?

  var website: DashboardWebsite?
  var organization: DashboardOrganization?
  var currentActorUserID: String?

  var conversations: [DashboardConversation] = []
  var inboxNextCursor: String?
  var isLoadingInbox = false
  var isLoadingMoreConversations = false
  var inboxSearchText = ""
  var inboxSortMode: InboxSortMode = .latestActivity
  var inboxPriorityFilter: InboxPriorityFilter = .all
  var inboxSentimentFilter: InboxSentimentFilter = .all
  var inboxMetadataFilters: [InboxMetadataFilterKey: JSONValue] = [:]
  var hideSeenConversations = false
  var hideEmptyConversations = true

  var selectedConversationDetail: DashboardConversationDetail?
  var selectedConversationVisitor: DashboardVisitor?
  var selectedConversationSeenData: [DashboardConversationSeen] = []
  var selectedConversationTimeline: [DashboardTimelineItem] = []
  var selectedConversationTimelineCursor: String?
  var isLoadingConversation = false
  var isLoadingMoreTimeline = false
  var selectedConversationLoadErrorMessage: String?
  var showTranslations = false
  var isTranslatingMessages = false
  var isGeneratingReplyDraft = false
  var translatedMessagesByID: [String: DashboardMessageTranslation] = [:]
  var translationErrorMessage: String?
  var replyDraftErrorMessage: String?

  var contacts: [DashboardContactListItem] = []
  var totalContactCount = 0
  var contactSearchText = ""
  var contactSortField: ContactSortField = .updatedAt
  var contactSortDirection: ContactSortDirection = .descending
  var contactVisitorStatus: DashboardContactVisitorStatus = .all
  var isLoadingContacts = false
  var selectedContact: DashboardContact?

  var realtimeConnectionState: DashboardRealtimeConnectionState = .disconnected
  var typingPayloadsByConversationID: [String: DashboardRealtimeConversationTypingPayload] = [:]
  var aiProcessingStateByConversationID: [String: DashboardRealtimeAIProcessingState] = [:]
  var showDeveloperLogs = false
  var isCopyingConversationExport = false

  var isBootstrapping = false
  var errorMessage: String?

  init(configurationStore: AppConfigurationStore? = nil) {
    let configurationStore = configurationStore ?? AppConfigurationStore()
    self.configurationStore = configurationStore
    self.appSettings = configurationStore.loadAppSettings()
    self.globalServiceSettings = (try? configurationStore.loadGlobalSettings()) ?? .empty
    reloadStoredProfiles()

    if activeProfileID == nil {
      activeProfileID = profiles.first?.id
    }

    if activeProfileID == nil {
      profileEditorDraft = .new()
    }
  }

  var hasProfiles: Bool {
    !profiles.isEmpty
  }

  var activeProfile: DashboardProfile? {
    guard let activeProfileID else { return nil }
    return profiles.first { $0.id == activeProfileID }
  }

  var canUseMessageTranslations: Bool {
    globalServiceSettings.hasGoogleCloudTranslateAPIKey
  }

  var canUseOpenAIReplyDrafts: Bool {
    globalServiceSettings.hasOpenAIAPIKey
  }

  var selectedInboxScope: InboxScope? {
    guard case .inbox(let scope) = selectedSidebarItem else {
      return nil
    }

    return scope
  }

  var currentTitle: String {
    switch selectedSidebarItem {
    case .inbox(let scope):
      return scope.title
    case .contacts:
      return "Contacts"
    case nil:
      return "cossistant Admin"
    }
  }

  var selectedConversation: DashboardConversation? {
    guard let selectedConversationID else { return nil }
    return conversations.first { $0.id == selectedConversationID }
  }

  var selectedConversationTypingPayload: DashboardRealtimeConversationTypingPayload? {
    guard let selectedConversationID else { return nil }
    return typingPayloadsByConversationID[selectedConversationID]
  }

  var selectedConversationAIState: DashboardRealtimeAIProcessingState? {
    guard let selectedConversationID else { return nil }
    return aiProcessingStateByConversationID[selectedConversationID]
  }

  var visibleConversations: [DashboardConversation] {
    conversations(in: selectedInboxScope ?? .all)
  }

  var availableInboxMetadataFilters: [InboxMetadataFilterSection] {
    InboxMetadataFilterKey.allCases.compactMap { key in
      let options = conversations
        .compactMap { $0.metadata?[key.rawValue] }
        .reduce(into: Set<JSONValue>()) { result, value in
          result.insert(value)
        }
        .sorted {
          $0.dashboardDisplayText.localizedCaseInsensitiveCompare($1.dashboardDisplayText) == .orderedAscending
        }
        .map { InboxMetadataFilterOption(key: key, value: $0) }

      guard !options.isEmpty else { return nil }
      return InboxMetadataFilterSection(key: key, options: options)
    }
  }

  var hasActiveInboxFilters: Bool {
    inboxPriorityFilter != .all
      || inboxSentimentFilter != .all
      || !inboxMetadataFilters.isEmpty
      || hideSeenConversations
      || hideEmptyConversations == false
  }

  var inboxFilterSummary: String {
    let values = [
      inboxPriorityFilter == .all ? nil : inboxPriorityFilter.title,
      inboxSentimentFilter == .all ? nil : inboxSentimentFilter.title,
      metadataFilterSummary,
      hideSeenConversations ? "Hide Seen" : nil,
      hideEmptyConversations ? "Has Messages" : nil,
    ]
      .compactMap { $0 }

    if values.isEmpty {
      return "All"
    }

    return values.joined(separator: " • ")
  }

  var connectionStateSummary: String {
    switch realtimeConnectionState {
    case .connected:
      "Realtime connected"
    case .connecting:
      "Connecting realtime"
    case .disconnected:
      "Realtime offline"
    case .failed:
      "Realtime error"
    }
  }

  var connectionStateSymbol: String {
    switch realtimeConnectionState {
    case .connected:
      "bolt.horizontal.circle.fill"
    case .connecting:
      "bolt.horizontal.circle"
    case .disconnected:
      "clock.arrow.trianglehead.counterclockwise.rotate.90"
    case .failed:
      "exclamationmark.triangle.fill"
    }
  }

  var connectionStateTint: Color {
    switch realtimeConnectionState {
    case .connected:
      .green
    case .connecting:
      .blue
    case .disconnected:
      .secondary
    case .failed:
      .orange
    }
  }

  func bootstrapIfNeeded() async {
    guard website == nil, !isBootstrapping else { return }
    await connectActiveProfile(force: false)
  }

  func selectSidebarDestination(_ destination: AppSidebarDestination) {
    guard selectedSidebarItem != destination else { return }

    selectedSidebarItem = destination

    switch destination {
    case .inbox:
      selectedConversationID = nil
      clearSelectedConversation()
    case .contacts:
      break
    }
  }

  func selectConversation(_ id: DashboardConversation.ID) {
    guard selectedConversationID != id else { return }
    clearConversationAssistantState()
    selectedConversationID = id
  }

  func selectContact(_ id: DashboardContact.ID) {
    guard selectedContactID != id else { return }
    selectedContactID = id
  }

  func handleSidebarSelectionChange() async {
    switch selectedSidebarItem {
    case .contacts:
      await refreshContacts()
    case .inbox(let scope):
      if let selectedConversation,
         !includes(selectedConversation, in: scope) {
        selectedConversationID = nil
        clearSelectedConversation()
      }

      if conversations.isEmpty {
        await refreshInbox()
      }
    case nil:
      break
    }
  }

  func openNewProfileEditor() {
    profileEditorDraft = .new()
  }

  func openProfileEditor(_ profile: DashboardProfile) {
    do {
      let privateAPIKey = try configurationStore.loadAPIKey(profileID: profile.id) ?? ""
      profileEditorDraft = .edit(profile: profile, privateAPIKey: privateAPIKey)
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func saveProfile(_ draft: ProfileEditorDraft) {
    do {
      try configurationStore.save(profile: draft.profile, privateAPIKey: draft.privateAPIKey)
      reloadStoredProfiles()
      activeProfileID = draft.profileID
      configurationStore.setActiveProfileID(draft.profileID)
      profileEditorDraft = nil
      Task {
        await connectActiveProfile(force: true)
      }
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func deleteProfile(_ profile: DashboardProfile) {
    do {
      try configurationStore.deleteProfile(id: profile.id)
      reloadStoredProfiles()

      if activeProfileID == profile.id {
        activeProfileID = configurationStore.activeProfileID() ?? profiles.first?.id
        selectedConversationID = nil
        selectedContactID = nil
        selectedSidebarItem = nil
        resetWorkspace()
        Task {
          await connectActiveProfile(force: true)
        }
      }
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func setActiveProfile(_ id: DashboardProfile.ID) {
    guard activeProfileID != id else { return }
    activeProfileID = id
    configurationStore.setActiveProfileID(id)
    selectedConversationID = nil
    selectedContactID = nil
    selectedSidebarItem = nil
    resetWorkspace()

    Task {
      await connectActiveProfile(force: true)
    }
  }

  func selectedMetadataValue(for key: InboxMetadataFilterKey) -> JSONValue? {
    inboxMetadataFilters[key]
  }

  func setInboxMetadataFilter(_ value: JSONValue?, for key: InboxMetadataFilterKey) {
    if let value {
      inboxMetadataFilters[key] = value
    } else {
      inboxMetadataFilters.removeValue(forKey: key)
    }
  }

  func clearInboxFilters() {
    inboxPriorityFilter = .all
    inboxSentimentFilter = .all
    inboxMetadataFilters = [:]
    hideSeenConversations = false
    hideEmptyConversations = true
  }

  func updateAppSettings(_ update: (inout DashboardAppSettings) -> Void) {
    update(&appSettings)
    configurationStore.saveAppSettings(appSettings)
  }

  func saveGlobalServiceSettings(_ settings: GlobalServiceSettings) {
    do {
      try configurationStore.saveGlobalSettings(settings)
      globalServiceSettings = settings

      if !settings.hasGoogleCloudTranslateAPIKey {
        showTranslations = false
        clearTranslatedMessages()
      } else if showTranslations {
        Task {
          await loadTranslationsForSelectedConversationIfNeeded(force: true)
        }
      }

      if !settings.hasOpenAIAPIKey {
        replyDraftErrorMessage = nil
        isGeneratingReplyDraft = false
      }
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func connectActiveProfile(force: Bool) async {
    guard let activeProfileID else { return }
    guard force || website == nil else { return }

    isBootstrapping = true
    errorMessage = nil

    await disconnectRealtime()

    do {
      guard let configuration = try configurationStore.loadConfiguration(profileID: activeProfileID) else {
        throw StoreConfigurationError.notConfigured
      }

      let client = CossistantAdminClient(configuration: configuration)
      let workspace = try await client.bootstrap.fetchWorkspace(limit: 100)

      website = workspace.website
      organization = workspace.organization
      conversations = workspace.inbox.items
      inboxNextCursor = workspace.inbox.nextCursor
      try await prefetchInitialInboxPages(using: client, initialPage: workspace.inbox)
      isBootstrapping = false

      await connectRealtime(using: client)
    } catch {
      errorMessage = error.localizedDescription
      isBootstrapping = false
    }
  }

  func refreshCurrentRoute() async {
    switch selectedSidebarItem {
    case .inbox:
      await refreshInbox()
    case .contacts:
      await refreshContacts()
    case nil:
      await connectActiveProfile(force: true)
    }
  }

  func refreshInbox() async {
    guard !isLoadingInbox else { return }

    isLoadingInbox = true
    defer { isLoadingInbox = false }

    do {
      let client = try backendClient()
      let page = try await client.conversations.fetchInbox(limit: Self.inboxPageSize, cursor: nil)
      conversations = page.items
      inboxNextCursor = page.nextCursor
      try await prefetchInitialInboxPages(using: client, initialPage: page)

      if let selectedConversationID,
         !conversations.contains(where: { $0.id == selectedConversationID }) {
        self.selectedConversationID = nil
        clearSelectedConversation()
      }
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func loadMoreConversationsIfNeeded(_ conversation: DashboardConversation) async {
    guard conversation.id == visibleConversations.last?.id else { return }
    await fetchMoreConversations()
  }

  func fetchMoreConversations() async {
    guard let inboxNextCursor, !isLoadingMoreConversations else { return }

    isLoadingMoreConversations = true
    defer { isLoadingMoreConversations = false }

    do {
      let client = try backendClient()
      let page = try await client.conversations.fetchInbox(limit: Self.inboxPageSize, cursor: inboxNextCursor)
      conversations.append(contentsOf: page.items.filter { newConversation in
        !conversations.contains(where: { $0.id == newConversation.id })
      })
      self.inboxNextCursor = page.nextCursor
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func loadSelectedConversation(force: Bool = false) async {
    guard let selectedConversationID else {
      clearSelectedConversation()
      return
    }

    guard force || selectedConversationDetail?.id != selectedConversationID else {
      return
    }

    isLoadingConversation = true
    selectedConversationLoadErrorMessage = nil
    defer { isLoadingConversation = false }

    do {
      let client = try backendClient()
      let detail = try await client.conversations.fetchConversation(id: selectedConversationID)
      async let seenData = client.conversations.fetchConversationSeenData(conversationID: selectedConversationID)
      async let timelinePage = client.conversations.fetchTimeline(conversationID: selectedConversationID, limit: 50)
      let visitor = try? await client.visitors.fetchVisitor(id: detail.visitorId)

      selectedConversationDetail = detail
      selectedConversationVisitor = visitor
      selectedConversationSeenData = try await seenData
      let page = try await timelinePage
      selectedConversationTimeline = page.items.sorted {
        ($0.createdAtDate ?? .distantPast) < ($1.createdAtDate ?? .distantPast)
      }
      selectedConversationTimelineCursor = page.nextCursor

      if showTranslations {
        await loadTranslationsForSelectedConversationIfNeeded(force: true)
      }

      if appSettings.autoMarkSeenOnOpen,
         let conversation = selectedConversation,
         conversation.hasUnreadActivity {
        await markSelectedConversationRead()
      }
    } catch {
      selectedConversationLoadErrorMessage = error.localizedDescription
      errorMessage = error.localizedDescription
    }
  }

  func loadMoreTimeline() async {
    guard let selectedConversationID,
          let selectedConversationTimelineCursor,
          !isLoadingMoreTimeline else {
      return
    }

    isLoadingMoreTimeline = true
    defer { isLoadingMoreTimeline = false }

    do {
      let client = try backendClient()
      let page = try await client.conversations.fetchTimeline(
        conversationID: selectedConversationID,
        limit: 50,
        cursor: selectedConversationTimelineCursor
      )
      selectedConversationTimeline = (selectedConversationTimeline + page.items)
        .uniqued(by: \.id)
        .sorted { ($0.createdAtDate ?? .distantPast) < ($1.createdAtDate ?? .distantPast) }
      self.selectedConversationTimelineCursor = page.nextCursor

      if showTranslations {
        await loadTranslationsForSelectedConversationIfNeeded()
      }
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func setShowMessageTranslations(_ isEnabled: Bool) async {
    showTranslations = isEnabled

    guard isEnabled else {
      clearTranslatedMessages()
      return
    }

    await loadTranslationsForSelectedConversationIfNeeded(force: true)
  }

  func loadTranslationsForSelectedConversationIfNeeded(
    force: Bool = false
  ) async {
    guard showTranslations else { return }
    guard canUseMessageTranslations else {
      translationErrorMessage = "Add a Google Cloud Translate API key in settings to use translations."
      return
    }

    let messages = selectedConversationTimeline
      .filter { $0.type == .message }
      .filter { $0.deletedAt == nil }
      .filter { ($0.renderedText?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) == false }

    let untranslated = messages.filter { force || translatedMessagesByID[$0.id] == nil }
    guard !untranslated.isEmpty else { return }

    isTranslatingMessages = true
    translationErrorMessage = nil
    defer { isTranslatingMessages = false }

    do {
      let client = GoogleCloudTranslateClient(
        apiKey: globalServiceSettings.trimmedGoogleCloudTranslateAPIKey
      )
      let translations = try await client.translate(
        texts: untranslated.compactMap(\.renderedText),
        targetLanguageCode: Self.preferredTranslationLanguageCode
      )

      for (item, translation) in zip(untranslated, translations) {
        translatedMessagesByID[item.id] = translation
      }
    } catch {
      translationErrorMessage = error.localizedDescription
    }
  }

  func generateReplyDraft(from draft: String) async -> String? {
    let trimmedDraft = draft.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmedDraft.isEmpty else { return nil }

    isGeneratingReplyDraft = true
    replyDraftErrorMessage = nil
    defer { isGeneratingReplyDraft = false }

    do {
      return try await makeConversationExportCoordinator().generateReplyDraft(from: trimmedDraft)
    } catch {
      replyDraftErrorMessage = error.localizedDescription
      return nil
    }
  }

  func refreshContacts() async {
    guard !isLoadingContacts else { return }

    isLoadingContacts = true
    defer { isLoadingContacts = false }

    do {
      let client = try backendClient()
      let response = try await client.contacts.listContacts(
        page: 1,
        limit: 50,
        search: contactSearchText.nilIfEmpty,
        sortBy: contactSortField.dashboardValue,
        sortOrder: contactSortDirection.dashboardValue,
        visitorStatus: contactVisitorStatus
      )
      contacts = response.items
      totalContactCount = response.totalCount

      if let selectedContactID,
         !contacts.contains(where: { $0.id == selectedContactID }) {
        self.selectedContactID = nil
        selectedContact = nil
      }
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func loadSelectedContact() async {
    guard let selectedContactID else {
      selectedContact = nil
      return
    }

    do {
      let client = try backendClient()
      selectedContact = try await client.contacts.fetchContact(id: selectedContactID)
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func sendMessage(
    text: String,
    visibility: DashboardTimelineItemVisibility,
    attachments: [DashboardComposerAttachment]
  ) async {
    guard let selectedConversationID else { return }

    let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmedText.isEmpty || !attachments.isEmpty else { return }

    do {
      let client = try backendClient()
      let senderUserID = website?.availableHumanAgents.first?.id
      let parts = try await buildMessageParts(text: trimmedText, attachments: attachments, using: client)

      _ = try await client.conversations.sendTimelineItem(
        DashboardSendTimelineItemRequest(
          conversationId: selectedConversationID,
          item: .message(
            trimmedText,
            visibility: visibility.rawValue,
            userID: senderUserID,
            parts: parts.isEmpty ? nil : parts
          )
        )
      )

      await setTypingStateForSelectedConversation(isTyping: false, preview: nil)
      await refreshInbox()
      await loadSelectedConversation(force: true)
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func markSelectedConversationRead() async {
    guard let selectedConversationID else { return }

    do {
      let client = try backendClient()
      let optimisticSeenAt = ISO8601DateFormatter.internetDateTime.string(from: .now)
      updateConversation(selectedConversationID) { $0.withLastSeenAt(optimisticSeenAt).withTeamLastSeenAt(optimisticSeenAt) }
      let mutation = try await client.conversations.markConversationRead(conversationID: selectedConversationID)
      applyConversationMutation(mutation)
      selectedConversationSeenData = try await client.conversations.fetchConversationSeenData(
        conversationID: selectedConversationID
      )
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func markSelectedConversationUnread() async {
    guard let selectedConversationID else { return }

    do {
      let client = try backendClient()
      updateConversation(selectedConversationID) { $0.withLastSeenAt(nil) }
      let mutation = try await client.conversations.markConversationUnread(conversationID: selectedConversationID)
      applyConversationMutation(mutation)
      selectedConversationSeenData = try await client.conversations.fetchConversationSeenData(
        conversationID: selectedConversationID
      )
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func resolveSelectedConversation() async {
    await performSelectedConversationMutation { client, conversationID in
      try await client.resolveConversation(conversationID: conversationID)
    }
  }

  func reopenSelectedConversation() async {
    await performSelectedConversationMutation { client, conversationID in
      try await client.reopenConversation(conversationID: conversationID)
    }
  }

  func archiveSelectedConversation() async {
    guard let selectedConversationID else { return }

    do {
      let client = try backendClient()
      let mutation = try await client.conversations.archiveConversation(conversationID: selectedConversationID)
      applyConversationMutation(mutation)
      conversations.removeAll { $0.id == selectedConversationID }
      self.selectedConversationID = nil
      clearSelectedConversation()
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func toggleSpamStateForSelectedConversation() async {
    guard let selectedConversation else { return }

    if selectedConversation.status == .spam {
      await performSelectedConversationMutation { client, conversationID in
        try await client.markConversationNotSpam(conversationID: conversationID)
      }
    } else {
      await performSelectedConversationMutation { client, conversationID in
        try await client.markConversationSpam(conversationID: conversationID)
      }
    }
  }

  func setTypingStateForSelectedConversation(isTyping: Bool, preview: String?) async {
    guard let selectedConversationID,
          let visitorID = selectedConversation?.visitorId ?? selectedConversationDetail?.visitorId else {
      return
    }

    if typingStateByConversationID[selectedConversationID] == isTyping {
      return
    }

    typingStateByConversationID[selectedConversationID] = isTyping

    do {
      let client = try backendClient()
      await realtimeClient?.send(
        .conversationTyping(
          conversationId: selectedConversationID,
          isTyping: isTyping,
          visitorPreview: preview
        )
      )
      _ = try await client.conversations.setConversationTyping(
        conversationID: selectedConversationID,
        payload: DashboardConversationTypingRequest(
          isTyping: isTyping,
          visitorPreview: preview,
          visitorId: visitorID
        )
      )
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func conversations(in scope: InboxScope) -> [DashboardConversation] {
    conversations
      .filter { conversation in
        includes(conversation, in: scope)
      }
      .filter { inboxPriorityFilter.includes($0.priority) }
      .filter { inboxSentimentFilter.includes($0.sentimentCategory) }
      .filter { conversationMatchesMetadataFilters($0) }
      .filter { !hideSeenConversations || $0.hasUnreadActivity }
      .filter { !hideEmptyConversations || $0.hasContent }
      .filter { conversationSearchText(for: $0).localizedCaseInsensitiveContains(inboxSearchText) || inboxSearchText.isEmpty }
      .sorted(by: inboxSortComparator)
  }

  func conversationCount(for scope: InboxScope) -> Int {
    conversations.filter { includes($0, in: scope) }.count
  }

  func copySelectedConversationMessages() {
    copySelectedConversation(includeDeveloperLogs: false)
  }

  func copySelectedConversationFullLog() {
    copySelectedConversation(includeDeveloperLogs: true)
  }

  private func connectRealtime(using client: CossistantAdminClient) async {
    guard let website else { return }

    do {
      realtimeConnectionState = .connecting
      let realtimeClient = try client.makeRealtimeClient(
        websiteID: website.id,
        organizationID: organization?.id,
        onConnectionStateChange: { [weak self] state in
          self?.realtimeConnectionState = state
        },
        onEvent: { [weak self] event in
          self?.handleRealtimeEvent(event)
        }
      )
      self.realtimeClient = realtimeClient
      await realtimeClient.connect()
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  private func disconnectRealtime() async {
    guard let realtimeClient else { return }
    await realtimeClient.disconnect()
    self.realtimeClient = nil
    realtimeConnectionState = .disconnected
  }

  private func backendClient() throws -> CossistantAdminClient {
    guard let activeProfileID,
          let configuration = try configurationStore.loadConfiguration(profileID: activeProfileID) else {
      throw StoreConfigurationError.notConfigured
    }

    return CossistantAdminClient(configuration: configuration)
  }

  private func reloadStoredProfiles() {
    do {
      profiles = try configurationStore.loadProfiles()
      activeProfileID = configurationStore.activeProfileID() ?? profiles.first?.id
    } catch {
      profiles = []
      activeProfileID = nil
      errorMessage = error.localizedDescription
    }
  }

  private func resetWorkspace() {
    website = nil
    organization = nil
    currentActorUserID = nil
    conversations = []
    inboxNextCursor = nil
    selectedConversationDetail = nil
    selectedConversationVisitor = nil
    selectedConversationSeenData = []
    selectedConversationTimeline = []
    selectedConversationTimelineCursor = nil
    contacts = []
    totalContactCount = 0
    selectedContact = nil
    typingPayloadsByConversationID = [:]
    aiProcessingStateByConversationID = [:]
    typingStateByConversationID = [:]
    showDeveloperLogs = false
    isCopyingConversationExport = false
    clearConversationAssistantState()
  }

  private func clearSelectedConversation() {
    selectedConversationDetail = nil
    selectedConversationVisitor = nil
    selectedConversationSeenData = []
    selectedConversationTimeline = []
    selectedConversationTimelineCursor = nil
    selectedConversationLoadErrorMessage = nil
    clearConversationAssistantState()
  }

  private func includes(_ conversation: DashboardConversation, in scope: InboxScope) -> Bool {
    switch scope {
    case .all:
      true
    case .unseen:
      conversation.hasUnreadActivity
    case .open:
      conversation.status == .open
    case .humanIntervention:
      conversation.needsHumanIntervention
    case .clarification:
      conversation.needsClarification
    case .resolved:
      conversation.status == .resolved
    case .spam:
      conversation.status == .spam
    }
  }

  private func conversationSearchText(for conversation: DashboardConversation) -> String {
    [
      conversation.displayTitle,
      conversation.previewText,
      conversation.visitorDisplayName,
      conversation.visitor.contact?.email,
      conversation.metadata?.dashboardSearchText,
    ]
      .compactMap { $0 }
      .joined(separator: " ")
  }

  private func conversationMatchesMetadataFilters(_ conversation: DashboardConversation) -> Bool {
    for (key, expectedValue) in inboxMetadataFilters {
      guard conversation.metadata?[key.rawValue] == expectedValue else {
        return false
      }
    }

    return true
  }

  private var metadataFilterSummary: String? {
    let values: [String] = availableInboxMetadataFilters.compactMap { section in
      guard let selectedValue = selectedMetadataValue(for: section.key) else {
        return nil
      }

      return "\(section.title): \(selectedValue.dashboardDisplayText)"
    }

    guard !values.isEmpty else { return nil }
    return values.joined(separator: " • ")
  }

  private var inboxSortComparator: (DashboardConversation, DashboardConversation) -> Bool {
    switch inboxSortMode {
    case .latestActivity:
      return { left, right in
        if left.latestActivityDate != right.latestActivityDate {
          return left.latestActivityDate > right.latestActivityDate
        }

        return (left.createdAtDate ?? .distantPast) > (right.createdAtDate ?? .distantPast)
      }
    case .priority:
      return { left, right in
        if left.priorityRank != right.priorityRank {
          return left.priorityRank > right.priorityRank
        }

        return left.latestActivityDate > right.latestActivityDate
      }
    case .sentiment:
      return { left, right in
        if left.sentimentSortRank != right.sentimentSortRank {
          return left.sentimentSortRank > right.sentimentSortRank
        }

        return left.latestActivityDate > right.latestActivityDate
      }
    case .createdAt:
      return { left, right in
        (left.createdAtDate ?? .distantPast) > (right.createdAtDate ?? .distantPast)
      }
    }
  }

  private func performSelectedConversationMutation(
    _ operation: (CossistantAdminClient.ConversationsAPI, DashboardConversation.ID) async throws -> DashboardConversationMutation
  ) async {
    guard let selectedConversationID else { return }

    do {
      let client = try backendClient()
      let mutation = try await operation(client.conversations, selectedConversationID)
      applyConversationMutation(mutation)
      await loadSelectedConversation(force: true)
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  private func applyConversationMutation(_ mutation: DashboardConversationMutation) {
    guard let index = conversations.firstIndex(where: { $0.id == mutation.id }) else {
      return
    }

    let existing = conversations[index]
    let updatedConversation = DashboardConversation(
      id: mutation.id,
      status: mutation.status,
      priority: mutation.priority,
      organizationId: mutation.organizationId,
      visitorId: mutation.visitorId,
      visitor: existing.visitor,
      websiteId: mutation.websiteId,
      metadata: mutation.metadata,
      channel: mutation.channel,
      title: mutation.title,
      sentiment: mutation.sentiment,
      sentimentConfidence: mutation.sentimentConfidence,
      visitorRating: mutation.visitorRating,
      createdAt: mutation.createdAt,
      updatedAt: mutation.updatedAt,
      deletedAt: mutation.deletedAt,
      lastMessageAt: mutation.lastMessageAt ?? existing.lastMessageAt,
      lastSeenAt: mutation.lastSeenAt,
      teamLastSeenAt: existing.teamLastSeenAt,
      escalatedAt: mutation.escalatedAt,
      escalationHandledAt: mutation.escalationHandledAt,
      aiPausedUntil: mutation.aiPausedUntil,
      lastMessageTimelineItem: existing.lastMessageTimelineItem,
      lastTimelineItem: existing.lastTimelineItem,
      activeClarification: existing.activeClarification,
      dashboardLocked: existing.dashboardLocked,
      dashboardLockReason: existing.dashboardLockReason
    )
    conversations[index] = updatedConversation
  }

  private func updateConversation(
    _ id: DashboardConversation.ID,
    transform: (DashboardConversation) -> DashboardConversation
  ) {
    guard let index = conversations.firstIndex(where: { $0.id == id }) else { return }
    conversations[index] = transform(conversations[index])
  }

  private func prefetchInitialInboxPages(
    using client: CossistantAdminClient,
    initialPage: DashboardConversationPage
  ) async throws {
    guard pageContainsActionableConversation(initialPage.items) else { return }

    var nextCursor = initialPage.nextCursor
    var totalLoadedPages = 1

    while let cursor = nextCursor, totalLoadedPages < Self.maxInitialInboxPages {
      let page = try await client.conversations.fetchInbox(limit: Self.inboxPageSize, cursor: cursor)
      let uniqueItems = page.items.filter { newConversation in
        !conversations.contains(where: { $0.id == newConversation.id })
      }
      conversations.append(contentsOf: uniqueItems)
      nextCursor = page.nextCursor
      inboxNextCursor = page.nextCursor
      totalLoadedPages += 1

      if !pageContainsActionableConversation(page.items) {
        break
      }
    }
  }

  private func pageContainsActionableConversation(_ conversations: [DashboardConversation]) -> Bool {
    conversations.contains(where: isActionablePrefetchConversation(_:))
  }

  private func isActionablePrefetchConversation(_ conversation: DashboardConversation) -> Bool {
    conversation.hasContent && (conversation.hasUnreadActivity || conversation.status == .open)
  }

  private func copySelectedConversation(includeDeveloperLogs: Bool) {
    guard !isCopyingConversationExport else { return }
    guard selectedConversation != nil else { return }

    isCopyingConversationExport = true
    defer { isCopyingConversationExport = false }

    let export = buildConversationExport(includeDeveloperLogs: includeDeveloperLogs)

#if canImport(UIKit)
    UIPasteboard.general.string = export
#endif
  }

  private func buildConversationExport(includeDeveloperLogs: Bool) -> String {
    guard let conversation = selectedConversation else {
      return ""
    }

    let header = [
      "Conversation: \(conversation.displayTitle)",
      "Visitor: \(conversation.visitorDisplayName)",
      "Status: \(conversation.status.label)",
      "Priority: \(conversation.priority.label)",
      "Created: \(conversation.createdAt)",
      "Last Activity: \(conversation.updatedAt)",
      "",
    ]

    let items = selectedConversationTimeline
      .sorted { ($0.createdAtDate ?? .distantPast) < ($1.createdAtDate ?? .distantPast) }
      .filter { includeDeveloperLogs || !isDeveloperLogItem($0) }

    let lines = items.map(conversationExportLine(for:))
    return (header + lines).joined(separator: "\n")
  }

  private func conversationExportLine(for item: DashboardTimelineItem) -> String {
    let timestamp = item.createdAtDate?.dashboardAbsoluteText ?? item.createdAt
    let sender: String

    if item.visitorId != nil {
      sender = selectedConversationVisitor?.contact?.displayName ?? selectedConversation?.visitorDisplayName ?? "Visitor"
    } else if item.userId != nil {
      sender = "Team"
    } else if item.aiAgentId != nil {
      sender = "AI"
    } else {
      sender = item.type == .tool ? "Tool" : "System"
    }

    let content: String
    switch timelineStyle(for: item) {
    case .message:
      content = item.renderedText.nilIfEmpty ?? item.previewText
    case .publicActivity:
      content = item.eventPreviewText ?? item.previewText
    case .developerLog:
      let title = item.toolDisplayName ?? "Tool"
      let summary = item.toolSummary ?? item.previewText
      content = "\(title): \(summary)"
    }

    return "[\(timestamp)] \(sender): \(content)"
  }

  private func timelineStyle(for item: DashboardTimelineItem) -> DashboardConversationTimelineStyle {
    switch item.type {
    case .message:
      .message
    case .tool:
      item.isCustomerFacingTool ? .publicActivity : .developerLog
    case .event, .identification:
      .publicActivity
    }
  }

  private func isDeveloperLogItem(_ item: DashboardTimelineItem) -> Bool {
    timelineStyle(for: item) == .developerLog
  }

  private func makeConversationExportCoordinator() -> ConversationExportCoordinator {
    ConversationExportCoordinator(
      backendClient: { [weak self] in
        guard let self else {
          throw StoreConfigurationError.notConfigured
        }

        return try self.backendClient()
      },
      canUseOpenAI: canUseOpenAIReplyDrafts,
      openAIAPIKey: globalServiceSettings.trimmedOpenAIAPIKey,
      workspaceName: website?.name,
      selectedConversation: { [weak self] in
        self?.selectedConversation
      },
      selectedVisitor: { [weak self] in
        self?.selectedConversationVisitor
      },
      selectedConversationID: { [weak self] in
        self?.selectedConversationID
      },
      website: { [weak self] in
        self?.website
      }
    )
  }

  private func clearConversationAssistantState() {
    clearTranslatedMessages()
    replyDraftErrorMessage = nil
    isGeneratingReplyDraft = false
  }

  private func clearTranslatedMessages() {
    translatedMessagesByID = [:]
    translationErrorMessage = nil
    isTranslatingMessages = false
  }

  private func buildMessageParts(
    text: String,
    attachments: [DashboardComposerAttachment],
    using client: CossistantAdminClient
  ) async throws -> [JSONValue] {
    guard let website,
          let organization,
          let selectedConversationID else {
      throw StoreConfigurationError.notConfigured
    }

    var parts: [JSONValue] = []

    if !text.isEmpty {
      parts.append(
        .object([
          "type": .string("text"),
          "text": .string(text),
        ])
      )
    }

    for attachment in attachments {
      let signedUpload = try await client.uploads.generateUploadURL(
        DashboardSignedUploadRequest(
          contentType: attachment.contentType,
          websiteId: website.id,
          scope: .conversation(
            organizationId: organization.id,
            websiteId: website.id,
            conversationId: selectedConversationID
          ),
          fileName: attachment.fileName,
          fileExtension: URL(fileURLWithPath: attachment.fileName).pathExtension.nilIfEmpty,
          useCdn: true
        )
      )

      try await client.uploads.upload(data: attachment.data, using: signedUpload)

      parts.append(
        .object([
          "type": .string(attachment.isImage ? "image" : "file"),
          "url": .string(signedUpload.publicURL.absoluteString),
          "mediaType": .string(attachment.contentType),
          "filename": .string(attachment.fileName),
          "size": .number(Double(attachment.fileSizeBytes)),
        ])
      )
    }

    return parts
  }

  private func handleRealtimeEvent(_ event: DashboardRealtimeEvent) {
    switch event {
    case .connectionEstablished(let payload):
      currentActorUserID = payload.userId
      realtimeConnectionState = .connected(connectionID: payload.connectionId)
    case .conversationSeen(let payload):
      handleConversationSeen(payload)
    case .conversationTyping(let payload):
      if payload.isTyping {
        typingPayloadsByConversationID[payload.conversationId] = payload
      } else {
        typingPayloadsByConversationID.removeValue(forKey: payload.conversationId)
      }
    case .aiAgentProcessingStarted(let payload):
      aiProcessingStateByConversationID[payload.conversationId] = DashboardRealtimeAIProcessingState(
        aiAgentId: payload.aiAgentId,
        phase: payload.phase ?? "thinking"
      )
    case .aiAgentProcessingProgress(let payload):
      aiProcessingStateByConversationID[payload.conversationId] = DashboardRealtimeAIProcessingState(
        aiAgentId: payload.aiAgentId,
        phase: payload.phase,
        message: payload.message,
        toolName: payload.tool?.toolName,
        toolState: payload.tool?.state
      )
    case .aiAgentProcessingCompleted(let payload):
      aiProcessingStateByConversationID.removeValue(forKey: payload.conversationId)
    case .timelineItemCreated(let payload):
      typingPayloadsByConversationID.removeValue(forKey: payload.conversationId)
      applyRealtimeTimelineItem(payload.item, to: payload.conversationId)
      Task {
        await refreshInbox()
      }
    case .timelineItemUpdated(let payload):
      applyRealtimeTimelineItem(payload.item, to: payload.conversationId)
    case .conversationCreated:
      Task {
        await refreshInbox()
      }
    case .conversationUpdated:
      Task {
        await refreshInbox()
      }
    case .visitorIdentified(let payload):
      if payload.visitorId == selectedConversationVisitor?.id {
        selectedConversationVisitor = payload.visitor
      }
      Task {
        await refreshInbox()
      }
    case .visitorConnected, .visitorDisconnected, .visitorPresenceUpdate:
      break
    case .serverError(let message):
      errorMessage = message
    case .unsupported:
      break
    }
  }

  private func handleConversationSeen(_ payload: DashboardRealtimeConversationSeenPayload) {
    if payload.userId != nil {
      updateConversation(payload.conversationId) {
        var conversation = $0.withTeamLastSeenAt(payload.lastSeenAt)
        if payload.userId == currentActorUserID {
          conversation = conversation.withLastSeenAt(payload.lastSeenAt)
        }
        return conversation
      }
    }

    guard payload.conversationId == selectedConversationID else { return }

    let seenItem = DashboardConversationSeen(
      id: "\(payload.conversationId):\(payload.actorType):\(payload.actorId)",
      conversationId: payload.conversationId,
      userId: payload.userId,
      visitorId: payload.visitorId,
      aiAgentId: payload.aiAgentId,
      lastSeenAt: payload.lastSeenAt,
      createdAt: payload.lastSeenAt,
      updatedAt: payload.lastSeenAt,
      deletedAt: nil
    )

    if let index = selectedConversationSeenData.firstIndex(where: { $0.id == seenItem.id }) {
      selectedConversationSeenData[index] = seenItem
    } else {
      selectedConversationSeenData.insert(seenItem, at: 0)
    }
  }

  private func applyRealtimeTimelineItem(
    _ item: DashboardTimelineItem,
    to conversationID: DashboardConversation.ID
  ) {
    guard conversationID == selectedConversationID else { return }

    if let index = selectedConversationTimeline.firstIndex(where: { $0.id == item.id }) {
      selectedConversationTimeline[index] = item
    } else {
      selectedConversationTimeline.append(item)
      selectedConversationTimeline.sort { ($0.createdAtDate ?? .distantPast) < ($1.createdAtDate ?? .distantPast) }
    }
  }
}

private extension AdminAppModel {
  static var preferredTranslationLanguageCode: String {
    if let preferred = Locale.preferredLanguages.first {
      let locale = Locale(identifier: preferred)

      if #available(iOS 16.0, *) {
        if let code = locale.language.languageCode?.identifier {
          return code
        }
      }

      if let code = preferred.split(separator: "-").first {
        return String(code)
      }
    }

    return "en"
  }
}

private extension Array {
  func uniqued<ID: Hashable>(by keyPath: KeyPath<Element, ID>) -> [Element] {
    var seen = Set<ID>()
    return filter { seen.insert($0[keyPath: keyPath]).inserted }
  }
}

private extension Optional where Wrapped == String {
  var nilIfEmpty: String? {
    switch self?.trimmingCharacters(in: .whitespacesAndNewlines) {
    case .some(let value) where !value.isEmpty:
      value
    default:
      nil
    }
  }
}
