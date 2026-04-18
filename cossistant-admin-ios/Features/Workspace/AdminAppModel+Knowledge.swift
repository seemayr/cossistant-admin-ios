import Foundation
import CossistantAdmin

@MainActor
extension AdminAppModel {
  var availableAIAgents: [DashboardWebsite.AIAgent] {
    website?.availableAIAgents ?? []
  }

  var soleAvailableAIAgentID: String? {
    availableAIAgents.count == 1 ? availableAIAgents.first?.id : nil
  }

  var canSaveFAQDraftToKnowledge: Bool {
    faqDraft.hasMeaningfulContent && !isSavingFAQ && !isStartingFAQTraining
  }

  var resolvedKnowledgeAIAgentFilter: DashboardKnowledgeAIAgentFilter {
    switch knowledgeFilterScope {
    case .all:
      return .all
    case .shared:
      return .shared
    case .specific:
      if let knowledgeFilterSpecificAIAgentID,
         !knowledgeFilterSpecificAIAgentID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        return .specific(knowledgeFilterSpecificAIAgentID)
      }
      return .all
    }
  }

  var filteredKnowledgeItems: [DashboardKnowledge] {
    let query = knowledgeSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !query.isEmpty else { return knowledgeItems }

    return knowledgeItems.filter { item in
      let haystacks = [
        item.titleText,
        item.origin,
        item.sourceTitle ?? "",
        item.sourceUrl?.absoluteString ?? "",
        item.faqPayload?.question ?? "",
        item.faqPayload?.answer ?? "",
        item.articlePayload?.title ?? "",
        item.articlePayload?.summary ?? "",
        item.articlePayload?.markdown ?? "",
        item.urlPayload?.markdown ?? "",
      ]

      return haystacks.contains { value in
        value.localizedCaseInsensitiveContains(query)
      }
    }
  }

  func showAllKnowledge(resetSearch: Bool = true) {
    knowledgePage = 1
    knowledgeFilterType = nil
    knowledgeFilterIncluded = .all
    if let soleAvailableAIAgentID {
      knowledgeFilterScope = .specific
      knowledgeFilterSpecificAIAgentID = soleAvailableAIAgentID
    } else {
      knowledgeFilterScope = .all
      knowledgeFilterSpecificAIAgentID = nil
    }
    knowledgeFilterLinkSourceID = ""
    if resetSearch {
      knowledgeSearchText = ""
    }
    print("[KnowledgeUI][iOS] reset to all knowledge filters")
  }

  func refreshKnowledgeIfNeeded() async {
    guard knowledgeItems.isEmpty, !isLoadingKnowledge else { return }
    await refreshKnowledge()
  }

  func refreshKnowledge(page requestedPage: Int? = nil) async {
    guard !isLoadingKnowledge else { return }

    isLoadingKnowledge = true
    knowledgeErrorMessage = nil
    defer { isLoadingKnowledge = false }

    do {
      let page = requestedPage ?? knowledgePage
      print(
        """
        [KnowledgeUI][iOS] refreshKnowledge \
        page=\(page) \
        type=\(knowledgeFilterType?.rawValue ?? "nil") \
        included=\(knowledgeFilterIncluded.rawValue) \
        scope=\(knowledgeFilterScope.rawValue) \
        specificAgent=\(knowledgeFilterSpecificAIAgentID ?? "nil") \
        linkSourceId=\(knowledgeFilterLinkSourceID.nilIfEmpty ?? "nil") \
        search=\(knowledgeSearchText.nilIfEmpty ?? "nil")
        """
      )
      let response = try await backendClient().knowledge.listKnowledge(
        page: page,
        limit: knowledgePageSize,
        type: knowledgeFilterType,
        aiAgentFilter: resolvedKnowledgeAIAgentFilter,
        isIncluded: knowledgeFilterIncluded,
        linkSourceID: knowledgeFilterLinkSourceID.nilIfEmpty
      )
      knowledgeItems = response.items
      knowledgePage = response.pagination.page
      knowledgePageSize = response.pagination.limit
      knowledgeTotalCount = response.pagination.total
      knowledgeHasMore = response.pagination.hasMore
      print(
        """
        [KnowledgeUI][iOS] refreshKnowledge response \
        items=\(knowledgeItems.count) \
        total=\(knowledgeTotalCount) \
        page=\(knowledgePage) \
        hasMore=\(knowledgeHasMore)
        """
      )

      if let selectedKnowledgeID,
         !knowledgeItems.contains(where: { $0.id == selectedKnowledgeID }) {
        self.selectedKnowledgeID = nil
        knowledgeScreen = nil
      }
    } catch {
      print("[KnowledgeUI][iOS] refreshKnowledge failed: \(error.localizedDescription)")
      knowledgeErrorMessage = error.localizedDescription
    }
  }

  func loadSelectedKnowledge(force: Bool = false) async {
    guard let selectedKnowledgeID else {
      knowledgeScreen?.isLoading = false
      knowledgeScreen = nil
      return
    }

    await loadKnowledge(selectedKnowledgeID, force: force)
  }

  func loadKnowledge(
    _ knowledgeID: DashboardKnowledge.ID,
    force: Bool = false
  ) async {
    let screen = ensureKnowledgeScreen(for: knowledgeID)
    guard force || screen.knowledge?.id != knowledgeID else { return }

    screen.isLoading = true
    knowledgeErrorMessage = nil
    defer {
      screen.isLoading = false
    }

    do {
      let knowledge = try await backendClient().knowledge.fetchKnowledge(id: knowledgeID)
      guard let screen = self.knowledgeScreen,
            screen.knowledgeID == knowledgeID else { return }
      screen.knowledge = knowledge
    } catch {
      knowledgeErrorMessage = error.localizedDescription
    }
  }

  func selectKnowledge(_ id: String) {
    guard selectedKnowledgeID != id else { return }
    knowledgeScreen = nil
    selectedKnowledgeID = id
  }

  func openNewKnowledgeDraft(type: DashboardKnowledgeType) {
    var draft = DashboardKnowledgeEditorDraft(type: type)
    draft.aiAgentID = soleAvailableAIAgentID ?? ""
    knowledgeEditorDraft = draft
  }

  func openKnowledgeEditor(for item: DashboardKnowledge) {
    knowledgeEditorDraft = DashboardKnowledgeEditorDraft(item: item)
  }

  func saveKnowledgeDraft(_ draft: DashboardKnowledgeEditorDraft) async {
    knowledgeErrorMessage = nil

    do {
      let request = try draft.makeRequest()

      if let id = draft.id {
        let updated = try await backendClient().knowledge.updateKnowledge(id: id, draft: request)
        selectedKnowledgeID = updated.id
        ensureKnowledgeScreen(for: updated.id).knowledge = updated
      } else {
        let created = try await backendClient().knowledge.createKnowledge(request)
        selectedKnowledgeID = created.id
        ensureKnowledgeScreen(for: created.id).knowledge = created
      }

      knowledgeEditorDraft = nil
      await refreshKnowledge()
    } catch {
      knowledgeErrorMessage = error.localizedDescription
    }
  }

  func deleteKnowledge(_ item: DashboardKnowledge) async {
    knowledgeErrorMessage = nil

    do {
      try await backendClient().knowledge.deleteKnowledge(id: item.id)
      knowledgeItems.removeAll { $0.id == item.id }

      if selectedKnowledgeID == item.id {
        selectedKnowledgeID = nil
        knowledgeScreen = nil
      }

      if knowledgeEditorDraft?.id == item.id {
        knowledgeEditorDraft = nil
      }
    } catch {
      knowledgeErrorMessage = error.localizedDescription
    }
  }

  func showSharedKnowledge() {
    knowledgeFilterScope = .shared
    knowledgeFilterSpecificAIAgentID = nil
  }

  func showKnowledge(forAIAgent id: String) {
    knowledgeFilterScope = .specific
    knowledgeFilterSpecificAIAgentID = id
  }

  func selectAIAgent(_ id: String) {
    guard selectedAIAgentID != id else { return }
    aiAgentScreen = nil
    selectedAIAgentID = id
  }

  func loadSelectedAIAgent(force: Bool = false) async {
    guard let selectedAIAgentID else {
      aiAgentScreen?.isLoading = false
      aiAgentScreen = nil
      return
    }

    await loadAIAgent(selectedAIAgentID, force: force)
  }

  func loadAIAgent(
    _ aiAgentID: String,
    force: Bool = false
  ) async {
    let screen = ensureAIAgentScreen(for: aiAgentID)
    guard force || screen.agent?.id != aiAgentID else { return }

    screen.isLoading = true
    aiAgentErrorMessage = nil
    defer {
      screen.isLoading = false
    }

    do {
      async let aiAgent = backendClient().aiAgents.fetchAIAgent(id: aiAgentID)
      async let trainingStatus = backendClient().aiAgents.fetchTrainingStatus(id: aiAgentID)

      let loadedAgent = try await aiAgent
      let loadedTrainingStatus = try await trainingStatus
      guard let screen = self.aiAgentScreen,
            screen.aiAgentID == aiAgentID else { return }
      screen.agent = loadedAgent
      screen.trainingStatus = loadedTrainingStatus
      aiAgentStatusMessage = nil
    } catch {
      aiAgentErrorMessage = error.localizedDescription
    }
  }

  func refreshSelectedAIAgentTrainingStatus(announcesRefresh: Bool = false) async {
    guard let selectedAIAgentID else { return }
    await refreshAIAgentTrainingStatus(selectedAIAgentID, announcesRefresh: announcesRefresh)
  }

  func refreshAIAgentTrainingStatus(
    _ aiAgentID: String,
    announcesRefresh: Bool = false
  ) async {
    guard aiAgentScreen?.aiAgentID == aiAgentID || selectedAIAgentID == aiAgentID else {
      return
    }

    if announcesRefresh {
      aiAgentStatusMessage = "Refreshing training status…"
    }

    isRefreshingAIAgentTrainingStatus = true
    aiAgentErrorMessage = nil
    defer { isRefreshingAIAgentTrainingStatus = false }

    do {
      let status = try await backendClient().aiAgents.fetchTrainingStatus(id: aiAgentID)
      guard let screen = self.aiAgentScreen,
            screen.aiAgentID == aiAgentID else { return }
      screen.trainingStatus = status
      if announcesRefresh {
        aiAgentStatusMessage = "Training status updated."
      }
    } catch {
      aiAgentErrorMessage = error.localizedDescription
      if announcesRefresh {
        aiAgentStatusMessage = nil
      }
    }
  }

  func startSelectedAIAgentTraining() async {
    guard let selectedAIAgentID else { return }
    await startAIAgentTraining(selectedAIAgentID)
  }

  func startAIAgentTraining(_ aiAgentID: String) async {
    guard aiAgentScreen?.aiAgentID == aiAgentID || selectedAIAgentID == aiAgentID else {
      return
    }

    isStartingAIAgentTraining = true
    aiAgentErrorMessage = nil
    aiAgentStatusMessage = "Queueing AI agent training…"
    defer { isStartingAIAgentTraining = false }

    do {
      let job = try await backendClient().aiAgents.startTraining(id: aiAgentID)
      let status = try await backendClient().aiAgents.fetchTrainingStatus(id: aiAgentID)
      guard let screen = self.aiAgentScreen,
            screen.aiAgentID == aiAgentID else { return }
      screen.trainingStatus = status
      aiAgentStatusMessage = trainingStatusMessage(for: job)
    } catch {
      aiAgentStatusMessage = nil
      aiAgentErrorMessage = error.localizedDescription
    }
  }

  @discardableResult
  func saveFAQToKnowledge(startTraining: Bool) async -> DashboardKnowledge? {
    guard faqDraft.hasMeaningfulContent else {
      faqErrorMessage = "Fill the FAQ draft before saving it."
      return nil
    }

    let selectedFAQAIAgentID = faqSelectedAIAgentID ?? soleAvailableAIAgentID

    if startTraining, selectedFAQAIAgentID == nil {
      faqErrorMessage = "Pick an AI agent before starting training."
      return nil
    }

    faqErrorMessage = nil
    faqStatusMessage = "Saving FAQ to knowledge…"
    isSavingFAQ = true
    defer { isSavingFAQ = false }

    do {
      let request = try makeKnowledgeDraftFromFAQ()
      let createdKnowledge = try await backendClient().knowledge.createKnowledge(request)
      faqLastSavedKnowledgeID = createdKnowledge.id
      faqLastSavedKnowledgeTitle = createdKnowledge.titleText

      if startTraining, let aiAgentID = request.aiAgentId {
        isStartingFAQTraining = true
        faqStatusMessage = "FAQ saved. Queueing AI agent training…"
        defer { isStartingFAQTraining = false }

        _ = try await backendClient().aiAgents.startTraining(id: aiAgentID)
        if currentAIAgentScreen?.agent?.id == aiAgentID {
          await refreshSelectedAIAgentTrainingStatus()
        }
        faqStatusMessage = "Saved the FAQ and queued AI agent training."
      } else {
        faqStatusMessage = "Saved the FAQ to the knowledge base."
      }

      selectedKnowledgeID = createdKnowledge.id
      ensureKnowledgeScreen(for: createdKnowledge.id).knowledge = createdKnowledge
      await refreshKnowledge()
      return createdKnowledge
    } catch {
      faqStatusMessage = nil
      faqErrorMessage = error.localizedDescription
      return nil
    }
  }

  func resetFAQComposer() {
    faqDraft = FAQDraft()
    faqSelectedAIAgentID = soleAvailableAIAgentID
    faqStatusMessage = nil
    faqErrorMessage = nil
    faqLastSavedKnowledgeID = nil
    faqLastSavedKnowledgeTitle = nil
  }

  private func makeKnowledgeDraftFromFAQ() throws -> DashboardKnowledgeDraft {
    var editorDraft = DashboardKnowledgeEditorDraft(type: .faq)
    editorDraft.aiAgentID = faqSelectedAIAgentID ?? soleAvailableAIAgentID ?? ""
    editorDraft.origin = "manual"
    editorDraft.faqQuestion = faqDraft.normalizedQuestion
    editorDraft.faqAnswer = faqDraft.normalizedAnswer
    editorDraft.faqCategoriesText = faqDraft.categoriesDisplayText
    editorDraft.faqRelatedQuestionsText = faqDraft.relatedQuestionsDisplayText
    editorDraft.metadataText = """
    {
      "createdIn" : "cossistant-admin-ios",
      "draftSource" : "manual"
    }
    """
    return try editorDraft.makeRequest()
  }

  private func trainingStatusMessage(for job: DashboardAIAgentTrainingJob) -> String {
    switch job.status {
    case .trainingOngoing:
      return "Training queued. Current progress: \(job.progress)%."
    case .outOfDate:
      return "Training request accepted. The agent still has out-of-date knowledge."
    case .trained:
      return "Training request accepted."
    }
  }
}

private extension String {
  var nilIfEmpty: String? {
    let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty ? nil : trimmed
  }
}
