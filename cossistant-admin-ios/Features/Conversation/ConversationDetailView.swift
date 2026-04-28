import SwiftUI
import UniformTypeIdentifiers
import SFSafeSymbols
#if canImport(QuickLook)
import QuickLook
#endif
#if canImport(UIKit)
import UIKit
#endif
import CossistantAdmin

struct ConversationDetailView: View {
  @Environment(AdminAppModel.self) private var model
  @State private var isShowingMetadata = false
  @State private var isShowingResolveFromFAQ = false
  let conversationID: DashboardConversation.ID?

  init(conversationID: DashboardConversation.ID? = nil) {
    self.conversationID = conversationID
  }

  private var activeConversationID: DashboardConversation.ID? {
    conversationID ?? model.selectedConversationID
  }

  private var activeConversation: DashboardConversation? {
    guard let activeConversationID else { return nil }
    return model.conversation(for: activeConversationID)
  }

  private var activeScreen: ConversationScreenModel? {
    guard let activeConversationID else { return nil }
    guard let screen = model.conversationScreen,
          screen.conversationID == activeConversationID else {
      return nil
    }
    return screen
  }

  private var isShowingRouteLoadingState: Bool {
    guard let conversationID else { return false }
    return model.selectedConversationID != conversationID
  }

  var body: some View {
    Group {
      if let conversation = activeConversation,
         let screen = activeScreen {
        ConversationTimelineView(
          conversation: conversation,
          screen: screen,
          onShowMetadata: {
            isShowingMetadata = true
          }
        )
        .id(conversation.id)
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle(navigationTitle(for: conversation))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .topBarTrailing) {
            actionsMenu(
              for: conversation,
              screen: screen
            )
          }
        }
        .sheet(isPresented: $isShowingMetadata) {
          ConversationMetadataSheet(
            conversation: conversation,
            screen: screen
          )
        }
        .sheet(isPresented: $isShowingResolveFromFAQ) {
          ConversationFAQPickerSheet(conversationID: conversation.id)
            .environment(model)
        }
      } else if isShowingRouteLoadingState || activeScreen?.isLoading == true {
        ProgressView("Loading conversation…")
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        ContentUnavailableView(
          "Choose a conversation",
          systemImage: SFSymbol.bubbleLeftAndBubbleRight.rawValue,
          description: Text("Select a conversation to view the chat, metadata, and actions.")
        )
      }
    }
    .task(id: conversationID) {
      guard let conversationID else { return }
      if model.selectedConversationID != conversationID {
        model.selectConversation(conversationID)
      }
      await model.loadConversation(conversationID)
    }
  }

  private func navigationTitle(for conversation: DashboardConversation) -> String {
    let title = conversation.visitorDisplayName.trimmingCharacters(in: .whitespacesAndNewlines)
    if !title.isEmpty {
      return title
    }

    return conversation.displayTitle
  }

  private func actionsMenu(
    for conversation: DashboardConversation,
    screen: ConversationScreenModel
  ) -> ConversationActionsMenu {
    let conversationID = conversation.id
    let toggleTranslations: () -> Void = {
      Task {
        await model.setShowMessageTranslations(!model.showTranslations)
      }
    }

    return ConversationActionsMenu(
      conversation: conversation,
      showDeveloperLogs: model.showDeveloperLogs,
      canUseMessageTranslations: model.canUseMessageTranslations,
      showTranslations: model.showTranslations,
      translationErrorMessage: screen.translationErrorMessage,
      isCopyingConversation: model.isCopyingConversationExport,
      onToggleDeveloperLogs: {
        model.showDeveloperLogs.toggle()
      },
      onToggleTranslations: toggleTranslations,
      onCopyConversation: {
        model.copyConversationMessages(conversationID)
      },
      onCopyFullLog: {
        model.copyConversationFullLog(conversationID)
      },
      onShowMetadata: {
        isShowingMetadata = true
      },
      onMarkSeen: {
        Task {
          await model.markConversationRead(conversationID)
        }
      },
      onMarkUnseen: {
        Task {
          await model.markConversationUnread(conversationID)
        }
      },
      onResolve: {
        Task {
          await model.resolveConversation(conversationID)
        }
      },
      onResolveFromFAQ: {
        isShowingResolveFromFAQ = true
      },
      onReopen: {
        Task {
          await model.reopenConversation(conversationID)
        }
      },
      onArchive: {
        Task {
          await model.archiveConversation(conversationID)
        }
      },
      onUnarchive: {
        Task {
          await model.unarchiveConversation(conversationID)
        }
      },
      onToggleSpam: {
        Task {
          await model.toggleSpamState(for: conversationID)
        }
      },
      onPauseConversationAI: { durationMinutes in
        Task {
          await model.pauseConversationAI(
            conversationID,
            durationMinutes: durationMinutes
          )
        }
      },
      onResumeConversationAI: {
        Task {
          await model.resumeConversationAI(conversationID)
        }
      }
    )
  }
}

private struct ConversationHeaderView: View {
  let conversation: DashboardConversation
  let screen: ConversationScreenModel
  let realtimeState: DashboardRealtimeAIProcessingState?
  let connectionState: DashboardRealtimeConnectionState
  let isTranslatingMessages: Bool
  let translationErrorMessage: String?
  let onShowMetadata: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack(alignment: .top, spacing: 14) {
        Button(action: onShowMetadata) {
          AvatarView(
            title: conversation.visitorDisplayName,
            subtitle: conversation.visitorSecondaryLine,
            imageURL: conversation.visitorAvatarURL,
            seed: conversation.visitorAvatarSeed,
            diameter: 46
          )
        }
        .buttonStyle(.plain)

        VStack(alignment: .leading, spacing: 6) {
          Button(action: onShowMetadata) {
            Text(primaryTitle)
              .font(.title3.weight(.semibold))
              .foregroundStyle(.primary)
              .frame(maxWidth: .infinity, alignment: .leading)
          }
          .buttonStyle(.plain)

          if let secondaryTitle {
            Button(action: onShowMetadata) {
              Text(secondaryTitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
          }

          HStack(spacing: 12) {
            HeaderMetaStat(
              symbol: .calendar,
              value: compactRelativeTime(conversation.createdRelativeText)
            )

            HeaderMetaStat(
              symbol: .clock,
              value: compactRelativeTime(conversation.lastActivityRelativeText)
            )
          }

          Button("Conversation Details", action: onShowMetadata)
            .font(.footnote.weight(.medium))
            .buttonStyle(.plain)
        }

        Spacer(minLength: 12)
      }

      if !statusBadges.isEmpty {
        ScrollView(.horizontal, showsIndicators: false) {
          HStack(spacing: 8) {
            ForEach(statusBadges) { badge in
              HeaderBadge(title: badge.title, tint: badge.tint)
            }
          }
        }
      }

      if isTranslatingMessages {
        InlineStatusMessage(
          text: "Updating translations…",
          tint: .indigo,
          symbol: .globe
        )
      }

      if let translationErrorMessage, !translationErrorMessage.isEmpty {
        InlineStatusMessage(
          text: translationErrorMessage,
          tint: .orange,
          symbol: .exclamationmarkTriangle
        )
      }
    }
    .padding(16)
    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    .padding(.horizontal, 12)
    .padding(.top, 12)
  }

  private var primaryTitle: String {
    let title = conversation.visitorDisplayName.trimmingCharacters(in: .whitespacesAndNewlines)
    if !title.isEmpty {
      return title
    }

    return conversation.displayTitle
  }

  private var secondaryTitle: String? {
    let title = conversation.displayTitle.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !title.isEmpty else { return nil }
    guard title.caseInsensitiveCompare(primaryTitle) != .orderedSame else { return nil }
    return title
  }

  private var statusBadges: [HeaderBadgeItem] {
    var badges: [HeaderBadgeItem] = []

    if conversation.isArchived {
      badges.append(HeaderBadgeItem(title: "Archived", tint: .secondary))
    }

    if conversation.hasUnreadActivity {
      badges.append(HeaderBadgeItem(title: "Unread", tint: .blue))
    }

    switch conversation.status {
    case .open:
      break
    case .resolved:
      badges.append(HeaderBadgeItem(title: "Resolved", tint: .green))
    case .spam:
      badges.append(HeaderBadgeItem(title: "Spam", tint: .red))
    }

    if conversation.needsHumanIntervention {
      badges.append(HeaderBadgeItem(title: "Human", tint: .orange))
    } else if conversation.needsClarification {
      badges.append(HeaderBadgeItem(title: "Clarification", tint: .indigo))
    }

    switch conversation.priority {
    case .high:
      badges.append(HeaderBadgeItem(title: "High Priority", tint: .orange))
    case .urgent:
      badges.append(HeaderBadgeItem(title: "Urgent", tint: .red))
    case .low, .normal:
      break
    }

    if let realtimeState {
      badges.append(HeaderBadgeItem(title: realtimeState.phaseDisplayTitle, tint: .indigo))
    }

    switch connectionState {
    case .connected:
      badges.append(HeaderBadgeItem(title: "Live", tint: .green))
    case .connecting:
      badges.append(HeaderBadgeItem(title: "Connecting", tint: .blue))
    case .disconnected:
      break
    case .failed:
      badges.append(HeaderBadgeItem(title: "Realtime Error", tint: .orange))
    }

    return badges
  }

  private func compactRelativeTime(_ value: String) -> String {
    value
      .replacingOccurrences(of: " ago", with: "")
      .replacingOccurrences(of: "just now", with: "now")
      .replacingOccurrences(of: " mins", with: "m")
      .replacingOccurrences(of: " min", with: "m")
      .replacingOccurrences(of: " hrs", with: "h")
      .replacingOccurrences(of: " hr", with: "h")
      .replacingOccurrences(of: " days", with: "d")
      .replacingOccurrences(of: " day", with: "d")
      .replacingOccurrences(of: " weeks", with: "w")
      .replacingOccurrences(of: " week", with: "w")
      .replacingOccurrences(of: " months", with: "mo")
      .replacingOccurrences(of: " month", with: "mo")
      .replacingOccurrences(of: " years", with: "y")
      .replacingOccurrences(of: " year", with: "y")
      .replacingOccurrences(of: " ", with: "")
  }
}

private struct HeaderBadgeItem: Identifiable {
  let title: String
  let tint: Color

  var id: String { title }
}

private struct HeaderBadge: View {
  let title: String
  let tint: Color

  var body: some View {
    Text(title)
      .font(.caption.weight(.semibold))
      .foregroundStyle(tint)
      .padding(.horizontal, 10)
      .padding(.vertical, 6)
      .background(tint.opacity(0.12), in: Capsule())
  }
}

private struct InlineStatusMessage: View {
  let text: String
  let tint: Color
  let symbol: SFSymbol

  var body: some View {
    HStack(spacing: 8) {
      Image(systemSymbol: symbol)
      Text(text)
        .lineLimit(2)
    }
    .font(.footnote)
    .foregroundStyle(tint)
    .padding(.horizontal, 12)
    .padding(.vertical, 10)
    .background(tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
  }
}

private struct HeaderMetaStat: View {
  let symbol: SFSymbol
  let value: String

  var body: some View {
    HStack(spacing: 5) {
      Image(systemSymbol: symbol)
      Text(value)
    }
    .font(.footnote)
    .foregroundStyle(.secondary)
  }
}

private struct ConversationActionsMenu: View {
  let conversation: DashboardConversation
  let showDeveloperLogs: Bool
  let canUseMessageTranslations: Bool
  let showTranslations: Bool
  let translationErrorMessage: String?
  let isCopyingConversation: Bool
  let onToggleDeveloperLogs: () -> Void
  let onToggleTranslations: () -> Void
  let onCopyConversation: () -> Void
  let onCopyFullLog: () -> Void
  let onShowMetadata: () -> Void
  let onMarkSeen: () -> Void
  let onMarkUnseen: () -> Void
  let onResolve: () -> Void
  let onResolveFromFAQ: () -> Void
  let onReopen: () -> Void
  let onArchive: () -> Void
  let onUnarchive: () -> Void
  let onToggleSpam: () -> Void
  let onPauseConversationAI: (Int) -> Void
  let onResumeConversationAI: () -> Void

  var body: some View {
    Menu {
      Section("Conversation") {
        Button("Conversation Details", action: onShowMetadata)

        if conversation.hasUnreadActivity {
          Button("Mark Seen", action: onMarkSeen)
        } else {
          Button("Mark Unseen", action: onMarkUnseen)
        }

        if conversation.status == .resolved {
          Button("Reopen", action: onReopen)
        } else {
          Button("Resolve", action: onResolve)
        }

        Button("Resolve from FAQ", action: onResolveFromFAQ)

        Button(conversation.status == .spam ? "Not Spam" : "Mark as Spam", action: onToggleSpam)

        if conversation.isArchived {
          Button("Unarchive", action: onUnarchive)
        } else {
          Button("Archive", role: .destructive, action: onArchive)
        }
      }

      Section("AI") {
        if conversation.aiPausedUntil == nil {
          Button("Pause AI for 10-min") {
            onPauseConversationAI(10)
          }

          Button("Pause AI for 1-hour") {
            onPauseConversationAI(60)
          }

          Button("Pause AI until further notice") {
            onPauseConversationAI(60 * 24 * 365 * 100)
          }
        } else {
          Button("Resume AI Answers", action: onResumeConversationAI)
        }
      }

      Section("Tools") {
        Button(isCopyingConversation ? "Copying…" : "Copy Conversation", action: onCopyConversation)
        Button("Copy Full Dev Log", action: onCopyFullLog)

        Button(showDeveloperLogs ? "Hide Console Logs" : "Show Console Logs", action: onToggleDeveloperLogs)

        if canUseMessageTranslations || showTranslations || translationErrorMessage != nil {
          Button(showTranslations ? "Hide Translations" : "Show Translations", action: onToggleTranslations)
        }
      }
    } label: {
      Image(systemSymbol: .ellipsisCircle)
        .font(.title3)
    }
  }
}

private struct ConversationTimelineView: View {
  @Environment(AdminAppModel.self) private var model
  let conversation: DashboardConversation
  let screen: ConversationScreenModel
  let onShowMetadata: () -> Void

  private var conversationID: DashboardConversation.ID {
    screen.conversationID
  }

  private var renderables: [DashboardConversationTimelineRenderable] {
    DashboardConversationTimelinePresentation.build(
      items: screen.timeline,
      includeDeveloperLogs: model.showDeveloperLogs
    )
  }

  private var isShowingInitialLoadingState: Bool {
    screen.isLoading && renderables.isEmpty
  }

  private var isShowingFailedState: Bool {
    screen.loadErrorMessage != nil && renderables.isEmpty && !screen.isLoading
  }

  private var isShowingEmptyState: Bool {
    !screen.isLoading
      && screen.loadErrorMessage == nil
      && renderables.isEmpty
  }

  var body: some View {
    Group {
      if isShowingInitialLoadingState {
        ContentUnavailableView {
          ProgressView("Loading conversation…")
        } description: {
          Text("Fetching the chat timeline and conversation details.")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else if isShowingFailedState {
        ContentUnavailableView(
          "Couldn’t Load Conversation",
          systemImage: SFSymbol.exclamationmarkTriangle.rawValue,
          description: Text(screen.loadErrorMessage ?? "Something went wrong while loading this conversation.")
        )
        .overlay(alignment: .bottom) {
          Button("Retry") {
            Task {
              await model.loadConversation(conversationID, force: true)
            }
          }
          .buttonStyle(.borderedProminent)
          .padding(.bottom, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else if isShowingEmptyState {
        ContentUnavailableView(
          "No Messages Yet",
          systemImage: SFSymbol.bubbleLeft.rawValue,
          description: Text("This conversation does not have any timeline activity yet.")
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        ScrollViewReader { proxy in
          ScrollView {
            LazyVStack(spacing: 16) {
              ConversationHeaderView(
                conversation: conversation,
                screen: screen,
                realtimeState: model.conversationAIState(for: conversationID),
                connectionState: model.realtimeConnectionState,
                isTranslatingMessages: screen.isTranslatingMessages,
                translationErrorMessage: screen.translationErrorMessage,
                onShowMetadata: onShowMetadata
              )

              if screen.timelineCursor != nil {
                Button {
                  Task {
                    await model.loadMoreTimeline(for: conversationID)
                  }
                } label: {
                  if screen.isLoadingMoreTimeline {
                    ProgressView("Loading older messages…")
                  } else {
                    Text("Load older messages")
                  }
                }
                .buttonStyle(.bordered)
                .padding(.top, 8)
              }

              if let aiState = model.conversationAIState(for: conversationID) {
                StatusCardView(
                  title: aiState.phaseDisplayTitle,
                  message: aiState.statusText,
                  symbol: .sparklesRectangleStack
                )
              }

              if let typingPayload = model.conversationTypingPayload(for: conversationID) {
                StatusCardView(
                  title: "Visitor typing",
                  message: typingPayload.visitorPreview ?? "A draft is in progress",
                  symbol: .ellipsisBubble
                )
              }

              ForEach(renderables) { renderable in
                ConversationTimelineRenderableView(
                  renderable: renderable,
                  conversation: conversation,
                  screen: screen,
                  showTranslations: model.showTranslations
                )
              }

              Color.clear
                .frame(height: 1)
                .id("conversation-bottom")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
          }
          .defaultScrollAnchor(.bottom)
          .scrollDismissesKeyboard(.interactively)
          .refreshable {
            await model.loadConversation(conversationID, force: true)
          }
          .safeAreaInset(edge: .bottom) {
            ConversationComposerBar(
              draftText: Binding(
                get: { screen.composerDraftText },
                set: { screen.composerDraftText = $0 }
              ),
              visibility: Binding(
                get: { screen.composerVisibility },
                set: { screen.composerVisibility = $0 }
              ),
              canUseOpenAIReplyDrafts: model.canUseOpenAIReplyDrafts,
              canUseTranslationPreview: model.canUseConversationDraftTranslation,
              isGeneratingReplyDraft: screen.isGeneratingReplyDraft,
              replyDraftErrorMessage: screen.replyDraftErrorMessage,
              onGenerateReplyDraft: { draft in
                await model.generateReplyDraft(from: draft, for: conversationID)
              },
              onPreviewTranslation: { text in
                try await model.translateConversationDraftPreview(text)
              },
              onSend: { text, visibility, attachments in
                await model.sendMessage(
                  in: conversationID,
                  text: text,
                  visibility: visibility,
                  attachments: attachments
                )
              },
              onTypingChanged: { isTyping, preview in
                await model.setTypingStateForConversation(
                  conversationID,
                  isTyping: isTyping,
                  preview: preview
                )
              }
            )
            .background(.ultraThinMaterial)
          }
          .onChange(of: screen.timeline.count) {
            withAnimation(.easeOut(duration: 0.2)) {
              proxy.scrollTo("conversation-bottom", anchor: .bottom)
            }
          }
        }
      }
    }
  }
}

private struct ConversationTimelineRenderableView: View {
  let renderable: DashboardConversationTimelineRenderable
  let conversation: DashboardConversation
  let screen: ConversationScreenModel
  let showTranslations: Bool

  var body: some View {
    switch renderable {
    case .day(let marker):
      HStack(spacing: 10) {
        Rectangle()
          .fill(Color(uiColor: .separator))
          .frame(height: 1)

        Text(marker.date.formatted(DashboardFormatters.shortDate))
          .font(.caption.weight(.semibold))
          .foregroundStyle(.secondary)
          .padding(.horizontal, 12)
          .padding(.vertical, 7)
          .background(.thinMaterial, in: Capsule())

        Rectangle()
          .fill(Color(uiColor: .separator))
          .frame(height: 1)
      }
      .frame(maxWidth: .infinity)

    case .group(let group):
      switch group.style {
      case .message:
        ConversationBubbleGroupView(
          group: group,
          conversation: conversation,
          screen: screen,
          showTranslations: showTranslations
        )
      case .publicActivity:
        ConversationActivityGroupView(group: group)
      case .developerLog:
        ConversationDeveloperLogGroupView(group: group)
      }
    }
  }
}

private struct ConversationBubbleGroupView: View {
  @Environment(AdminAppModel.self) private var model

  let group: DashboardConversationTimelineGroup
  let conversation: DashboardConversation
  let screen: ConversationScreenModel
  let showTranslations: Bool

  private var isOutgoing: Bool {
    group.sender.kind == .human || group.sender.kind == .ai
  }

  var body: some View {
    HStack(alignment: .bottom, spacing: 10) {
      if isOutgoing {
        Spacer(minLength: 44)
      } else {
        avatar
      }

      VStack(alignment: isOutgoing ? .trailing : .leading, spacing: 8) {
        if shouldShowSenderName {
          Text(senderName)
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
        }

        ForEach(Array(group.items.enumerated()), id: \.element.id) { index, item in
          MessageBubbleCard(
            item: item,
            role: bubbleRole(for: item),
            translation: showTranslations ? screen.translatedMessagesByID[item.id] : nil,
            isLast: index == group.items.count - 1
          )
        }

        if let lastItem = group.items.last {
          Text(lastItem.createdTimeText)
            .font(.caption2)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
        }
      }
      .frame(maxWidth: 420, alignment: isOutgoing ? .trailing : .leading)

      if !isOutgoing {
        Spacer(minLength: 44)
      }
    }
  }

  @ViewBuilder
  private var avatar: some View {
    AvatarView(
      title: senderName,
      subtitle: conversation.visitorSecondaryLine,
      imageURL: screen.visitor?.contact?.image ?? conversation.visitorAvatarURL,
      seed: senderSeed,
      diameter: 32
    )
  }

  private var shouldShowSenderName: Bool {
    group.sender.kind == .ai || group.sender.kind == .human
  }

  private var senderName: String {
    switch group.sender.kind {
    case .visitor:
      screen.visitor?.contact?.displayName
        ?? conversation.visitorDisplayName
    case .human:
      model.website?.availableHumanAgents.first(where: { $0.id == group.sender.id })?.displayName ?? "Team"
    case .ai:
      model.website?.availableAIAgents.first(where: { $0.id == group.sender.id })?.displayName ?? "AI"
    case .system:
      "System"
    }
  }

  private var senderSeed: String {
    switch group.sender.kind {
    case .visitor:
      screen.visitor?.contact?.avatarSeed ?? conversation.visitorAvatarSeed
    case .human, .ai, .system:
      group.sender.id
    }
  }

  private func bubbleRole(for item: DashboardTimelineItem) -> MessageBubbleCard.Role {
    switch group.sender.kind {
    case .visitor:
      .incoming
    case .human:
      .outgoing
    case .ai:
      .ai
    case .system:
      .incoming
    }
  }
}

private struct MessageBubbleCard: View {
  enum Role {
    case incoming
    case outgoing
    case ai
  }

  let item: DashboardTimelineItem
  let role: Role
  let translation: DashboardMessageTranslation?
  let isLast: Bool

  @Environment(\.openURL) private var openURL
  @State private var previewedImageURL: URL?
  @State private var previewedFile: PreviewedConversationFile?
  @State private var isLoadingPreviewFile = false

  var body: some View {
    VStack(alignment: role == .incoming ? .leading : .trailing, spacing: 8) {
      VStack(alignment: .leading, spacing: 10) {
        if let text = item.renderedText, !text.isEmpty {
          Text(text)
            .foregroundStyle(foregroundStyle)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
        }

        if !item.imageParts.isEmpty {
          imageAttachments
        }

        if !item.fileParts.isEmpty {
          fileAttachments
        }

        if let translatedText {
          Divider()
            .overlay(.white.opacity(role == .incoming ? 0.08 : 0.18))

          VStack(alignment: .leading, spacing: 4) {
            Text("Translation")
              .font(.caption2.weight(.semibold))
              .foregroundStyle(foregroundStyle.opacity(role == .incoming ? 0.68 : 0.82))

            Text(translatedText)
              .font(.footnote)
              .foregroundStyle(foregroundStyle.opacity(role == .incoming ? 0.88 : 1))
              .textSelection(.enabled)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
      }
      .padding(.horizontal, 14)
      .padding(.vertical, 11)
      .background(backgroundView)
      .clipShape(.rect(cornerRadius: 22))
      .overlay {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
          .strokeBorder(strokeColor, lineWidth: role == .incoming ? 0.5 : 0)
      }
      .contextMenu {
        if let text = item.renderedText, !text.isEmpty {
          Button("Copy Text") {
            copyTextToPasteboard(text)
          }
        }

        if let translatedText {
          Button("Copy Translation") {
            copyTextToPasteboard(translatedText)
          }
        }

        Button("Copy Timestamp") {
          copyTextToPasteboard(item.createdTimeText)
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: role == .incoming ? .leading : .trailing)
    .fullScreenCover(item: $previewedImageURL) { imageURL in
      ConversationImageViewerView(
        url: imageURL,
        filename: currentPreviewImageName
      )
    }
    .sheet(item: $previewedFile) { file in
      ConversationFilePreviewSheet(file: file)
    }
  }

  private var foregroundStyle: Color {
    switch role {
    case .incoming:
      .primary
    case .outgoing, .ai:
      .white
    }
  }

  @ViewBuilder
  private var backgroundView: some View {
    switch role {
    case .incoming:
      Color(uiColor: .secondarySystemBackground)
    case .outgoing:
      LinearGradient(colors: [.blue, .cyan], startPoint: .topLeading, endPoint: .bottomTrailing)
    case .ai:
      LinearGradient(colors: [.indigo, .blue], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
  }

  private var shadowColor: Color {
    switch role {
    case .incoming:
      .black.opacity(0.04)
    case .outgoing, .ai:
      .black.opacity(0.10)
    }
  }

  private var strokeColor: Color {
    switch role {
    case .incoming:
      Color(uiColor: .separator).opacity(0.3)
    case .outgoing, .ai:
      .clear
    }
  }

  private var translatedText: String? {
    let original = item.renderedText?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    let translated = translation?.text.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

    guard !translated.isEmpty else { return nil }
    guard translated.caseInsensitiveCompare(original) != .orderedSame else { return nil }
    return translated
  }

  private var imageAttachments: some View {
    VStack(alignment: .leading, spacing: 8) {
      ForEach(Array(item.imageParts.enumerated()), id: \.offset) { _, imagePart in
        ConversationImageAttachmentView(
          imagePart: imagePart,
          placeholderTint: foregroundStyle.opacity(role == .incoming ? 0.16 : 0.22),
          onOpenImage: {
            previewedImageURL = $0
          }
        )
      }
    }
  }

  private var fileAttachments: some View {
    VStack(alignment: .leading, spacing: 8) {
      ForEach(Array(item.fileParts.enumerated()), id: \.offset) { _, filePart in
        ConversationFileAttachmentView(
          filePart: filePart,
          foregroundStyle: foregroundStyle,
          backgroundOpacity: role == .incoming ? 0.06 : 0.14,
          isLoadingPreview: isLoadingPreviewFile,
          onOpenFile: { file in
            previewedFile = file
            isLoadingPreviewFile = false
          },
          onLoadingStateChange: { isLoadingPreviewFile = $0 },
          onFallbackOpenURL: { openURL($0) }
        )
      }
    }
  }

  private var currentPreviewImageName: String? {
    guard let previewedImageURL else { return nil }
    return item.imageParts.first(where: { $0.url == previewedImageURL.absoluteString })?.filename
  }

}

extension URL: @retroactive Identifiable {
  public var id: String { absoluteString }
}

private struct ConversationImageAttachmentView: View {
  let imagePart: DashboardTimelineImagePart
  let placeholderTint: Color
  let onOpenImage: (URL) -> Void

  private static let defaultRatio: CGFloat = 4 / 3
  private static let maxSize = CGSize(width: 220, height: 180)

  var body: some View {
    if let imageURL = URL(string: imagePart.url) {
      Button {
        onOpenImage(imageURL)
      } label: {
        AsyncImage(url: imageURL, transaction: Transaction(animation: nil)) { phase in
          switch phase {
          case .success(let image):
            image
              .resizable()
              .aspectRatio(contentMode: .fit)
              .frame(width: displaySize.width, height: displaySize.height)
          case .failure:
            attachmentPlaceholder(symbol: .photo)
          default:
            attachmentPlaceholder(symbol: .photo)
              .overlay {
                ProgressView()
              }
          }
        }
        .frame(width: displaySize.width, height: displaySize.height)
        .background(placeholderTint, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .clipShape(.rect(cornerRadius: 16))
      }
      .buttonStyle(.plain)
    }
  }

  private var displaySize: CGSize {
    let ratio = imageRatio
    guard ratio.isFinite, ratio > 0 else { return Self.maxSize }

    let maxWidth = Self.maxSize.width
    let maxHeight = Self.maxSize.height
    let computedHeight = maxWidth / ratio

    if computedHeight <= maxHeight {
      return CGSize(width: maxWidth, height: computedHeight)
    }

    return CGSize(width: maxHeight * ratio, height: maxHeight)
  }

  private var imageRatio: CGFloat {
    guard let width = imagePart.width,
          let height = imagePart.height,
          width > 0,
          height > 0 else {
      return Self.defaultRatio
    }

    return CGFloat(width) / CGFloat(height)
  }

  private func attachmentPlaceholder(symbol: SFSymbol) -> some View {
    RoundedRectangle(cornerRadius: 16, style: .continuous)
      .fill(placeholderTint)
      .overlay {
        Image(systemSymbol: symbol)
          .foregroundStyle(.secondary)
      }
  }
}

private struct ConversationFileAttachmentView: View {
  let filePart: DashboardTimelineFilePart
  let foregroundStyle: Color
  let backgroundOpacity: Double
  let isLoadingPreview: Bool
  let onOpenFile: (PreviewedConversationFile) -> Void
  let onLoadingStateChange: (Bool) -> Void
  let onFallbackOpenURL: (URL) -> Void

  var body: some View {
    if let fileURL = URL(string: filePart.url) {
      Button {
        Task {
          await previewFile(from: fileURL)
        }
      } label: {
        HStack(spacing: 10) {
          Image(systemSymbol: .document)
            .font(.headline)
            .foregroundStyle(foregroundStyle)

          VStack(alignment: .leading, spacing: 2) {
            Text(filePart.filename ?? "Attachment")
              .fixedSize(horizontal: false, vertical: true)

            Text(filePart.mediaType)
              .font(.caption)
              .foregroundStyle(foregroundStyle.opacity(0.78))
              .fixedSize(horizontal: false, vertical: true)
          }

          Spacer(minLength: 8)

          if isLoadingPreview {
            ProgressView()
              .controlSize(.small)
          } else {
            Image(systemSymbol: .arrowUpRightSquare)
              .font(.caption)
              .foregroundStyle(foregroundStyle)
          }
        }
        .padding(10)
        .background(
          .white.opacity(backgroundOpacity),
          in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
      }
      .buttonStyle(.plain)
      .foregroundStyle(foregroundStyle)
      .contextMenu {
        Button("Open Externally") {
          onFallbackOpenURL(fileURL)
        }

        Button("Copy Link") {
          copyTextToPasteboard(fileURL.absoluteString)
        }
      }
    }
  }

  @MainActor
  private func previewFile(from remoteURL: URL) async {
    guard !isLoadingPreview else { return }
    onLoadingStateChange(true)
    defer { onLoadingStateChange(false) }

    do {
      let (temporaryURL, _) = try await URLSession.shared.download(from: remoteURL)
      let localURL = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString)
        .appendingPathExtension(remoteURL.pathExtension)

      try? FileManager.default.removeItem(at: localURL)
      try FileManager.default.moveItem(at: temporaryURL, to: localURL)

      onOpenFile(
        PreviewedConversationFile(
          url: localURL,
          title: filePart.filename ?? remoteURL.lastPathComponent
        )
      )
    } catch {
      onFallbackOpenURL(remoteURL)
    }
  }
}

private struct PreviewedConversationFile: Identifiable {
  let url: URL
  let title: String

  var id: String { url.path }
}

private struct ConversationImageViewerView: View {
  let url: URL
  let filename: String?

  @Environment(\.dismiss) private var dismiss
  @State private var dismissOffset: CGFloat = 0

  private var backgroundOpacity: Double {
    max(0.3, 1 - Double(dismissOffset) / 300)
  }

  var body: some View {
    ZStack {
      Color.black
        .opacity(backgroundOpacity)
        .ignoresSafeArea()
        .onTapGesture {
          dismiss()
        }

      AsyncImage(url: url, transaction: Transaction(animation: nil)) { phase in
        switch phase {
        case .success(let image):
          image
            .resizable()
            .aspectRatio(contentMode: .fit)
            .padding(.horizontal, 4)
        case .failure:
          VStack(spacing: 12) {
            Image(systemSymbol: .photo)
              .font(.largeTitle)
              .foregroundStyle(.white.opacity(0.5))

            Text(filename ?? "Image")
              .font(.subheadline)
              .foregroundStyle(.white.opacity(0.7))
          }
        default:
          ProgressView()
            .tint(.white)
            .scaleEffect(1.2)
        }
      }
      .offset(y: dismissOffset)
      .gesture(dismissDrag)

      VStack {
        HStack {
          Spacer()

          Button {
            dismiss()
          } label: {
            Image(systemSymbol: .xmark)
              .font(.system(size: 20, weight: .bold))
              .foregroundStyle(.white, .black.opacity(0.6))
              .padding(10)
              .background(Color.black.opacity(0.7))
              .clipShape(.circle)
          }
          .buttonStyle(.plain)
          .padding(20)
        }

        Spacer()
      }
    }
  }

  private var dismissDrag: some Gesture {
    DragGesture()
      .onChanged { value in
        dismissOffset = max(0, value.translation.height)
      }
      .onEnded { value in
        if dismissOffset > 120 || value.predictedEndTranslation.height > 300 {
          dismiss()
        } else {
          withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            dismissOffset = 0
          }
        }
      }
  }
}

private struct ConversationFilePreviewSheet: View {
  let file: PreviewedConversationFile

  var body: some View {
#if canImport(QuickLook) && canImport(UIKit)
    QuickLookPreview(file: file)
#else
    Text(file.title)
#endif
  }
}

private func copyTextToPasteboard(_ text: String) {
#if canImport(UIKit)
  UIPasteboard.general.string = text
#endif
}

#if canImport(QuickLook) && canImport(UIKit)
private struct QuickLookPreview: UIViewControllerRepresentable {
  let file: PreviewedConversationFile

  func makeCoordinator() -> Coordinator {
    Coordinator(file: file)
  }

  func makeUIViewController(context: Context) -> QLPreviewController {
    let controller = QLPreviewController()
    controller.dataSource = context.coordinator
    controller.title = file.title
    return controller
  }

  func updateUIViewController(_ uiViewController: QLPreviewController, context: Context) {
    context.coordinator.file = file
    uiViewController.reloadData()
    uiViewController.title = file.title
  }

  final class Coordinator: NSObject, QLPreviewControllerDataSource {
    var file: PreviewedConversationFile

    init(file: PreviewedConversationFile) {
      self.file = file
    }

    func numberOfPreviewItems(in controller: QLPreviewController) -> Int {
      1
    }

    func previewController(
      _ controller: QLPreviewController,
      previewItemAt index: Int
    ) -> QLPreviewItem {
      file.url as NSURL
    }
  }
}
#endif

private struct ConversationActivityGroupView: View {
  let group: DashboardConversationTimelineGroup

  var body: some View {
    VStack(spacing: 8) {
      ForEach(group.items) { item in
        Text(DashboardConversationTimelinePresentation.activitySummary(for: item))
          .font(.caption.weight(.medium))
          .foregroundStyle(.secondary)
          .padding(.horizontal, 14)
          .padding(.vertical, 9)
          .background(.thinMaterial, in: Capsule())
          .contextMenu {
            Button("Copy Activity") {
#if canImport(UIKit)
              UIPasteboard.general.string = DashboardConversationTimelinePresentation.activitySummary(for: item)
#endif
            }
          }
      }
    }
    .frame(maxWidth: .infinity)
  }
}

private struct ConversationDeveloperLogGroupView: View {
  let group: DashboardConversationTimelineGroup

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Label("Console Log", systemSymbol: .appleTerminal)
        .font(.caption.weight(.semibold))
        .foregroundStyle(.secondary)

      ForEach(group.items) { item in
        VStack(alignment: .leading, spacing: 6) {
          Text(item.toolDisplayName ?? "Tool")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)

          Text(item.toolSummary ?? item.previewText)
            .font(.footnote.monospaced())
            .foregroundStyle(.primary)

          Text(item.createdTimeText)
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .contextMenu {
          Button("Copy Log Entry") {
#if canImport(UIKit)
            UIPasteboard.general.string = item.toolSummary ?? item.previewText
#endif
          }
        }
      }
    }
    .padding(14)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Color(uiColor: .tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
  }
}

private struct StatusCardView: View {
  let title: String
  let message: String
  let symbol: SFSymbol

  var body: some View {
    HStack(spacing: 10) {
      Image(systemSymbol: symbol)
        .foregroundStyle(.indigo)

      VStack(alignment: .leading, spacing: 2) {
        Text(title)
          .font(.subheadline.weight(.semibold))

        Text(message)
          .font(.footnote)
          .foregroundStyle(.secondary)
      }

      Spacer()
    }
    .padding(14)
    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
  }
}

private struct ConversationComposerBar: View {
  @Binding var draftText: String
  @Binding var visibility: DashboardTimelineItemVisibility
  let canUseOpenAIReplyDrafts: Bool
  let canUseTranslationPreview: Bool
  let isGeneratingReplyDraft: Bool
  let replyDraftErrorMessage: String?
  let onGenerateReplyDraft: @MainActor @Sendable (String) async -> String?
  let onPreviewTranslation: @MainActor @Sendable (String) async throws -> DashboardMessageTranslation
  let onSend: @MainActor @Sendable (String, DashboardTimelineItemVisibility, [DashboardComposerAttachment]) async -> Void
  let onTypingChanged: @MainActor @Sendable (Bool, String?) async -> Void

  @State private var attachments: [DashboardComposerAttachment] = []
  @State private var attachmentErrorMessage: String?
  @State private var isImportingAttachments = false
  @State private var isSending = false
  @State private var isShowingTranslationPreview = false
  @State private var isPreviewingTranslation = false
  @State private var translationPreview: DashboardMessageTranslation?
  @State private var translationPreviewErrorMessage: String?

  var body: some View {
    VStack(spacing: 10) {
      HStack(spacing: 10) {
        Menu {
          Picker("Visibility", selection: $visibility) {
            Text("Reply").tag(DashboardTimelineItemVisibility.public)
            Text("Note").tag(DashboardTimelineItemVisibility.private)
          }
        } label: {
          ComposerModeChip(visibility: visibility)
        }
        .buttonStyle(.plain)

        if visibility == .public, canUseOpenAIReplyDrafts {
          Button {
            Task {
              await generateReplyDraft()
            }
          } label: {
            Label(
              isGeneratingReplyDraft ? "Drafting…" : "Draft with AI",
              systemSymbol: .sparklesRectangleStack
            )
          }
          .font(.footnote.weight(.medium))
          .buttonStyle(.bordered)
          .disabled(isGeneratingReplyDraft || trimmedDraftText.isEmpty || isSending)
        }

        if canUseTranslationPreview {
          Button {
            Task {
              await previewTranslation()
            }
          } label: {
            Image(systemSymbol: .globe)
              .font(.footnote.weight(.semibold))
          }
          .buttonStyle(.bordered)
          .disabled(trimmedDraftText.isEmpty || isSending || isGeneratingReplyDraft || isPreviewingTranslation)
          .accessibilityLabel("Preview translation")
        }

        Spacer()
      }
      .padding(.horizontal, 16)
      .padding(.top, 10)

      if !attachments.isEmpty {
        ScrollView(.horizontal, showsIndicators: false) {
          HStack(spacing: 8) {
            ForEach(attachments) { attachment in
              AttachmentChip(attachment: attachment) {
                attachments.removeAll { $0.id == attachment.id }
              }
            }
          }
          .padding(.horizontal, 16)
        }
      }

      HStack(alignment: .bottom, spacing: 10) {
        Button {
          isImportingAttachments = true
        } label: {
          Image(systemSymbol: .paperclip)
            .font(.body.weight(.semibold))
            .foregroundStyle(.secondary)
            .frame(width: 38, height: 38)
            .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .disabled(attachments.count >= DashboardUploadConstants.maxFilesPerMessage || isGeneratingReplyDraft)

        HStack(alignment: .bottom, spacing: 10) {
          TextField(
            visibility == .public ? "Reply to the visitor" : "Write an internal note",
            text: $draftText,
            axis: .vertical
          )
          .lineLimit(1...6)

          Button {
            Task {
              await send()
            }
          } label: {
            Image(systemSymbol: .arrowUp)
              .font(.body.weight(.semibold))
              .foregroundStyle(canSend ? .white : .secondary)
              .frame(width: 34, height: 34)
              .background(
                canSend
                  ? Color.accentColor
                  : Color(uiColor: .tertiarySystemFill),
                in: Circle()
              )
          }
          .disabled(!canSend || isSending || isGeneratingReplyDraft)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
      }
      .padding(.horizontal, 16)

      if let attachmentErrorMessage {
        Text(attachmentErrorMessage)
          .font(.caption)
          .foregroundStyle(.orange)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.horizontal, 16)
      }

      if let replyDraftErrorMessage, visibility == .public {
        Text(replyDraftErrorMessage)
          .font(.caption)
          .foregroundStyle(.orange)
          .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
      }

      if let translationPreviewErrorMessage {
        Text(translationPreviewErrorMessage)
          .font(.caption)
          .foregroundStyle(.orange)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.horizontal, 16)
      }
    }
    .padding(.bottom, 10)
    .fileImporter(
      isPresented: $isImportingAttachments,
      allowedContentTypes: DashboardUploadConstants.importableTypes,
      allowsMultipleSelection: true
    ) { result in
      handleAttachmentImport(result)
    }
    .task(id: draftText) {
      let trimmedText = draftText.trimmingCharacters(in: .whitespacesAndNewlines)

      do {
        try await Task.sleep(for: .milliseconds(400))
      } catch {
        return
      }

      await onTypingChanged(!trimmedText.isEmpty, trimmedText.nilIfEmpty)
    }
    .onDisappear {
      Task {
        await onTypingChanged(false, nil)
      }
    }
    .sheet(isPresented: $isShowingTranslationPreview) {
      if let translationPreview {
        ConversationDraftTranslationSheet(
          originalText: trimmedDraftText,
          translation: translationPreview
        )
      }
    }
  }

  private var canSend: Bool {
    !trimmedDraftText.isEmpty || !attachments.isEmpty
  }

  private var trimmedDraftText: String {
    draftText.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  @MainActor
  private func send() async {
    let currentText = trimmedDraftText
    let currentAttachments = attachments

    guard !currentText.isEmpty || !currentAttachments.isEmpty else {
      return
    }

    isSending = true
    attachments = []
    await onSend(currentText, visibility, currentAttachments)
    draftText = ""
    isSending = false
  }

  @MainActor
  private func generateReplyDraft() async {
    let currentText = trimmedDraftText
    guard !currentText.isEmpty else { return }
    guard let generatedDraft = await onGenerateReplyDraft(currentText) else { return }
    draftText = generatedDraft
  }

  @MainActor
  private func previewTranslation() async {
    let currentText = trimmedDraftText
    guard !currentText.isEmpty else { return }

    isPreviewingTranslation = true
    translationPreviewErrorMessage = nil
    defer { isPreviewingTranslation = false }

    do {
      translationPreview = try await onPreviewTranslation(currentText)
      isShowingTranslationPreview = true
    } catch {
      translationPreviewErrorMessage = error.localizedDescription
    }
  }

  private func handleAttachmentImport(_ result: Result<[URL], Error>) {
    do {
      let urls = try result.get()
      let remainingSlots = DashboardUploadConstants.maxFilesPerMessage - attachments.count
      guard urls.count <= remainingSlots else {
        throw DashboardAttachmentValidationError.tooManyFiles(max: DashboardUploadConstants.maxFilesPerMessage)
      }

      let loadedAttachments = try urls.map(Self.loadAttachment)
      attachments.append(contentsOf: loadedAttachments)
      attachmentErrorMessage = nil
    } catch {
      attachmentErrorMessage = error.localizedDescription
    }
  }

  nonisolated private static func loadAttachment(from url: URL) throws -> DashboardComposerAttachment {
    let startedAccessing = url.startAccessingSecurityScopedResource()
    defer {
      if startedAccessing {
        url.stopAccessingSecurityScopedResource()
      }
    }

    let data = try Data(contentsOf: url)
    guard let contentType = contentType(for: url) else {
      throw DashboardAttachmentValidationError.unsupportedType(fileName: url.lastPathComponent)
    }

    let attachment = DashboardComposerAttachment(
      data: data,
      fileName: url.lastPathComponent,
      contentType: contentType
    )

    if let validationError = DashboardUploadConstants.validate(attachment) {
      throw validationError
    }

    return attachment
  }

  nonisolated private static func contentType(for url: URL) -> String? {
    if let resourceType = try? url.resourceValues(forKeys: [.contentTypeKey]).contentType,
       let mimeType = resourceType.preferredMIMEType {
      return mimeType
    }

    return UTType(filenameExtension: url.pathExtension)?.preferredMIMEType
  }
}

private struct ConversationFAQPickerSheet: View {
  @Environment(AdminAppModel.self) private var model
  @Environment(\.dismiss) private var dismiss

  let conversationID: DashboardConversation.ID
  @State private var selectedAIAgentID: String?
  @State private var searchText = ""
  @State private var items: [DashboardKnowledge] = []
  @State private var isLoading = false
  @State private var errorMessage: String?
  @State private var resolvingFAQID: String?

  private var availableAIAgents: [DashboardWebsite.AIAgent] {
    model.availableAIAgents
  }

  private var filteredItems: [DashboardKnowledge] {
    let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !query.isEmpty else { return items }

    return items.filter { item in
      let payload = item.faqPayload
      let haystacks = [
        item.titleText,
        payload?.question ?? "",
        payload?.answer ?? "",
        payload?.categories.joined(separator: ", ") ?? "",
        payload?.relatedQuestions.joined(separator: " ") ?? "",
      ]

      return haystacks.contains { $0.localizedCaseInsensitiveContains(query) }
    }
  }

  var body: some View {
    NavigationStack {
      Group {
        if availableAIAgents.isEmpty {
          ContentUnavailableView(
            "No AI Agent",
            systemImage: SFSymbol.sparkles.rawValue,
            description: Text("Add an AI agent first to browse FAQ entries for this workspace.")
          )
        } else if isLoading, items.isEmpty {
          ProgressView("Loading FAQs…")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
          List {
            if availableAIAgents.count > 1 {
              Section("AI Agent") {
                Picker("AI Agent", selection: $selectedAIAgentID) {
                  ForEach(availableAIAgents) { agent in
                    Text(agent.displayName).tag(Optional(agent.id))
                  }
                }
                .pickerStyle(.navigationLink)
              }
            }

            if let errorMessage {
              Section {
                Text(errorMessage)
                  .foregroundStyle(.red)
              }
            }

            Section("FAQ Entries") {
              if filteredItems.isEmpty {
                ContentUnavailableView(
                  "No FAQ Entries",
                  systemImage: SFSymbol.questionmarkBubble.rawValue,
                  description: Text("No FAQ entries were returned for the selected AI agent.")
                )
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
              } else {
                ForEach(filteredItems) { item in
                  Button {
                    Task {
                      await resolve(with: item)
                    }
                  } label: {
                    FAQSelectionRow(item: item)
                  }
                  .disabled(resolvingFAQID != nil)
                }
              }
            }
          }
          .listStyle(.insetGrouped)
          .searchable(text: $searchText, prompt: "Search FAQ entries")
        }
      }
      .navigationTitle("Resolve from FAQ")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .topBarLeading) {
          Button("Close") {
            dismiss()
          }
        }

        ToolbarItem(placement: .topBarTrailing) {
          if isLoading || resolvingFAQID != nil {
            ProgressView()
          }
        }
      }
    }
    .onAppear {
      if selectedAIAgentID == nil {
        selectedAIAgentID = model.soleAvailableAIAgentID ?? availableAIAgents.first?.id
      }
    }
    .task(id: selectedAIAgentID) {
      await loadFAQs()
    }
  }

  @MainActor
  private func loadFAQs() async {
    guard let selectedAIAgentID else {
      items = []
      return
    }

    isLoading = true
    errorMessage = nil
    defer { isLoading = false }

    do {
      items = try await model.loadFAQEntriesForConversation(aiAgentID: selectedAIAgentID)
    } catch is CancellationError {
      return
    } catch {
      if isCancellation(error) {
        return
      }
      items = []
      errorMessage = error.localizedDescription
    }
  }

  @MainActor
  private func resolve(with item: DashboardKnowledge) async {
    resolvingFAQID = item.id
    defer { resolvingFAQID = nil }

    guard let generatedDraft = await model.generateReplyFromFAQ(
      using: item,
      for: conversationID
    ) else { return }
    guard let screen = model.conversationScreen,
          screen.conversationID == conversationID else {
      return
    }

    screen.composerVisibility = .public
    screen.composerDraftText = generatedDraft
    dismiss()
  }

  private func isCancellation(_ error: Error) -> Bool {
    let nsError = error as NSError
    return nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled
  }
}

private struct FAQSelectionRow: View {
  let item: DashboardKnowledge

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(item.faqPayload?.question ?? item.titleText)
        .font(.body.weight(.semibold))
        .foregroundStyle(.primary)
        .multilineTextAlignment(.leading)

      if let answer = item.faqPayload?.answer, !answer.isEmpty {
        Text(answer)
          .font(.subheadline)
          .foregroundStyle(.secondary)
          .lineLimit(3)
          .multilineTextAlignment(.leading)
      }

      if let categories = item.faqPayload?.categories, !categories.isEmpty {
        Text(categories.joined(separator: " • "))
          .font(.caption)
          .foregroundStyle(.tertiary)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

private struct ConversationDraftTranslationSheet: View {
  let originalText: String
  let translation: DashboardMessageTranslation

  var body: some View {
    NavigationStack {
      List {
        Section("Current Text") {
          Text(originalText)
            .textSelection(.enabled)
        }

        Section("Translation") {
          Text(translation.text)
            .textSelection(.enabled)
        }

        if let detectedSourceLanguage = translation.detectedSourceLanguage,
           !detectedSourceLanguage.isEmpty {
          Section("Detected Source Language") {
            Text(detectedSourceLanguage)
          }
        }
      }
      .navigationTitle("Translation Preview")
      .navigationBarTitleDisplayMode(.inline)
    }
    .presentationDetents([.medium, .large])
  }
}

private struct ComposerModeChip: View {
  let visibility: DashboardTimelineItemVisibility

  var body: some View {
    HStack(spacing: 6) {
      Image(systemSymbol: visibility == .public ? .arrowshapeTurnUpLeft : .lock)
      Text(visibility == .public ? "Reply" : "Internal Note")
      Image(systemSymbol: .chevronDown)
        .font(.caption2.weight(.bold))
    }
    .font(.footnote.weight(.medium))
    .foregroundStyle(.primary)
    .padding(.horizontal, 12)
    .padding(.vertical, 8)
    .background(Color(uiColor: .secondarySystemBackground), in: Capsule())
  }
}

private struct AttachmentChip: View {
  let attachment: DashboardComposerAttachment
  let onRemove: () -> Void

  var body: some View {
    HStack(spacing: 8) {
#if canImport(UIKit)
      if attachment.isImage, let image = UIImage(data: attachment.data) {
        Image(uiImage: image)
          .resizable()
          .scaledToFill()
          .frame(width: 28, height: 28)
          .clipShape(.rect(cornerRadius: 8))
      } else {
        Image(systemSymbol: attachment.isImage ? .photo : .document)
          .foregroundStyle(.secondary)
      }
#else
      Image(systemSymbol: attachment.isImage ? .photo : .document)
        .foregroundStyle(.secondary)
#endif

      VStack(alignment: .leading, spacing: 2) {
        Text(attachment.fileName)
          .font(.caption.weight(.semibold))
          .lineLimit(1)

        Text(attachment.formattedSize)
          .font(.caption2)
          .foregroundStyle(.secondary)
      }

      Button(action: onRemove) {
        Image(systemSymbol: .xmarkCircleFill)
          .foregroundStyle(.secondary)
      }
      .buttonStyle(.plain)
    }
    .padding(.horizontal, 10)
    .padding(.vertical, 8)
    .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
  }
}

private struct ConversationMetadataSheet: View {
  @Environment(\.dismiss) private var dismiss
  let conversation: DashboardConversation
  let screen: ConversationScreenModel

  private var visitorContactID: String? {
    screen.visitor?.contact?.id ?? conversation.visitor.contact?.id
  }

  private var visitorContactName: String? {
    screen.visitor?.contact?.name ?? conversation.visitor.contact?.name
  }

  private var visitorContactEmail: String? {
    screen.visitor?.contact?.email ?? conversation.visitor.contact?.email
  }

  private var visitorContactExternalID: String? {
    screen.visitor?.contact?.externalId
  }

  private var visitorContactOrganizationID: String? {
    screen.visitor?.contact?.contactOrganizationId
  }

  private var visitorContactImageURL: String? {
    let url = screen.visitor?.contact?.image ?? conversation.visitor.contact?.image
    return url?.absoluteString
  }

  private var visitorContactMetadata: DashboardMetadata? {
    screen.visitor?.contact?.metadata ?? conversation.visitor.contact?.metadata
  }

  private var hasVisitorIdentification: Bool {
    [
      visitorContactID,
      visitorContactName,
      visitorContactEmail,
      visitorContactExternalID,
      visitorContactOrganizationID,
      visitorContactImageURL,
    ].contains { value in
      guard let value else { return false }
      return !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    } || !(visitorContactMetadata?.isEmpty ?? true)
  }

  var body: some View {
    NavigationStack {
      List {
        Section("Conversation") {
          CopyableValueRow(title: "ID", value: conversation.id)
          CopyableValueRow(title: "Status", value: conversation.status.label)
          CopyableValueRow(title: "Priority", value: conversation.priority.label)
          CopyableValueRow(title: "Channel", value: conversation.channelLabel)
          CopyableValueRow(title: "Title", value: conversation.title ?? "Unavailable")
          CopyableValueRow(title: "Visitor Title", value: conversation.visitorTitle ?? "Unavailable")
          CopyableValueRow(title: "Visitor Title Language", value: conversation.visitorTitleLanguage ?? "Unavailable")
          CopyableValueRow(title: "Visitor Language", value: conversation.visitorLanguage ?? "Unavailable")
          CopyableValueRow(title: "Title Source", value: conversation.titleSource ?? "Unavailable")
          CopyableValueRow(title: "Created", value: absoluteDateText(from: conversation.createdAt) ?? conversation.createdAt)
          CopyableValueRow(title: "Last Activity", value: absoluteDateText(from: conversation.updatedAt) ?? conversation.updatedAt)
          CopyableValueRow(title: "Last Seen", value: absoluteDateText(from: conversation.lastSeenAt ?? "") ?? conversation.lastSeenAt ?? "Unavailable")
          CopyableValueRow(title: "Translation Activated", value: absoluteDateText(from: conversation.translationActivatedAt ?? "") ?? conversation.translationActivatedAt ?? "Unavailable")
          CopyableValueRow(title: "Translation Charged", value: absoluteDateText(from: conversation.translationChargedAt ?? "") ?? conversation.translationChargedAt ?? "Unavailable")
        }

        if let metadata = conversation.metadata, !metadata.isEmpty {
          Section("Metadata") {
            ForEach(metadata.dashboardSortedEntries, id: \.0) { key, value in
              CopyableValueRow(title: key, value: value.dashboardDisplayText)
            }
          }
        }

        if let visitor = screen.visitor {
          Section("Visitor") {
            CopyableValueRow(title: "Visitor ID", value: visitor.id)
            CopyableValueRow(title: "Device", value: visitorDeviceText(visitor))
            CopyableValueRow(title: "OS", value: visitorOSText(visitor))
            CopyableValueRow(title: "Browser", value: visitorBrowserText(visitor))
            CopyableValueRow(
              title: "Location",
              value: [visitor.city, visitor.region, visitor.country].compactMap { $0 }.joined(separator: ", ").nilIfEmpty ?? "Unavailable"
            )
            CopyableValueRow(title: "Timezone", value: visitor.timezone ?? "Unavailable")
          }
        }

        if hasVisitorIdentification {
          Section("Visitor Identification") {
            if let visitorContactID, !visitorContactID.isEmpty {
              CopyableValueRow(title: "Contact ID", value: visitorContactID)
            }

            if let visitorContactName, !visitorContactName.isEmpty {
              CopyableValueRow(title: "Name", value: visitorContactName)
            }

            if let visitorContactEmail, !visitorContactEmail.isEmpty {
              CopyableValueRow(title: "Email", value: visitorContactEmail)
            }

            if let visitorContactExternalID, !visitorContactExternalID.isEmpty {
              CopyableValueRow(title: "External ID", value: visitorContactExternalID)
            }

            if let visitorContactOrganizationID, !visitorContactOrganizationID.isEmpty {
              CopyableValueRow(title: "Contact Organization ID", value: visitorContactOrganizationID)
            }

            if let visitorContactImageURL, !visitorContactImageURL.isEmpty {
              CopyableValueRow(title: "Image URL", value: visitorContactImageURL)
            }
          }
        }

        if let metadata = visitorContactMetadata, !metadata.isEmpty {
          Section("Visitor Contact Metadata") {
            ForEach(metadata.dashboardSortedEntries, id: \.0) { key, value in
              CopyableValueRow(title: key, value: value.dashboardDisplayText)
            }
          }
        }

        if !screen.seenData.isEmpty {
          Section("Seen") {
            ForEach(screen.seenData) { item in
              CopyableValueRow(
                title: item.actorLabel,
                value: absoluteDateText(from: item.lastSeenAt) ?? item.lastSeenAt
              )
            }
          }
        }
      }
      .navigationTitle("Metadata")
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button("Done") {
            dismiss()
          }
        }
      }
    }
  }

  private func absoluteDateText(from value: String) -> String? {
    guard let date = DashboardTimestampParser.date(from: value) else { return nil }
    return date.dashboardAbsoluteText
  }

  private func visitorDeviceText(_ visitor: DashboardVisitor) -> String {
    [visitor.device, visitor.deviceType]
      .compactMap { $0?.nilIfEmpty }
      .joined(separator: " • ")
      .nilIfEmpty ?? "Unavailable"
  }

  private func visitorOSText(_ visitor: DashboardVisitor) -> String {
    [visitor.os, visitor.osVersion]
      .compactMap { $0?.nilIfEmpty }
      .joined(separator: " ")
      .nilIfEmpty ?? "Unavailable"
  }

  private func visitorBrowserText(_ visitor: DashboardVisitor) -> String {
    [visitor.browser, visitor.browserVersion]
      .compactMap { $0?.nilIfEmpty }
      .joined(separator: " ")
      .nilIfEmpty ?? "Unavailable"
  }
}

private struct CopyableValueRow: View {
  let title: String
  let value: String

  var body: some View {
    Button {
#if canImport(UIKit)
      UIPasteboard.general.string = value
#endif
    } label: {
      HStack(alignment: .firstTextBaseline, spacing: 16) {
        Text(title)
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(.primary)

        Spacer(minLength: 12)

        Text(value)
          .font(.subheadline)
          .foregroundStyle(.secondary)
          .multilineTextAlignment(.trailing)
      }
      .padding(.vertical, 4)
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
  }
}

private extension DashboardConversation.Status {
  var statusTint: Color {
    switch self {
    case .open:
      .green
    case .resolved:
      .secondary
    case .spam:
      .red
    }
  }
}

private extension DashboardConversation.Priority {
  var priorityTint: Color {
    switch self {
    case .low:
      .secondary
    case .normal:
      .blue
    case .high:
      .orange
    case .urgent:
      .red
    }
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
