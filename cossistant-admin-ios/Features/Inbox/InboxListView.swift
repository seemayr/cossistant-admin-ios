import SwiftUI
import SFSafeSymbols
#if canImport(UIKit)
import UIKit
#endif
import CossistantAdmin

enum InboxNavigationStyle {
  case splitView
  case stack
}

struct InboxListView: View {
  @Environment(AdminAppModel.self) private var model

  let navigationStyle: InboxNavigationStyle
  let scopeOverride: InboxScope?
  let titleOverride: String?
  let showsScopePicker: Bool
  let onSelectScope: ((InboxScope) -> Void)?

  init(
    navigationStyle: InboxNavigationStyle = .splitView,
    scopeOverride: InboxScope? = nil,
    titleOverride: String? = nil,
    showsScopePicker: Bool = false,
    onSelectScope: ((InboxScope) -> Void)? = nil
  ) {
    self.navigationStyle = navigationStyle
    self.scopeOverride = scopeOverride
    self.titleOverride = titleOverride
    self.showsScopePicker = showsScopePicker
    self.onSelectScope = onSelectScope
  }

  var body: some View {
    @Bindable var model = model

    let conversations = visibleConversations

    inboxList(conversations: conversations)
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .background(Color(uiColor: .systemGroupedBackground))
    .navigationTitle(titleOverride ?? scope.title)
    .navigationBarTitleDisplayMode(.inline)
    .searchable(text: $model.inboxSearchText, prompt: "Search conversations")
    .refreshable {
      await model.refreshInbox()
    }
    .safeAreaInset(edge: .top, spacing: 0) {
      if showsScopePicker || !activeFilterTokens.isEmpty {
        VStack(alignment: .leading, spacing: 10) {
          if showsScopePicker {
            InboxScopePicker(selectedScope: scope, onSelectScope: onSelectScope)
          }

          if !activeFilterTokens.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
              HStack(spacing: 8) {
                ForEach(activeFilterTokens) { token in
                  FilterTokenChip(token: token)
                }
              }
              .padding(.horizontal, 16)
            }
          }
        }
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
      }
    }
    .toolbar {
      ToolbarItem(placement: .topBarTrailing) {
        Menu {
          Picker("Sort By", selection: $model.inboxSortMode) {
            ForEach(InboxSortMode.allCases) { mode in
              Text(mode.title).tag(mode)
            }
          }

          Picker("Priority", selection: $model.inboxPriorityFilter) {
            ForEach(InboxPriorityFilter.allCases) { filter in
              Text(filter.title).tag(filter)
            }
          }

          Picker("Sentiment", selection: $model.inboxSentimentFilter) {
            ForEach(InboxSentimentFilter.allCases) { filter in
              Text(filter.title).tag(filter)
            }
          }

          if !model.availableInboxMetadataFilters.isEmpty {
            Menu("Metadata") {
              ForEach(model.availableInboxMetadataFilters) { section in
                Menu(section.title) {
                  Button {
                    model.setInboxMetadataFilter(nil, for: section.key)
                  } label: {
                    metadataMenuLabel(
                      "Any \(section.title)",
                      isSelected: model.selectedMetadataValue(for: section.key) == nil
                    )
                  }

                  ForEach(section.options) { option in
                    Button {
                      model.setInboxMetadataFilter(option.value, for: section.key)
                    } label: {
                      metadataMenuLabel(
                        option.title,
                        isSelected: model.selectedMetadataValue(for: section.key) == option.value
                      )
                    }
                  }
                }
              }
            }
          }

          Divider()

          Toggle("Hide Seen", isOn: $model.hideSeenConversations)
          Toggle("Hide Empty", isOn: $model.hideEmptyConversations)

          if model.hasActiveInboxFilters {
            Divider()

            Button("Clear Filters") {
              model.clearInboxFilters()
            }
          }
        } label: {
          Label("Filters", systemSymbol: .line3HorizontalDecreaseCircle)
        }
      }
    }
  }

  @ViewBuilder
  private func inboxList(conversations: [DashboardConversation]) -> some View {
    if navigationStyle == .splitView {
      List(selection: Binding<DashboardConversation.ID?>(
        get: { model.selectedConversationID },
        set: { selection in
          if let selection {
            model.selectConversation(selection)
          } else {
            model.selectedConversationID = nil
          }
        }
      )) {
        listSections(conversations: conversations)
      }
    } else {
      List {
        listSections(conversations: conversations)
      }
    }
  }

  @ViewBuilder
  private func listSections(conversations: [DashboardConversation]) -> some View {
    if conversations.isEmpty {
      ContentUnavailableView(
        "No conversations",
        systemImage: SFSymbol.bubbleLeftAndBubbleRight.rawValue,
        description: Text(emptyStateDescription)
      )
      .frame(maxWidth: .infinity)
      .listRowBackground(Color.clear)
    } else {
      ForEach(conversations) { conversation in
        row(for: conversation)
          .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
          .listRowBackground(Color.clear)
      }

      if model.isLoadingMoreConversations {
        HStack {
          Spacer()
          ProgressView("Loading more conversations…")
          Spacer()
        }
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
      } else if model.inboxNextCursor != nil {
        Color.clear
          .frame(height: 1)
          .listRowSeparator(.hidden)
          .listRowBackground(Color.clear)
          .onAppear {
            Task {
              await model.fetchMoreConversations()
            }
          }
      }
    }
  }

  @ViewBuilder
  private func row(for conversation: DashboardConversation) -> some View {
    rowContainer(for: conversation)
      .contentShape(.rect)
      .swipeActions(edge: .trailing, allowsFullSwipe: false) {
        Button(conversation.hasUnreadActivity ? "Seen" : "Unread") {
          Task {
            await updateConversation(conversation) {
              if conversation.hasUnreadActivity {
                await model.markSelectedConversationRead()
              } else {
                await model.markSelectedConversationUnread()
              }
            }
          }
        }
        .tint(.blue)

        Button(conversation.status == .resolved ? "Reopen" : "Resolve") {
          Task {
            await updateConversation(conversation) {
              if conversation.status == .resolved {
                await model.reopenSelectedConversation()
              } else {
                await model.resolveSelectedConversation()
              }
            }
          }
        }
        .tint(conversation.status == .resolved ? .indigo : .green)
      }
      .swipeActions(edge: .leading, allowsFullSwipe: false) {
        if conversation.isArchived {
          Button("Unarchive") {
            Task {
              await updateConversation(conversation) {
                await model.unarchiveSelectedConversation()
              }
            }
          }
          .tint(.indigo)
        } else {
          Button("Archive", role: .destructive) {
            Task {
              await updateConversation(conversation) {
                await model.archiveSelectedConversation()
              }
            }
          }
        }
      }
      .contextMenu {
        Button("Copy Preview") {
          copyText(rowSummary(for: conversation))
        }

        Button("Copy Conversation ID") {
          copyText(conversation.id)
        }

        if conversation.hasUnreadActivity {
          Button("Mark Seen") {
            Task {
              await updateConversation(conversation) {
                await model.markSelectedConversationRead()
              }
            }
          }
        } else {
          Button("Mark Unseen") {
            Task {
              await updateConversation(conversation) {
                await model.markSelectedConversationUnread()
              }
            }
          }
        }

        if conversation.status == .resolved {
          Button("Reopen") {
            Task {
              await updateConversation(conversation) {
                await model.reopenSelectedConversation()
              }
            }
          }
        } else {
          Button("Resolve") {
            Task {
              await updateConversation(conversation) {
                await model.resolveSelectedConversation()
              }
            }
          }
        }

        Button(conversation.status == .spam ? "Not Spam" : "Mark as Spam") {
          Task {
            await updateConversation(conversation) {
              await model.toggleSpamStateForSelectedConversation()
            }
          }
        }
      }
  }

  @ViewBuilder
  private func rowContainer(for conversation: DashboardConversation) -> some View {
    if navigationStyle == .splitView {
      InboxConversationRow(conversation: conversation)
        .equatable()
        .tag(Optional(conversation.id))
    } else {
      NavigationLink {
        ConversationDetailView(conversationID: conversation.id)
          .environment(model)
      } label: {
        InboxConversationRow(conversation: conversation)
          .equatable()
      }
      .buttonStyle(.plain)
    }
  }

  private func metadataMenuLabel(_ title: String, isSelected: Bool) -> some View {
    Group {
      if isSelected {
        Label(title, systemSymbol: .checkmark)
      } else {
        Text(title)
      }
    }
  }

  private var emptyStateDescription: String {
    if model.hasActiveInboxFilters {
      return "Try clearing filters or switching queue."
    }

    return "New activity in this queue will appear here."
  }

  private var activeFilterTokens: [ActiveInboxToken] {
    var tokens: [ActiveInboxToken] = []

    if model.inboxSortMode != .latestActivity {
      tokens.append(
        ActiveInboxToken(
          id: "sort",
          title: model.inboxSortMode.title,
          tint: .secondary
        ) {
          model.inboxSortMode = .latestActivity
        }
      )
    }

    if model.inboxPriorityFilter != .all {
      tokens.append(
        ActiveInboxToken(
          id: "priority",
          title: model.inboxPriorityFilter.title,
          tint: .orange
        ) {
          model.inboxPriorityFilter = .all
        }
      )
    }

    if model.inboxSentimentFilter != .all {
      tokens.append(
        ActiveInboxToken(
          id: "sentiment",
          title: model.inboxSentimentFilter.title,
          tint: .indigo
        ) {
          model.inboxSentimentFilter = .all
        }
      )
    }

    if model.hideSeenConversations {
      tokens.append(
        ActiveInboxToken(
          id: "hide-seen",
          title: "Unread only",
          tint: .blue
        ) {
          model.hideSeenConversations = false
        }
      )
    }

    if !model.hideEmptyConversations {
      tokens.append(
        ActiveInboxToken(
          id: "hide-empty",
          title: "Include empty",
          tint: .secondary
        ) {
          model.hideEmptyConversations = true
        }
      )
    }

    for section in model.availableInboxMetadataFilters {
      guard let value = model.selectedMetadataValue(for: section.key) else { continue }
      tokens.append(
        ActiveInboxToken(
          id: "metadata-\(section.id)",
          title: "\(section.title): \(value.dashboardDisplayText)",
          tint: .secondary
        ) {
          model.setInboxMetadataFilter(nil, for: section.key)
        }
      )
    }

    return tokens
  }

  private func updateConversation(
    _ conversation: DashboardConversation,
    action: @escaping @MainActor () async -> Void
  ) async {
    let previousSelection = model.selectedConversationID
    model.selectConversation(conversation.id)
    await action()

    if navigationStyle == .splitView,
       let previousSelection,
       previousSelection != conversation.id {
      model.selectConversation(previousSelection)
    }
  }

  private func rowSummary(for conversation: DashboardConversation) -> String {
    let summary = conversation.previewText.trimmingCharacters(in: .whitespacesAndNewlines)
    if !summary.isEmpty {
      return summary
    }

    return conversation.displayTitle
  }

  private func copyText(_ text: String) {
#if canImport(UIKit)
    UIPasteboard.general.string = text
#endif
  }
}

private extension InboxListView {
  var scope: InboxScope {
    scopeOverride ?? model.selectedInboxScope ?? .all
  }

  var visibleConversations: [DashboardConversation] {
    model.conversations(in: scope)
  }
}

private struct InboxConversationRow: View, Equatable {
  let conversation: DashboardConversation

  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      AvatarView(
        title: conversation.visitorDisplayName,
        subtitle: conversation.visitorSecondaryLine,
        imageURL: conversation.visitorAvatarURL,
        seed: conversation.visitorAvatarSeed,
        diameter: 42
      )

      VStack(alignment: .leading, spacing: 7) {
        HStack(alignment: .top, spacing: 10) {
          VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 7) {
              if conversation.hasUnreadActivity {
                Circle()
                  .fill(Color.accentColor)
                  .frame(width: 7, height: 7)
              }

              Text(conversation.visitorDisplayName)
                .font(.subheadline.weight(conversation.hasUnreadActivity ? .semibold : .medium))
                .foregroundStyle(.primary)
                .lineLimit(1)
            }

            if let conversationTitle {
              Text(conversationTitle)
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }

            if let summaryText {
              Text(summaryText)
                .font(.subheadline)
                .foregroundStyle(conversation.hasUnreadActivity ? .primary : .secondary)
                .lineLimit(2)
            }
          }

          Spacer(minLength: 0)

          HStack(spacing: 8) {
            if let priorityIndicator {
              Image(systemSymbol: priorityIndicator.symbol)
                .font(.caption.weight(.semibold))
                .foregroundStyle(priorityIndicator.tint)
            }

            Text(conversation.lastActivityRelativeText)
              .font(.caption.weight(.medium))
              .foregroundStyle(.secondary)
          }
        }

        if statusSummary != nil {
          HStack(spacing: 6) {
            if let statusSummary {
              MiniTag(title: statusSummary.title, tint: statusSummary.tint)
            }
          }
        }
      }
    }
    .padding(.vertical, 4)
  }

  private var statusSummary: (title: String, tint: Color)? {
    if conversation.isArchived {
      return ("Archived", .secondary)
    }

    if conversation.needsHumanIntervention {
      return ("Human", .orange)
    }

    if conversation.needsClarification {
      return ("Clarification", .indigo)
    }

    switch conversation.status {
    case .open:
      return nil
    case .resolved:
      return ("Resolved", .green)
    case .spam:
      return ("Spam", .red)
    }
  }

  private var priorityIndicator: (symbol: SFSymbol, tint: Color)? {
    switch conversation.priority {
    case .high:
      (.arrowUp, .orange)
    case .urgent:
      (.arrowUpCircleFill, .red)
    case .low:
      (.arrowDown, .secondary)
    case .normal:
      nil
    }
  }

  private var conversationTitle: String? {
    let title = conversation.displayTitle.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !title.isEmpty else { return nil }
    guard title.caseInsensitiveCompare(conversation.visitorDisplayName) != .orderedSame else { return nil }
    return title
  }

  private var summaryText: String? {
    let preview = conversation.previewText.trimmingCharacters(in: .whitespacesAndNewlines)
    if !preview.isEmpty {
      guard preview.caseInsensitiveCompare(conversationTitle ?? "") != .orderedSame else { return nil }
      return preview
    }

    guard conversationTitle == nil else { return nil }
    let fallbackTitle = conversation.displayTitle.trimmingCharacters(in: .whitespacesAndNewlines)
    return fallbackTitle.isEmpty ? nil : fallbackTitle
  }
}

private struct MiniTag: View {
  let title: String
  let tint: Color

  var body: some View {
    Text(title)
      .font(.caption.weight(.semibold))
      .foregroundStyle(tint)
      .padding(.horizontal, 10)
      .padding(.vertical, 5)
      .background(tint.opacity(0.12), in: Capsule())
  }
}

private struct InboxScopePicker: View {
  let selectedScope: InboxScope
  let onSelectScope: ((InboxScope) -> Void)?

  var body: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack(spacing: 8) {
        ForEach(InboxScope.allCases) { scope in
          Button {
            onSelectScope?(scope)
          } label: {
            Text(scope.title)
              .font(.footnote.weight(scope == selectedScope ? .semibold : .medium))
              .foregroundStyle(scope == selectedScope ? .primary : .secondary)
              .padding(.horizontal, 12)
              .padding(.vertical, 8)
              .background(
                scope == selectedScope
                  ? Color(uiColor: .secondarySystemBackground)
                  : Color(uiColor: .tertiarySystemBackground),
                in: Capsule()
              )
          }
          .buttonStyle(.plain)
        }
      }
      .padding(.horizontal, 16)
    }
  }
}

private struct ActiveInboxToken: Identifiable {
  let id: String
  let title: String
  let tint: Color
  let remove: () -> Void
}

private struct FilterTokenChip: View {
  let token: ActiveInboxToken

  var body: some View {
    Button(action: token.remove) {
      HStack(spacing: 6) {
        Text(token.title)
          .lineLimit(1)

        Image(systemSymbol: .xmark)
          .font(.caption2.weight(.bold))
      }
      .font(.footnote.weight(.medium))
      .foregroundStyle(token.tint)
      .padding(.horizontal, 12)
      .padding(.vertical, 8)
      .background(token.tint.opacity(0.12), in: Capsule())
    }
    .buttonStyle(.plain)
  }
}

private extension DashboardConversation.Priority {
  var priorityIndicatorSymbol: SFSymbol? {
    switch self {
    case .low:
      .arrowDownCircleFill
    case .normal:
      nil
    case .high:
      .exclamationmarkCircleFill
    case .urgent:
      .exclamationmarkTriangleFill
    }
  }

  var priorityIndicatorTint: Color {
    switch self {
    case .low:
      .secondary
    case .normal:
      .secondary
    case .high:
      .orange
    case .urgent:
      .red
    }
  }
}
