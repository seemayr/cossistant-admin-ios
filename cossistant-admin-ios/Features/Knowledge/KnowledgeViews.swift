import SwiftUI
import SFSafeSymbols
#if canImport(UIKit)
import UIKit
#endif
import CossistantAdmin

enum KnowledgeNavigationStyle {
  case splitView
  case stack
}

private let frontendKnowledgeTypes: [DashboardKnowledgeType] = [.faq, .article]

struct KnowledgeListView: View {
  @Environment(AdminAppModel.self) private var model

  let navigationStyle: KnowledgeNavigationStyle

  init(navigationStyle: KnowledgeNavigationStyle = .splitView) {
    self.navigationStyle = navigationStyle
  }

  var body: some View {
    Group {
      if navigationStyle == .splitView {
        list(selection: Binding(
          get: { model.selectedKnowledgeID },
          set: { selection in
            if let selection {
              model.selectKnowledge(selection)
            } else {
              model.selectedKnowledgeID = nil
            }
          }
        ))
      } else {
        list(selection: .constant(nil))
      }
    }
    .navigationTitle("Knowledge")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarItemGroup(placement: .topBarTrailing) {
        Menu {
          ForEach(frontendKnowledgeTypes) { type in
            Button("New \(type.label)") {
              model.openNewKnowledgeDraft(type: type)
            }
          }
        } label: {
          Label("New", systemSymbol: .plus)
        }

        knowledgeFiltersMenu
      }
    }
    .refreshable {
      await model.refreshKnowledge()
    }
    .searchable(text: Binding(
      get: { model.knowledgeSearchText },
      set: { model.knowledgeSearchText = $0 }
    ), prompt: "Search knowledge")
    .sheet(isPresented: Binding(
      get: { model.knowledgeEditorDraft != nil },
      set: { isPresented in
        if !isPresented {
          model.knowledgeEditorDraft = nil
        }
      }
    )) {
      if let draft = model.knowledgeEditorDraft {
        NavigationStack {
          KnowledgeEditorView(
            draft: draft,
            availableAIAgents: model.availableAIAgents,
            errorMessage: model.knowledgeErrorMessage,
            onSave: { updatedDraft in
              await model.saveKnowledgeDraft(updatedDraft)
            },
            onCancel: {
              model.knowledgeEditorDraft = nil
            }
          )
          .environment(model)
        }
      }
    }
  }

  @ViewBuilder
  private func list(selection: Binding<String?>) -> some View {
    List(selection: selection) {
      if model.isLoadingKnowledge && model.knowledgeItems.isEmpty {
        HStack {
          Spacer()
          ProgressView("Loading knowledge…")
          Spacer()
        }
        .listRowBackground(Color.clear)
      } else if model.filteredKnowledgeItems.isEmpty {
        ContentUnavailableView(
          model.knowledgeSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "No knowledge yet"
            : "No matching knowledge",
          systemImage: SFSymbol.booksVertical.rawValue,
          description: Text(
            model.knowledgeSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
              ? "Create FAQs, articles, or URL knowledge sources to populate this workspace."
              : "Try a different query or clear the search."
          )
        )
        .frame(maxWidth: .infinity)
        .listRowBackground(Color.clear)
      } else {
        ForEach(model.filteredKnowledgeItems) { item in
          if navigationStyle == .stack {
            NavigationLink {
              KnowledgeDetailView(knowledgeID: item.id, navigationStyle: .stack)
                .environment(model)
            } label: {
              KnowledgeRow(item: item, aiAgentLabel: aiAgentLabel(for: item.aiAgentId))
            }
          } else {
            KnowledgeRow(item: item, aiAgentLabel: aiAgentLabel(for: item.aiAgentId))
              .tag(item.id)
          }
        }

        knowledgePaginationFooter
      }
    }
    .listStyle(.insetGrouped)
    .task(id: knowledgeQueryKey) {
      model.knowledgePage = 1
      await model.refreshKnowledge(page: 1)
    }
  }

  private var knowledgeFiltersMenu: some View {
    Menu {
      Picker("Type", selection: Binding(
        get: { model.knowledgeFilterType },
        set: { model.knowledgeFilterType = $0 }
      )) {
        Text("All Types").tag(nil as DashboardKnowledgeType?)
        ForEach(DashboardKnowledgeType.allCases) { type in
          Text(type.label).tag(Optional(type))
        }
      }

      Picker("Included", selection: Binding(
        get: { model.knowledgeFilterIncluded },
        set: { model.knowledgeFilterIncluded = $0 }
      )) {
        ForEach(DashboardKnowledgeIncludedFilter.allCases) { filter in
          Text(filter.label).tag(filter)
        }
      }

      if model.soleAvailableAIAgentID == nil {
        Picker("Scope", selection: Binding(
          get: { model.knowledgeFilterScope },
          set: { model.knowledgeFilterScope = $0 }
        )) {
          ForEach(KnowledgeAIAgentScope.allCases) { scope in
            Text(scope.title).tag(scope)
          }
        }

        if model.knowledgeFilterScope == .specific {
          Picker("AI Agent", selection: Binding(
            get: { model.knowledgeFilterSpecificAIAgentID },
            set: { model.knowledgeFilterSpecificAIAgentID = $0 }
          )) {
            ForEach(model.availableAIAgents) { agent in
              Text(agent.displayName).tag(Optional(agent.id))
            }
          }
        }
      }

      Divider()

      Button("Clear Filters") {
        model.showAllKnowledge(resetSearch: false)
      }
    } label: {
      Label("Filters", systemSymbol: .line3HorizontalDecreaseCircle)
    }
  }

  @ViewBuilder
  private var knowledgePaginationFooter: some View {
    if model.knowledgePage > 1 || model.knowledgeHasMore {
      HStack {
        Button("Previous") {
          Task {
            await model.refreshKnowledge(page: max(model.knowledgePage - 1, 1))
          }
        }
        .disabled(model.knowledgePage <= 1 || model.isLoadingKnowledge)

        Spacer()

        Text("Page \(model.knowledgePage)")
          .font(.footnote)
          .foregroundStyle(.secondary)

        Spacer()

        Button("Next") {
          Task {
            await model.refreshKnowledge(page: model.knowledgePage + 1)
          }
        }
        .disabled(!model.knowledgeHasMore || model.isLoadingKnowledge)
      }
    }
  }

  private var knowledgeQueryKey: String {
    [
      model.knowledgeFilterType?.rawValue ?? "all",
      model.knowledgeFilterIncluded.rawValue,
      model.knowledgeFilterScope.rawValue,
      model.knowledgeFilterSpecificAIAgentID ?? "",
      model.knowledgeFilterLinkSourceID,
      String(model.knowledgePageSize),
    ].joined(separator: "|")
  }

  private func aiAgentLabel(for aiAgentID: String?) -> String {
    if let aiAgentID,
       let agent = model.availableAIAgents.first(where: { $0.id == aiAgentID }) {
      return "AI Agent • \(agent.displayName)"
    }

    if let aiAgentID {
      return "AI Agent • \(aiAgentID)"
    }

    return "Shared Knowledge"
  }
}

private struct KnowledgeRow: View {
  let item: DashboardKnowledge
  let aiAgentLabel: String

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Text(item.titleText)
          .font(.headline)
          .lineLimit(2)

        Spacer(minLength: 8)

        Text(item.type.label)
          .font(.caption.weight(.semibold))
          .padding(.horizontal, 8)
          .padding(.vertical, 4)
          .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
      }

      Text(aiAgentLabel)
        .font(.caption)
        .foregroundStyle(.secondary)

      Text(item.origin)
        .font(.caption)
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }
    .padding(.vertical, 4)
  }
}

struct KnowledgeDetailView: View {
  @Environment(AdminAppModel.self) private var model
  @Environment(\.dismiss) private var dismiss

  let knowledgeID: DashboardKnowledge.ID?
  let navigationStyle: KnowledgeNavigationStyle
  @State private var isShowingDeleteConfirmation = false

  init(knowledgeID: DashboardKnowledge.ID? = nil, navigationStyle: KnowledgeNavigationStyle = .splitView) {
    self.knowledgeID = knowledgeID
    self.navigationStyle = navigationStyle
  }

  private var activeScreen: KnowledgeScreenModel? {
    guard let activeKnowledgeID = knowledgeID ?? model.selectedKnowledgeID else {
      return nil
    }
    guard let screen = model.knowledgeScreen, screen.knowledgeID == activeKnowledgeID else {
      return nil
    }
    return screen
  }

  var body: some View {
    Group {
      if let knowledge = activeScreen?.knowledge {
        List {
          Section("Overview") {
            labeledRow("Type", value: knowledge.type.label)
            labeledRow("Origin", value: knowledge.origin)
            labeledRow("Owner", value: aiAgentLabel(for: knowledge.aiAgentId))
            labeledRow("Included", value: knowledge.isIncluded ? "Yes" : "No")
            labeledRow("Created", value: knowledge.createdAbsoluteText)
            labeledRow("Updated", value: knowledge.updatedAbsoluteText)
          }

          Section("Payload") {
            payloadSection(for: knowledge)
          }

          if let metadata = knowledge.metadata, !metadata.isEmpty {
            Section("Metadata") {
              ForEach(metadata.dashboardSortedEntries, id: \.0) { key, value in
                labeledRow(key, value: value.dashboardDisplayText)
              }
            }
          }

          Section("Technical") {
            labeledRow("Knowledge ID", value: knowledge.id)
            labeledRow("Content Hash", value: knowledge.contentHash)
            labeledRow("Link Source ID", value: knowledge.linkSourceId ?? "None")
          }
        }
        .navigationTitle(knowledge.titleText)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItemGroup(placement: .topBarTrailing) {
            if let aiAgentID = knowledge.aiAgentId {
              Button {
                model.selectSidebarDestination(.aiAgents)
                model.selectAIAgent(aiAgentID)
              } label: {
                Label("Open Agent", systemSymbol: .sparkles)
              }
            }

            Button {
              model.openKnowledgeEditor(for: knowledge)
            } label: {
              Label("Edit", systemSymbol: .pencil)
            }

            Button(role: .destructive) {
              isShowingDeleteConfirmation = true
            } label: {
              Label("Delete", systemSymbol: .trash)
            }
          }
        }
        .confirmationDialog(
          "Delete knowledge entry?",
          isPresented: $isShowingDeleteConfirmation,
          titleVisibility: .visible
        ) {
          Button("Delete", role: .destructive) {
            Task {
              await model.deleteKnowledge(knowledge)
              if navigationStyle == .stack {
                dismiss()
              }
            }
          }
        }
      } else if activeScreen?.isLoading == true || routeIsLoading {
        ProgressView("Loading knowledge…")
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        ContentUnavailableView(
          "Choose a knowledge item",
          systemImage: SFSymbol.booksVertical.rawValue,
          description: Text("Select a FAQ, article, or URL source to inspect and edit it.")
        )
      }
    }
    .task(id: knowledgeID) {
      guard let knowledgeID else { return }
      if model.selectedKnowledgeID != knowledgeID {
        model.selectKnowledge(knowledgeID)
      }
      await model.loadKnowledge(knowledgeID)
    }
    .sheet(isPresented: Binding(
      get: { model.knowledgeEditorDraft != nil },
      set: { isPresented in
        if !isPresented {
          model.knowledgeEditorDraft = nil
        }
      }
    )) {
      if let draft = model.knowledgeEditorDraft {
        NavigationStack {
          KnowledgeEditorView(
            draft: draft,
            availableAIAgents: model.availableAIAgents,
            errorMessage: model.knowledgeErrorMessage,
            onSave: { updatedDraft in
              await model.saveKnowledgeDraft(updatedDraft)
            },
            onCancel: {
              model.knowledgeEditorDraft = nil
            }
          )
          .environment(model)
        }
      }
    }
  }

  private var routeIsLoading: Bool {
    guard let knowledgeID else { return false }
    return model.selectedKnowledgeID != knowledgeID
  }

  @ViewBuilder
  private func payloadSection(for knowledge: DashboardKnowledge) -> some View {
    switch knowledge.type {
    case .faq:
      if let payload = knowledge.faqPayload {
        labeledRow("Question", value: payload.question)
        labeledRow("Answer", value: payload.answer)
        labeledRow(
          "Categories",
          value: payload.categories.isEmpty ? "None" : payload.categories.joined(separator: ", ")
        )
        labeledRow(
          "Related Questions",
          value: payload.relatedQuestions.isEmpty ? "None" : payload.relatedQuestions.joined(separator: "\n")
        )
      } else {
        labeledRow("JSON", value: knowledge.payload.dashboardPrettyPrintedJSONString ?? knowledge.payload.dashboardDisplayText)
      }
    case .article:
      if let payload = knowledge.articlePayload {
        labeledRow("Title", value: payload.title)
        labeledRow("Summary", value: payload.summary ?? "None")
        labeledRow("Keywords", value: payload.keywords.isEmpty ? "None" : payload.keywords.joined(separator: ", "))
        labeledRow("Markdown", value: payload.markdown)
      } else {
        labeledRow("JSON", value: knowledge.payload.dashboardPrettyPrintedJSONString ?? knowledge.payload.dashboardDisplayText)
      }
    case .url:
      if let payload = knowledge.urlPayload {
        labeledRow("Estimated Tokens", value: payload.estimatedTokens.map(String.init) ?? "Unknown")
        labeledRow("Markdown", value: payload.markdown)
      } else {
        labeledRow("JSON", value: knowledge.payload.dashboardPrettyPrintedJSONString ?? knowledge.payload.dashboardDisplayText)
      }
    }
  }

  private func aiAgentLabel(for aiAgentID: String?) -> String {
    if let aiAgentID,
       let agent = model.availableAIAgents.first(where: { $0.id == aiAgentID }) {
      return "\(agent.displayName) (\(aiAgentID))"
    }

    if let aiAgentID {
      return aiAgentID
    }

    return "Shared"
  }

  private func labeledRow(_ title: String, value: String) -> some View {
    LabeledContent(title) {
      Text(value)
        .multilineTextAlignment(.trailing)
        .textSelection(.enabled)
    }
    .contextMenu {
      Button("Copy") {
        copyText(value)
      }
    }
  }
}

struct KnowledgeEditorView: View {
  @Environment(AdminAppModel.self) private var model
  @Environment(\.dismiss) private var dismiss

  let initialDraft: DashboardKnowledgeEditorDraft
  let availableAIAgents: [DashboardWebsite.AIAgent]
  let errorMessage: String?
  let onSave: (DashboardKnowledgeEditorDraft) async -> Void
  let onCancel: () -> Void

  @State private var draft: DashboardKnowledgeEditorDraft

  init(
    draft: DashboardKnowledgeEditorDraft,
    availableAIAgents: [DashboardWebsite.AIAgent],
    errorMessage: String?,
    onSave: @escaping (DashboardKnowledgeEditorDraft) async -> Void,
    onCancel: @escaping () -> Void
  ) {
    self.initialDraft = draft
    self.availableAIAgents = availableAIAgents
    self.errorMessage = errorMessage
    self.onSave = onSave
    self.onCancel = onCancel
    _draft = State(initialValue: draft)
  }

  var body: some View {
    Form {
      if let errorMessage, !errorMessage.isEmpty {
        Section {
          Text(errorMessage)
            .foregroundStyle(.red)
        }
      }

      Section("Common") {
        Picker("Type", selection: $draft.type) {
          ForEach(draft.id == nil ? frontendKnowledgeTypes : DashboardKnowledgeType.allCases) { type in
            Text(type.label).tag(type)
          }
        }
        .disabled(draft.id != nil)

        if draft.type == .url {
          TextField("Source Title", text: $draft.sourceTitle)
          TextField("Source URL", text: $draft.sourceURL)
            .keyboardType(.URL)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
        }
        TextField("Origin", text: $draft.origin)

        Picker("Knowledge Owner", selection: Binding(
          get: { draft.aiAgentID.nilIfEmpty },
          set: { draft.aiAgentID = $0 ?? "" }
        )) {
          Text("Shared Knowledge").tag(nil as String?)
          ForEach(availableAIAgents) { agent in
            Text(agent.displayName).tag(Optional(agent.id))
          }
        }
      }

      payloadSection

      Section("Metadata JSON") {
        TextEditor(text: $draft.metadataText)
          .frame(minHeight: 140)
          .font(.body.monospaced())
      }
    }
    .navigationTitle(draft.id == nil ? "New \(draft.type.label)" : "Edit \(draft.type.label)")
    .navigationBarTitleDisplayMode(.inline)
    .onChange(of: initialDraft) { _, newValue in
      draft = newValue
    }
    .toolbar {
      ToolbarItem(placement: .cancellationAction) {
        Button("Cancel") {
          onCancel()
          dismiss()
        }
      }

      ToolbarItem(placement: .confirmationAction) {
        Button("Save") {
          Task {
            var draftToSave = draft
            if draftToSave.type != .url {
              draftToSave.sourceTitle = ""
              draftToSave.sourceURL = ""
            }
            await onSave(draftToSave)
            if model.knowledgeEditorDraft == nil {
              dismiss()
            }
          }
        }
      }
    }
  }

  @ViewBuilder
  private var payloadSection: some View {
    switch draft.type {
    case .faq:
      Section("FAQ") {
        TextField("Question", text: $draft.faqQuestion)
        TextField("Categories (comma separated)", text: $draft.faqCategoriesText)
        PlaceholderTextEditor(
          text: $draft.faqRelatedQuestionsText,
          placeholder: "Related questions, one per line"
        )
          .frame(minHeight: 100)
        PlaceholderTextEditor(
          text: $draft.faqAnswer,
          placeholder: "Answer shown to customers"
        )
          .frame(minHeight: 180)
      }
    case .article:
      Section("Article") {
        TextField("Title", text: $draft.articleTitle)
        TextField("Summary", text: $draft.articleSummary)
        TextField("Keywords (comma separated)", text: $draft.articleKeywordsText)
        TextField("Hero Image URL", text: $draft.articleHeroImageURL)
        TextField("Hero Image Alt", text: $draft.articleHeroImageAlt)
        TextEditor(text: $draft.articleMarkdown)
          .frame(minHeight: 220)
      }
    case .url:
      Section("URL Source") {
        TextField("Estimated Tokens", text: $draft.urlEstimatedTokensText)
          .keyboardType(.numberPad)
        TextEditor(text: $draft.urlMarkdown)
          .frame(minHeight: 220)
        TextEditor(text: $draft.urlHeadingsText)
          .frame(minHeight: 100)
        TextEditor(text: $draft.urlLinksText)
          .frame(minHeight: 100)
        TextEditor(text: $draft.urlImagesText)
          .frame(minHeight: 100)
      }
    }
  }
}

private extension String {
  var nilIfEmpty: String? {
    let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty ? nil : trimmed
  }
}

private struct PlaceholderTextEditor: View {
  @Binding var text: String
  let placeholder: String

  var body: some View {
    ZStack(alignment: .topLeading) {
      TextEditor(text: $text)

      if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        Text(placeholder)
          .foregroundStyle(.tertiary)
          .padding(.horizontal, 5)
          .padding(.vertical, 8)
          .allowsHitTesting(false)
      }
    }
  }
}

private func copyText(_ text: String) {
#if canImport(UIKit)
  UIPasteboard.general.string = text
#endif
}
