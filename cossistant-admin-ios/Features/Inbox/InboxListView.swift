import SwiftUI
import SFSafeSymbols
import CossistantAdmin

enum InboxNavigationStyle {
  case splitView
  case stack
}

struct InboxListView: View {
  @Environment(AdminAppModel.self) private var model

  let navigationStyle: InboxNavigationStyle
  let scopeOverride: InboxScope?

  init(
    navigationStyle: InboxNavigationStyle = .splitView,
    scopeOverride: InboxScope? = nil
  ) {
    self.navigationStyle = navigationStyle
    self.scopeOverride = scopeOverride
  }

  var body: some View {
    @Bindable var model = model

    Group {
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
          listSections
        }
      } else {
        List {
          listSections
        }
      }
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .background(Color(uiColor: .systemGroupedBackground))
    .navigationTitle(scope.title)
    .searchable(text: $model.inboxSearchText, prompt: "Search conversations")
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
  private var listSections: some View {
    if visibleConversations.isEmpty {
      ContentUnavailableView(
        "No conversations",
        systemImage: SFSymbol.bubbleLeftAndBubbleRight.rawValue,
        description: Text("Adjust filters or wait for new activity in this queue.")
      )
      .frame(maxWidth: .infinity)
      .listRowBackground(Color.clear)
    } else {
      ForEach(visibleConversations) { conversation in
        row(for: conversation)
          .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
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
      }

      if model.inboxNextCursor != nil, !model.isLoadingMoreConversations {
        HStack {
          Spacer()

          Button("Fetch More") {
            Task {
              await model.fetchMoreConversations()
            }
          }
          .buttonStyle(.bordered)

          Spacer()
        }
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
      }
    }
  }

  @ViewBuilder
  private func row(for conversation: DashboardConversation) -> some View {
    if navigationStyle == .splitView {
      InboxConversationRow(conversation: conversation)
        .tag(Optional(conversation.id))
    } else {
      NavigationLink {
        CompactConversationDetailView(conversationID: conversation.id)
          .environment(model)
      } label: {
        InboxConversationRow(conversation: conversation)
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
}

private extension InboxListView {
  var scope: InboxScope {
    scopeOverride ?? model.selectedInboxScope ?? .all
  }

  var visibleConversations: [DashboardConversation] {
    model.conversations(in: scope)
  }
}

private struct InboxConversationRow: View {
  let conversation: DashboardConversation

  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      AvatarView(
        title: conversation.visitorDisplayName,
        subtitle: conversation.visitorSecondaryLine,
        imageURL: conversation.visitorAvatarURL,
        diameter: 46
      )
      .overlay {
        if let statusOutlineTint {
          Circle()
            .strokeBorder(statusOutlineTint, lineWidth: 2)
        }
      }

      VStack(alignment: .leading, spacing: 8) {
        HStack(alignment: .top, spacing: 10) {
          VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 7) {
              if conversation.hasUnreadActivity {
                Circle()
                  .fill(Color.accentColor)
                  .frame(width: 8, height: 8)
              }

              Text(conversation.visitorDisplayName)
                .font(.headline.weight(conversation.hasUnreadActivity ? .semibold : .regular))
                .foregroundStyle(.primary)
                .lineLimit(1)
            }

            HStack(spacing: 6) {
              Text(conversation.displayTitle)
                .font(.subheadline.weight(conversation.hasUnreadActivity ? .medium : .regular))
                .foregroundStyle(conversation.hasUnreadActivity ? .primary : .secondary)
                .lineLimit(1)

              if let priorityIndicatorSymbol = conversation.priority.priorityIndicatorSymbol {
                Image(systemSymbol: priorityIndicatorSymbol)
                  .font(.caption.weight(.semibold))
                  .foregroundStyle(conversation.priority.priorityIndicatorTint)
              }
            }
          }

          Spacer(minLength: 0)

          VStack(alignment: .trailing, spacing: 3) {
            rowTimestamp(title: "Last", value: conversation.lastActivityRelativeText, emphasized: true)
            rowTimestamp(title: "Created", value: conversation.createdRelativeText, emphasized: false)
          }
        }

        Text(conversation.previewText)
          .font(.subheadline.weight(conversation.hasUnreadActivity ? .medium : .regular))
          .foregroundStyle(conversation.hasUnreadActivity ? .primary : .secondary)
          .lineLimit(2)

        if conversation.needsHumanIntervention
          || conversation.needsClarification
          || conversation.sentimentCategory != .unknown {
          HStack(spacing: 6) {
            if conversation.needsHumanIntervention {
              MiniTag(title: "Human", tint: .orange)
            } else if conversation.needsClarification {
              MiniTag(title: "Clarification", tint: .indigo)
            }

            if conversation.sentimentCategory != .unknown {
              MiniTag(title: conversation.sentimentCategory.label, tint: sentimentTint)
            }
          }
        }
      }
    }
    .padding(.vertical, 6)
  }

  private var statusOutlineTint: Color? {
    switch conversation.status {
    case .open:
      nil
    case .resolved:
      .green
    case .spam:
      .red
    }
  }

  private var sentimentTint: Color {
    switch conversation.sentimentCategory {
    case .positive:
      .green
    case .neutral:
      .secondary
    case .negative:
      .red
    case .unknown:
      .secondary
    }
  }

  private func rowTimestamp(title: String, value: String, emphasized: Bool) -> some View {
    HStack(spacing: 4) {
      Text(title)
        .font(.caption2.weight(.medium))
        .foregroundStyle(.tertiary)

      Text(value)
        .font(emphasized ? .caption.weight(.medium) : .caption2)
        .foregroundStyle(emphasized ? .secondary : .tertiary)
    }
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

private struct CompactConversationDetailView: View {
  @Environment(AdminAppModel.self) private var model

  let conversationID: DashboardConversation.ID

  var body: some View {
    ConversationDetailView()
      .environment(model)
      .task(id: conversationID) {
        model.selectConversation(conversationID)
        await model.loadSelectedConversation(force: true)
      }
  }
}
