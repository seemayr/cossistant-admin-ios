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
  case archived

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
    case .archived:
      "Archived"
    }
  }
}

enum AppSidebarDestination: Hashable, Identifiable {
  case inbox(InboxScope)
  case contacts
  case knowledge
  case aiAgents
  case faq

  var id: String {
    switch self {
    case .inbox(let scope):
      "inbox-\(scope.rawValue)"
    case .contacts:
      "contacts"
    case .knowledge:
      "knowledge"
    case .aiAgents:
      "aiAgents"
    case .faq:
      "faq"
    }
  }

  var title: String {
    switch self {
    case .inbox(let scope):
      scope.title
    case .contacts:
      "Contacts"
    case .knowledge:
      "Knowledge"
    case .aiAgents:
      "AI Agents"
    case .faq:
      "FAQ"
    }
  }
}

enum KnowledgeAIAgentScope: String, CaseIterable, Identifiable {
  case all
  case shared
  case specific

  var id: String { rawValue }

  var title: String {
    switch self {
    case .all:
      "All"
    case .shared:
      "Shared"
    case .specific:
      "Agent"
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

  var navigation = AppNavigationModel()
  var appSettings: DashboardAppSettings
  var globalServiceSettings: GlobalServiceSettings
  var profiles: [DashboardProfile] = []
  var activeProfileID: DashboardProfile.ID?
  var profileEditorDraft: ProfileEditorDraft?
  var isShowingSettings = false

  var selectedSidebarItem: AppSidebarDestination? {
    get { navigation.selectedSidebarItem }
    set { navigation.selectedSidebarItem = newValue }
  }

  var selectedConversationID: DashboardConversation.ID? {
    get { navigation.selectedConversationID }
    set { navigation.selectedConversationID = newValue }
  }

  var selectedContactID: DashboardContact.ID? {
    get { navigation.selectedContactID }
    set { navigation.selectedContactID = newValue }
  }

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

  var conversationScreen: ConversationScreenModel?
  var showTranslations = false

  var contacts: [DashboardContactListItem] = []
  var totalContactCount = 0
  var contactSearchText = ""
  var contactSortField: ContactSortField = .updatedAt
  var contactSortDirection: ContactSortDirection = .descending
  var contactVisitorStatus: DashboardContactVisitorStatus = .all
  var isLoadingContacts = false
  var contactScreen: ContactScreenModel?

  var knowledgeItems: [DashboardKnowledge] = []
  var selectedKnowledgeID: DashboardKnowledge.ID? {
    get { navigation.selectedKnowledgeID }
    set { navigation.selectedKnowledgeID = newValue }
  }
  var knowledgeScreen: KnowledgeScreenModel?
  var knowledgePage = 1
  var knowledgePageSize = 20
  var knowledgeTotalCount = 0
  var knowledgeHasMore = false
  var knowledgeSearchText = ""
  var knowledgeFilterType: DashboardKnowledgeType?
  var knowledgeFilterIncluded: DashboardKnowledgeIncludedFilter = .all
  var knowledgeFilterScope: KnowledgeAIAgentScope = .all
  var knowledgeFilterSpecificAIAgentID: String?
  var knowledgeFilterLinkSourceID = ""
  var isLoadingKnowledge = false
  var knowledgeErrorMessage: String?
  var knowledgeEditorDraft: DashboardKnowledgeEditorDraft?

  var selectedAIAgentID: String? {
    get { navigation.selectedAIAgentID }
    set { navigation.selectedAIAgentID = newValue }
  }
  var aiAgentScreen: AIAgentScreenModel?
  var isRefreshingAIAgentTrainingStatus = false
  var isStartingAIAgentTraining = false
  var aiAgentStatusMessage: String?
  var aiAgentErrorMessage: String?

  var faqDraft = FAQDraft()
  var faqSelectedAIAgentID: String?
  var isSavingFAQ = false
  var isStartingFAQTraining = false
  var faqStatusMessage: String?
  var faqErrorMessage: String?
  var faqLastSavedKnowledgeID: String?
  var faqLastSavedKnowledgeTitle: String?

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
    self.showTranslations = self.appSettings.showTranslationsByDefault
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
      || selectedConversation?.translationActivatedAt != nil
      || currentConversationScreen?.timeline.contains { hasStoredTeamTranslation(for: $0) } == true
  }

  var canUseConversationDraftTranslation: Bool {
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
    case .knowledge:
      return "Knowledge"
    case .aiAgents:
      return "AI Agents"
    case .faq:
      return "FAQ"
    case nil:
      return "cossistant Admin"
    }
  }

  var selectedConversation: DashboardConversation? {
    guard let selectedConversationID else { return nil }
    return conversations.first { $0.id == selectedConversationID }
  }

  func conversation(for conversationID: DashboardConversation.ID) -> DashboardConversation? {
    conversations.first { $0.id == conversationID }
  }

  var selectedConversationTypingPayload: DashboardRealtimeConversationTypingPayload? {
    guard let selectedConversationID else { return nil }
    return typingPayloadsByConversationID[selectedConversationID]
  }

  func conversationTypingPayload(
    for conversationID: DashboardConversation.ID
  ) -> DashboardRealtimeConversationTypingPayload? {
    typingPayloadsByConversationID[conversationID]
  }

  var selectedConversationAIState: DashboardRealtimeAIProcessingState? {
    guard let selectedConversationID else { return nil }
    return aiProcessingStateByConversationID[selectedConversationID]
  }

  func conversationAIState(
    for conversationID: DashboardConversation.ID
  ) -> DashboardRealtimeAIProcessingState? {
    aiProcessingStateByConversationID[conversationID]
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
      selectedKnowledgeID = nil
      selectedAIAgentID = nil
    case .knowledge:
      selectedContactID = nil
      selectedAIAgentID = nil
      showAllKnowledge()
    case .aiAgents:
      selectedContactID = nil
      selectedKnowledgeID = nil
    case .faq:
      break
    }
  }

  func selectConversation(_ id: DashboardConversation.ID) {
    guard selectedConversationID != id else { return }
    clearConversationAssistantState()
    clearSelectedConversation()
    let screen = ensureConversationScreen(for: id)
    screen.isLoading = true
    selectedConversationID = id
  }

  func selectContact(_ id: DashboardContact.ID) {
    guard selectedContactID != id else { return }
    contactScreen = nil
    selectedContactID = id
  }

  func handleSidebarSelectionChange() async {
    switch selectedSidebarItem {
    case .contacts:
      await refreshContacts()
    case .knowledge:
      await refreshKnowledgeIfNeeded()
    case .aiAgents:
      if selectedAIAgentID == nil {
        selectedAIAgentID = website?.availableAIAgents.first?.id
      }
      await loadSelectedAIAgent()
    case .faq:
      break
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
        clearTranslatedMessages()
      } else if showTranslations {
        Task {
          await loadTranslationsForSelectedConversationIfNeeded(force: true)
        }
      }

      if !settings.hasOpenAIAPIKey {
        currentConversationScreen?.replyDraftErrorMessage = nil
        currentConversationScreen?.isGeneratingReplyDraft = false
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
    case .knowledge:
      await refreshKnowledge()
    case .aiAgents:
      await loadSelectedAIAgent(force: true)
    case .faq:
      break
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
         !hasLoadedConversation(selectedConversationID) {
        clearSelectedConversationSelection()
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
      currentConversationScreen?.isLoading = false
      clearSelectedConversation()
      return
    }

    await loadConversation(selectedConversationID, force: force)
  }

  func loadConversation(
    _ conversationID: DashboardConversation.ID,
    force: Bool = false
  ) async {
    let screen = ensureConversationScreen(for: conversationID)

    guard force || screen.detail?.id != conversationID else {
      return
    }

    let requestedConversationID = conversationID
    let shouldShowLoadingState =
      screen.detail?.id != requestedConversationID || screen.timeline.isEmpty

    if shouldShowLoadingState {
      screen.isLoading = true
    }
    screen.loadErrorMessage = nil
    defer {
      self.conversationScreen(for: requestedConversationID)?.isLoading = false
    }

    do {
      let client = try backendClient()
      let detail = try await client.conversations.fetchConversation(id: requestedConversationID)
      async let seenDataTask = client.conversations.fetchConversationSeenData(conversationID: requestedConversationID)
      async let timelinePageTask = client.conversations.fetchTimeline(
        conversationID: requestedConversationID,
        limit: 50
      )
      async let visitorTask = try? await client.visitors.fetchVisitor(id: detail.visitorId)

      let seenData = try await seenDataTask
      let page = try await timelinePageTask
      let visitor = await visitorTask

      guard self.conversationScreen(for: requestedConversationID) != nil else { return }

      let screen = ensureConversationScreen(for: requestedConversationID)
      screen.detail = detail
      screen.visitor = visitor
      screen.seenData = seenData
      screen.timeline = page.items.sorted {
        ($0.createdAtDate ?? .distantPast) < ($1.createdAtDate ?? .distantPast)
      }
      screen.timelineCursor = page.nextCursor
      syncConversationSeenState(
        conversationID: requestedConversationID,
        with: seenData,
        fallbackCurrentActorSeenAt: nil
      )

      if showTranslations {
        await loadTranslationsForSelectedConversationIfNeeded(
          force: true,
          conversationID: requestedConversationID
        )
      }

      if appSettings.autoMarkSeenOnOpen,
         let conversation = conversation(for: requestedConversationID),
         conversation.id == requestedConversationID,
         conversation.hasUnreadActivity {
        await markConversationRead(requestedConversationID)
      }
    } catch {
      guard self.conversationScreen(for: requestedConversationID) != nil else { return }
      conversationScreen?.loadErrorMessage = error.localizedDescription
      errorMessage = error.localizedDescription
    }
  }

  func loadMoreTimeline() async {
    guard let selectedConversationID else { return }
    await loadMoreTimeline(for: selectedConversationID)
  }

  func loadMoreTimeline(
    for conversationID: DashboardConversation.ID
  ) async {
    guard let screen = conversationScreen(for: conversationID),
          let selectedConversationTimelineCursor = screen.timelineCursor,
          !screen.isLoadingMoreTimeline else {
      return
    }

    screen.isLoadingMoreTimeline = true
    defer { screen.isLoadingMoreTimeline = false }

    do {
      let client = try backendClient()
      let page = try await client.conversations.fetchTimeline(
        conversationID: conversationID,
        limit: 50,
        cursor: selectedConversationTimelineCursor
      )

      guard let screen = self.conversationScreen(for: conversationID) else { return }

      screen.timeline = (screen.timeline + page.items)
        .uniqued(by: \.id)
        .sorted { ($0.createdAtDate ?? .distantPast) < ($1.createdAtDate ?? .distantPast) }
      screen.timelineCursor = page.nextCursor

      if showTranslations {
        await loadTranslationsForSelectedConversationIfNeeded(conversationID: conversationID)
      }
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func setShowMessageTranslations(_ isEnabled: Bool) async {
    updateAppSettings {
      $0.showTranslationsByDefault = isEnabled
    }
    showTranslations = isEnabled

    guard isEnabled else {
      clearTranslatedMessages()
      return
    }

    await loadTranslationsForSelectedConversationIfNeeded(force: true)
  }

  func loadTranslationsForSelectedConversationIfNeeded(
    force: Bool = false,
    conversationID: DashboardConversation.ID? = nil
  ) async {
    guard showTranslations else { return }

    let requestedConversationID = conversationID ?? selectedConversationID
    guard let requestedConversationID else { return }
    guard let screen = conversationScreen(for: requestedConversationID) else { return }

    let messages = screen.timeline
      .filter { $0.type == .message }
      .filter { $0.deletedAt == nil }
      .filter { ($0.renderedText?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) == false }

    seedStoredTranslations(for: messages, in: screen, force: force)
    screen.translationErrorMessage = nil

    let untranslated = messages.filter { item in
      storedTeamTranslation(for: item) == nil
        && (force || screen.translatedMessagesByID[item.id] == nil)
    }
    guard !untranslated.isEmpty else { return }
    guard globalServiceSettings.hasGoogleCloudTranslateAPIKey else {
      screen.translationErrorMessage = "Add a Google Cloud Translate API key in settings to translate messages that do not already include a stored translation."
      return
    }

    screen.isTranslatingMessages = true
    screen.translationErrorMessage = nil
    defer { screen.isTranslatingMessages = false }

    do {
      let client = GoogleCloudTranslateClient(
        apiKey: globalServiceSettings.trimmedGoogleCloudTranslateAPIKey
      )
      let translations = try await client.translate(
        texts: untranslated.compactMap(\.renderedText),
        targetLanguageCode: Self.preferredTranslationLanguageCode
      )

      guard let screen = self.conversationScreen(for: requestedConversationID) else { return }

      for (item, translation) in zip(untranslated, translations) {
        screen.translatedMessagesByID[item.id] = translation
      }
    } catch {
      guard let screen = self.conversationScreen(for: requestedConversationID) else { return }
      screen.translationErrorMessage = error.localizedDescription
    }
  }

  func generateReplyDraft(
    from draft: String,
    for conversationID: DashboardConversation.ID
  ) async -> String? {
    let trimmedDraft = draft.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmedDraft.isEmpty else { return nil }
    guard let screen = conversationScreen(for: conversationID) else { return nil }

    screen.isGeneratingReplyDraft = true
    screen.replyDraftErrorMessage = nil
    defer { screen.isGeneratingReplyDraft = false }

    do {
      return try await makeConversationExportCoordinator(
        for: conversationID
      ).generateReplyDraft(from: trimmedDraft)
    } catch {
      screen.replyDraftErrorMessage = error.localizedDescription
      return nil
    }
  }

  func generateReplyFromFAQ(
    using faq: DashboardKnowledge,
    for conversationID: DashboardConversation.ID
  ) async -> String? {
    guard let screen = conversationScreen(for: conversationID) else { return nil }

    screen.isGeneratingReplyDraft = true
    screen.replyDraftErrorMessage = nil
    defer { screen.isGeneratingReplyDraft = false }

    do {
      return try await makeConversationExportCoordinator(
        for: conversationID
      ).generateReplyFromFAQ(using: faq)
    } catch {
      screen.replyDraftErrorMessage = error.localizedDescription
      return nil
    }
  }

  func loadFAQEntriesForConversation(aiAgentID: String?) async throws -> [DashboardKnowledge] {
    let resolvedAIAgentID = aiAgentID?.nilIfEmpty
      ?? soleAvailableAIAgentID
      ?? availableAIAgents.first?.id

    let client = try backendClient()
    let agentFilter = resolvedAIAgentID.map(DashboardKnowledgeAIAgentFilter.specific) ?? .all
    var page = 1
    var collectedItems: [DashboardKnowledge] = []
    var hasMore = true

    while hasMore {
      let response = try await client.knowledge.listKnowledge(
        page: page,
        limit: 100,
        type: .faq,
        aiAgentFilter: agentFilter,
        isIncluded: .included,
        linkSourceID: nil
      )

      collectedItems.append(contentsOf: response.items)
      hasMore = response.pagination.hasMore
      page += 1
    }

    var uniqueItems: [DashboardKnowledge] = []
    var seenIDs = Set<String>()

    for item in collectedItems where item.type == .faq && item.faqPayload != nil {
      if seenIDs.insert(item.id).inserted {
        uniqueItems.append(item)
      }
    }

    return uniqueItems
  }

  func translateConversationDraftPreview(
    _ text: String
  ) async throws -> DashboardMessageTranslation {
    let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmedText.isEmpty else {
      throw ConversationAssistantError.server(message: "Write a reply first.")
    }

    guard globalServiceSettings.hasGoogleCloudTranslateAPIKey else {
      throw ConversationAssistantError.server(
        message: "Add a Google Cloud Translate API key in settings to preview translations."
      )
    }

    let client = GoogleCloudTranslateClient(
      apiKey: globalServiceSettings.trimmedGoogleCloudTranslateAPIKey
    )
    guard let translation = try await client.translate(
      texts: [trimmedText],
      targetLanguageCode: Self.preferredTranslationLanguageCode
    ).first else {
      throw ConversationAssistantError.invalidResponse
    }

    return translation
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
        contactScreen = nil
      }
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func loadSelectedContact() async {
    guard let selectedContactID else {
      contactScreen?.isLoading = false
      contactScreen = nil
      return
    }

    await loadContact(selectedContactID)
  }

  func loadContact(_ contactID: DashboardContact.ID) async {
    let screen = ensureContactScreen(for: contactID)
    guard screen.contact?.id != contactID else { return }

    screen.isLoading = true
    defer { screen.isLoading = false }

    do {
      let client = try backendClient()
      let contact = try await client.contacts.fetchContact(id: contactID)
      guard let screen = self.contactScreen,
            screen.contactID == contactID else { return }
      screen.contact = contact
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func sendMessage(
    in conversationID: DashboardConversation.ID,
    text: String,
    visibility: DashboardTimelineItemVisibility,
    attachments: [DashboardComposerAttachment]
  ) async {
    let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmedText.isEmpty || !attachments.isEmpty else { return }

    do {
      let client = try backendClient()
      let senderUserID = website?.availableHumanAgents.first?.id
      let parts = try await buildMessageParts(
        text: trimmedText,
        attachments: attachments,
        for: conversationID,
        using: client
      )

      _ = try await client.conversations.sendTimelineItem(
        DashboardSendTimelineItemRequest(
          conversationId: conversationID,
          item: .message(
            trimmedText,
            visibility: visibility.rawValue,
            userID: senderUserID,
            parts: parts.isEmpty ? nil : parts
          )
        )
      )

      await setTypingStateForConversation(
        conversationID,
        isTyping: false,
        preview: nil
      )
      await refreshInbox()
      await loadConversation(conversationID, force: true)
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func markSelectedConversationRead() async {
    guard let selectedConversationID else { return }
    await markConversationRead(selectedConversationID)
  }

  func markConversationRead(
    _ conversationID: DashboardConversation.ID
  ) async {
    guard let screen = conversationScreen(for: conversationID) else { return }

    do {
      let client = try backendClient()
      let optimisticSeenAt = ISO8601DateFormatter.internetDateTime.string(from: .now)
      updateConversation(conversationID) { $0.withLastSeenAt(optimisticSeenAt) }
      let mutation = try await client.conversations.markConversationRead(conversationID: conversationID)
      applyConversationMutation(mutation)
      screen.seenData = try await client.conversations.fetchConversationSeenData(
        conversationID: conversationID
      )
      syncConversationSeenState(
        conversationID: conversationID,
        with: screen.seenData,
        fallbackCurrentActorSeenAt: optimisticSeenAt
      )
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func markSelectedConversationUnread() async {
    guard let selectedConversationID else { return }
    await markConversationUnread(selectedConversationID)
  }

  func markConversationUnread(
    _ conversationID: DashboardConversation.ID
  ) async {
    guard let screen = conversationScreen(for: conversationID) else { return }

    do {
      let client = try backendClient()
      updateConversation(conversationID) { $0.withLastSeenAt(nil) }
      let mutation = try await client.conversations.markConversationUnread(conversationID: conversationID)
      applyConversationMutation(mutation)
      screen.seenData = try await client.conversations.fetchConversationSeenData(
        conversationID: conversationID
      )
      syncConversationSeenState(
        conversationID: conversationID,
        with: screen.seenData,
        fallbackCurrentActorSeenAt: nil
      )
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func resolveSelectedConversation() async {
    guard let selectedConversationID else { return }
    await resolveConversation(selectedConversationID)
  }

  func resolveConversation(
    _ conversationID: DashboardConversation.ID
  ) async {
    await performConversationMutation(conversationID: conversationID) { client, conversationID in
      try await client.resolveConversation(conversationID: conversationID)
    }
  }

  func reopenSelectedConversation() async {
    guard let selectedConversationID else { return }
    await reopenConversation(selectedConversationID)
  }

  func reopenConversation(
    _ conversationID: DashboardConversation.ID
  ) async {
    await performConversationMutation(conversationID: conversationID) { client, conversationID in
      try await client.reopenConversation(conversationID: conversationID)
    }
  }

  func archiveSelectedConversation() async {
    guard let selectedConversationID else { return }
    await archiveConversation(selectedConversationID)
  }

  func archiveConversation(
    _ conversationID: DashboardConversation.ID
  ) async {
    await performConversationMutation(conversationID: conversationID) { client, conversationID in
      try await client.archiveConversation(conversationID: conversationID)
    }
  }

  func unarchiveSelectedConversation() async {
    guard let selectedConversationID else { return }
    await unarchiveConversation(selectedConversationID)
  }

  func unarchiveConversation(
    _ conversationID: DashboardConversation.ID
  ) async {
    await performConversationMutation(conversationID: conversationID) { client, conversationID in
      try await client.unarchiveConversation(conversationID: conversationID)
    }
  }

  func pauseConversationAI(
    _ conversationID: DashboardConversation.ID,
    durationMinutes: Int
  ) async {
    await performConversationMutation(conversationID: conversationID) { client, conversationID in
      try await client.pauseConversationAI(
        conversationID: conversationID,
        durationMinutes: durationMinutes
      )
    }
  }

  func resumeConversationAI(
    _ conversationID: DashboardConversation.ID
  ) async {
    await performConversationMutation(conversationID: conversationID) { client, conversationID in
      try await client.resumeConversationAI(conversationID: conversationID)
    }
  }

  func toggleSpamStateForSelectedConversation() async {
    guard let selectedConversationID else { return }
    await toggleSpamState(for: selectedConversationID)
  }

  func toggleSpamState(
    for conversationID: DashboardConversation.ID
  ) async {
    guard let conversation = conversation(for: conversationID) else { return }

    if conversation.status == .spam {
      await performConversationMutation(conversationID: conversationID) { client, conversationID in
        try await client.markConversationNotSpam(conversationID: conversationID)
      }
    } else {
      await performConversationMutation(conversationID: conversationID) { client, conversationID in
        try await client.markConversationSpam(conversationID: conversationID)
      }
    }
  }

  func setTypingStateForSelectedConversation(isTyping: Bool, preview: String?) async {
    guard let selectedConversationID else { return }
    await setTypingStateForConversation(selectedConversationID, isTyping: isTyping, preview: preview)
  }

  func setTypingStateForConversation(
    _ conversationID: DashboardConversation.ID,
    isTyping: Bool,
    preview: String?
  ) async {
    guard let visitorID = conversation(for: conversationID)?.visitorId
            ?? conversationScreen(for: conversationID)?.detail?.visitorId else {
      return
    }

    if typingStateByConversationID[conversationID] == isTyping {
      return
    }

    typingStateByConversationID[conversationID] = isTyping

    do {
      let client = try backendClient()
      await realtimeClient?.send(
        .conversationTyping(
          conversationId: conversationID,
          isTyping: isTyping,
          visitorPreview: preview
        )
      )
      _ = try await client.conversations.setConversationTyping(
        conversationID: conversationID,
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
    guard let selectedConversationID else { return }
    copyConversationMessages(selectedConversationID)
  }

  func copySelectedConversationFullLog() {
    guard let selectedConversationID else { return }
    copyConversationFullLog(selectedConversationID)
  }

  func copyConversationMessages(_ conversationID: DashboardConversation.ID) {
    copyConversation(conversationID: conversationID, includeDeveloperLogs: false)
  }

  func copyConversationFullLog(_ conversationID: DashboardConversation.ID) {
    copyConversation(conversationID: conversationID, includeDeveloperLogs: true)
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

  func backendClient() throws -> CossistantAdminClient {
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
    conversationScreen = nil
    contacts = []
    totalContactCount = 0
    contactScreen = nil
    knowledgeItems = []
    selectedKnowledgeID = nil
    knowledgeScreen = nil
    knowledgePage = 1
    knowledgeTotalCount = 0
    knowledgeHasMore = false
    knowledgeFilterType = nil
    knowledgeFilterIncluded = .all
    knowledgeFilterScope = .all
    knowledgeFilterSpecificAIAgentID = nil
    knowledgeFilterLinkSourceID = ""
    isLoadingKnowledge = false
    knowledgeErrorMessage = nil
    knowledgeEditorDraft = nil
    selectedAIAgentID = nil
    aiAgentScreen = nil
    isRefreshingAIAgentTrainingStatus = false
    isStartingAIAgentTraining = false
    aiAgentStatusMessage = nil
    aiAgentErrorMessage = nil
    faqDraft = FAQDraft()
    faqSelectedAIAgentID = nil
    isSavingFAQ = false
    isStartingFAQTraining = false
    faqStatusMessage = nil
    faqErrorMessage = nil
    faqLastSavedKnowledgeID = nil
    faqLastSavedKnowledgeTitle = nil
    typingPayloadsByConversationID = [:]
    aiProcessingStateByConversationID = [:]
    typingStateByConversationID = [:]
    showDeveloperLogs = false
    isCopyingConversationExport = false
    clearConversationAssistantState()
  }

  private func clearSelectedConversation() {
    conversationScreen?.reset()
    conversationScreen = nil
    clearConversationAssistantState()
  }

  private func includes(_ conversation: DashboardConversation, in scope: InboxScope) -> Bool {
    switch scope {
    case .all:
      !conversation.isArchived
    case .unseen:
      !conversation.isArchived && conversation.hasUnreadActivity
    case .open:
      !conversation.isArchived && conversation.status == .open
    case .humanIntervention:
      !conversation.isArchived && conversation.needsHumanIntervention
    case .clarification:
      !conversation.isArchived && conversation.needsClarification
    case .resolved:
      !conversation.isArchived && conversation.status == .resolved
    case .spam:
      !conversation.isArchived && conversation.status == .spam
    case .archived:
      conversation.isArchived
    }
  }

  private func hasLoadedConversation(_ conversationID: DashboardConversation.ID) -> Bool {
    conversations.contains { $0.id == conversationID }
  }

  private func clearSelectedConversationSelection() {
    selectedConversationID = nil
    clearSelectedConversation()
  }

  private func ensureConversationScreen(
    for conversationID: DashboardConversation.ID
  ) -> ConversationScreenModel {
    if let conversationScreen, conversationScreen.conversationID == conversationID {
      return conversationScreen
    }

    let screen = ConversationScreenModel(conversationID: conversationID)
    conversationScreen = screen
    return screen
  }

  func ensureContactScreen(
    for contactID: DashboardContact.ID
  ) -> ContactScreenModel {
    if let contactScreen, contactScreen.contactID == contactID {
      return contactScreen
    }

    let screen = ContactScreenModel(contactID: contactID)
    contactScreen = screen
    return screen
  }

  func ensureKnowledgeScreen(
    for knowledgeID: DashboardKnowledge.ID
  ) -> KnowledgeScreenModel {
    if let knowledgeScreen, knowledgeScreen.knowledgeID == knowledgeID {
      return knowledgeScreen
    }

    let screen = KnowledgeScreenModel(knowledgeID: knowledgeID)
    knowledgeScreen = screen
    return screen
  }

  func ensureAIAgentScreen(
    for aiAgentID: String
  ) -> AIAgentScreenModel {
    if let aiAgentScreen, aiAgentScreen.aiAgentID == aiAgentID {
      return aiAgentScreen
    }

    let screen = AIAgentScreenModel(aiAgentID: aiAgentID)
    aiAgentScreen = screen
    return screen
  }

  private var currentConversationScreen: ConversationScreenModel? {
    guard let selectedConversationID else { return conversationScreen }
    guard let conversationScreen, conversationScreen.conversationID == selectedConversationID else {
      return nil
    }
    return conversationScreen
  }

  private func conversationScreen(
    for conversationID: DashboardConversation.ID
  ) -> ConversationScreenModel? {
    guard let conversationScreen, conversationScreen.conversationID == conversationID else {
      return nil
    }
    return conversationScreen
  }

  private var currentContactScreen: ContactScreenModel? {
    guard let selectedContactID else { return contactScreen }
    guard let contactScreen, contactScreen.contactID == selectedContactID else {
      return nil
    }
    return contactScreen
  }

  var currentKnowledgeScreen: KnowledgeScreenModel? {
    guard let selectedKnowledgeID else { return knowledgeScreen }
    guard let knowledgeScreen, knowledgeScreen.knowledgeID == selectedKnowledgeID else {
      return nil
    }
    return knowledgeScreen
  }

  var currentAIAgentScreen: AIAgentScreenModel? {
    guard let selectedAIAgentID else { return aiAgentScreen }
    guard let aiAgentScreen, aiAgentScreen.aiAgentID == selectedAIAgentID else {
      return nil
    }
    return aiAgentScreen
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

  private func performConversationMutation(
    conversationID: DashboardConversation.ID,
    _ operation: (CossistantAdminClient.ConversationsAPI, DashboardConversation.ID) async throws -> DashboardConversationMutation
  ) async {
    do {
      let client = try backendClient()
      let mutation = try await operation(client.conversations, conversationID)
      applyConversationMutation(mutation)
      if conversationID == mutation.id,
         !hasLoadedConversation(conversationID) {
        clearSelectedConversationSelection()
        return
      }
      await loadConversation(conversationID, force: true)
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
      visitorTitle: mutation.visitorTitle,
      visitorTitleLanguage: mutation.visitorTitleLanguage,
      visitorLanguage: mutation.visitorLanguage,
      titleSource: mutation.titleSource,
      translationActivatedAt: mutation.translationActivatedAt,
      translationChargedAt: mutation.translationChargedAt,
      sentiment: mutation.sentiment,
      sentimentConfidence: mutation.sentimentConfidence,
      visitorRating: mutation.visitorRating,
      createdAt: mutation.createdAt,
      updatedAt: mutation.updatedAt,
      deletedAt: mutation.deletedAt,
      lastMessageAt: mutation.lastMessageAt ?? existing.lastMessageAt,
      lastSeenAt: mutation.lastSeenAt,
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

  private func copyConversation(
    conversationID: DashboardConversation.ID,
    includeDeveloperLogs: Bool
  ) {
    guard !isCopyingConversationExport else { return }
    guard conversation(for: conversationID) != nil else { return }

    isCopyingConversationExport = true
    defer { isCopyingConversationExport = false }

    let export = buildConversationExport(
      for: conversationID,
      includeDeveloperLogs: includeDeveloperLogs
    )

#if canImport(UIKit)
    UIPasteboard.general.string = export
#endif
  }

  private func buildConversationExport(
    for conversationID: DashboardConversation.ID,
    includeDeveloperLogs: Bool
  ) -> String {
    guard let conversation = conversation(for: conversationID) else {
      return ""
    }
    guard let screen = conversationScreen(for: conversationID) else { return "" }

    let header = [
      "Conversation: \(conversation.displayTitle)",
      "Visitor: \(conversation.visitorDisplayName)",
      "Status: \(conversation.status.label)",
      "Priority: \(conversation.priority.label)",
      "Created: \(conversation.createdAt)",
      "Last Activity: \(conversation.updatedAt)",
      "",
    ]

    let items = screen.timeline
      .sorted { ($0.createdAtDate ?? .distantPast) < ($1.createdAtDate ?? .distantPast) }
      .filter { includeDeveloperLogs || !isDeveloperLogItem($0) }

    let lines = items.map { item in
      conversationExportLine(for: item, conversationID: conversationID)
    }
    return (header + lines).joined(separator: "\n")
  }

  private func conversationExportLine(
    for item: DashboardTimelineItem,
    conversationID: DashboardConversation.ID
  ) -> String {
    let timestamp = item.createdAtDate?.dashboardAbsoluteText ?? item.createdAt
    let sender: String

    if item.visitorId != nil {
      sender = conversationScreen(for: conversationID)?.visitor?.contact?.displayName
        ?? conversation(for: conversationID)?.visitorDisplayName
        ?? "Visitor"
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

  private func makeConversationExportCoordinator(
    for conversationID: DashboardConversation.ID
  ) -> ConversationExportCoordinator {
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
        self?.conversation(for: conversationID)
      },
      selectedVisitor: { [weak self] in
        self?.conversationScreen(for: conversationID)?.visitor
      },
      selectedConversationID: {
        conversationID
      },
      website: { [weak self] in
        self?.website
      }
    )
  }

  private func clearConversationAssistantState() {
    clearTranslatedMessages()
    currentConversationScreen?.replyDraftErrorMessage = nil
    currentConversationScreen?.isGeneratingReplyDraft = false
    currentConversationScreen?.composerDraftText = ""
    currentConversationScreen?.composerVisibility = .public
  }

  private func clearTranslatedMessages() {
    currentConversationScreen?.translatedMessagesByID = [:]
    currentConversationScreen?.translationErrorMessage = nil
    currentConversationScreen?.isTranslatingMessages = false
  }

  private func buildMessageParts(
    text: String,
    attachments: [DashboardComposerAttachment],
    for conversationID: DashboardConversation.ID,
    using client: CossistantAdminClient
  ) async throws -> [JSONValue] {
    guard let website,
          let organization else {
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
            conversationId: conversationID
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
      if payload.visitorId == currentConversationScreen?.visitor?.id {
        currentConversationScreen?.visitor = payload.visitor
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
    if let userId = payload.userId {
      if currentActorUserID == nil {
        currentActorUserID = userId
      }

      updateConversation(payload.conversationId) {
        var conversation = $0
        if userId == currentActorUserID {
          conversation = conversation.withLastSeenAt(payload.lastSeenAt)
        }
        return conversation
      }
    }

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

    guard let screen = conversationScreen(for: payload.conversationId) else { return }

    if let index = screen.seenData.firstIndex(where: { $0.id == seenItem.id }) {
      screen.seenData[index] = seenItem
    } else {
      screen.seenData.insert(seenItem, at: 0)
    }

    syncConversationSeenState(
      conversationID: payload.conversationId,
      with: screen.seenData,
      fallbackCurrentActorSeenAt: nil
    )
  }

  private func applyRealtimeTimelineItem(
    _ item: DashboardTimelineItem,
    to conversationID: DashboardConversation.ID
  ) {
    guard let screen = conversationScreen(for: conversationID) else { return }

    if let index = screen.timeline.firstIndex(where: { $0.id == item.id }) {
      screen.timeline[index] = item
    } else {
      screen.timeline.append(item)
      screen.timeline.sort { ($0.createdAtDate ?? .distantPast) < ($1.createdAtDate ?? .distantPast) }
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

  func syncConversationSeenState(
    conversationID: DashboardConversation.ID,
    with seenData: [DashboardConversationSeen],
    fallbackCurrentActorSeenAt: String?
  ) {
    updateConversation(conversationID) {
      $0.withLastSeenAt(currentActorLastSeenAt(in: seenData) ?? fallbackCurrentActorSeenAt)
    }
  }

  func currentActorLastSeenAt(in seenData: [DashboardConversationSeen]) -> String? {
    guard let currentActorUserID else { return nil }

    return seenData
      .filter { $0.userId == currentActorUserID }
      .max { left, right in
        (left.lastSeenDate ?? .distantPast) < (right.lastSeenDate ?? .distantPast)
      }?
      .lastSeenAt
  }

  func seedStoredTranslations(
    for messages: [DashboardTimelineItem],
    in screen: ConversationScreenModel,
    force: Bool
  ) {
    for item in messages {
      guard let translation = storedTeamTranslation(for: item) else { continue }
      if force || screen.translatedMessagesByID[item.id] == nil {
        screen.translatedMessagesByID[item.id] = translation
      }
    }
  }

  func hasStoredTeamTranslation(for item: DashboardTimelineItem) -> Bool {
    storedTeamTranslation(for: item) != nil
  }

  func storedTeamTranslation(
    for item: DashboardTimelineItem
  ) -> DashboardMessageTranslation? {
    let teamTranslations = item.translationParts
      .filter { $0.audience == "team" }
      .filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    guard !teamTranslations.isEmpty else { return nil }

    let preferredLanguage = Self.preferredTranslationLanguageCode
    let resolved = teamTranslations.last {
      normalizedLanguageTag($0.targetLanguage) == normalizedLanguageTag(preferredLanguage)
    } ?? teamTranslations.last!

    return DashboardMessageTranslation(
      text: resolved.text,
      detectedSourceLanguage: resolved.sourceLanguage
    )
  }

  func normalizedLanguageTag(_ value: String?) -> String? {
    guard let value else { return nil }
    return value
      .trimmingCharacters(in: .whitespacesAndNewlines)
      .lowercased()
      .replacingOccurrences(of: "_", with: "-")
      .split(separator: "-")
      .first
      .map(String.init)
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
