import SwiftUI
import UniformTypeIdentifiers
import SFSafeSymbols
#if canImport(UIKit)
import UIKit
#endif
import CossistantAdmin

struct ConversationDetailView: View {
  @Environment(AdminAppModel.self) private var model
  @State private var isShowingMetadata = false

  var body: some View {
    Group {
      if let conversation = model.selectedConversation {
        VStack(spacing: 0) {
          ConversationHeaderView(
            conversation: conversation,
            realtimeState: model.selectedConversationAIState,
            connectionState: model.realtimeConnectionState,
            showDeveloperLogs: model.showDeveloperLogs,
            canUseMessageTranslations: model.canUseMessageTranslations,
            showTranslations: model.showTranslations,
            isTranslatingMessages: model.isTranslatingMessages,
            translationErrorMessage: model.translationErrorMessage,
            isCopyingConversation: model.isCopyingConversationExport,
            onToggleDeveloperLogs: {
              model.showDeveloperLogs.toggle()
            },
            onToggleTranslations: {
              Task {
                await model.setShowMessageTranslations(!model.showTranslations)
              }
            },
            onCopyConversation: {
              model.copySelectedConversationMessages()
            },
            onCopyFullLog: {
              model.copySelectedConversationFullLog()
            },
            onShowMetadata: {
              isShowingMetadata = true
            },
            onMarkSeen: {
              Task {
                await model.markSelectedConversationRead()
              }
            },
            onMarkUnseen: {
              Task {
                await model.markSelectedConversationUnread()
              }
            },
            onResolve: {
              Task {
                await model.resolveSelectedConversation()
              }
            },
            onReopen: {
              Task {
                await model.reopenSelectedConversation()
              }
            },
            onArchive: {
              Task {
                await model.archiveSelectedConversation()
              }
            },
            onToggleSpam: {
              Task {
                await model.toggleSpamStateForSelectedConversation()
              }
            }
          )

          Divider()

          ConversationTimelineView()
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .sheet(isPresented: $isShowingMetadata) {
          ConversationMetadataSheet()
            .environment(model)
        }
      } else if model.isLoadingConversation {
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
  }
}

private struct ConversationHeaderView: View {
  let conversation: DashboardConversation
  let realtimeState: DashboardRealtimeAIProcessingState?
  let connectionState: DashboardRealtimeConnectionState
  let showDeveloperLogs: Bool
  let canUseMessageTranslations: Bool
  let showTranslations: Bool
  let isTranslatingMessages: Bool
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
  let onReopen: () -> Void
  let onArchive: () -> Void
  let onToggleSpam: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack(alignment: .top, spacing: 14) {
        AvatarView(
          title: conversation.visitorDisplayName,
          subtitle: conversation.visitorSecondaryLine,
          imageURL: conversation.visitorAvatarURL,
          diameter: 48
        )

        VStack(alignment: .leading, spacing: 6) {
          Button(action: onShowMetadata) {
            Text(conversation.displayTitle)
              .font(.title3.weight(.semibold))
              .foregroundStyle(.primary)
              .frame(maxWidth: .infinity, alignment: .leading)
          }
          .buttonStyle(.plain)

          Button(action: onShowMetadata) {
            Text(conversation.visitorDisplayName)
              .font(.subheadline)
              .foregroundStyle(.secondary)
              .frame(maxWidth: .infinity, alignment: .leading)
          }
          .buttonStyle(.plain)

          HStack(spacing: 8) {
            HeaderFact(title: "Created", value: conversation.createdRelativeText)
            HeaderFact(title: "Last", value: conversation.lastActivityRelativeText)
          }
        }

        Spacer(minLength: 12)

        VStack(alignment: .trailing, spacing: 10) {
          Menu {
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

            Button(conversation.status == .spam ? "Not Spam" : "Mark as Spam", action: onToggleSpam)
            Button("Archive", action: onArchive)

            Divider()

            Button(isCopyingConversation ? "Copying…" : "Copy Conversation", action: onCopyConversation)
            Button("Copy Full Dev Log", action: onCopyFullLog)

            Divider()

            Button(showDeveloperLogs ? "Hide Console Logs" : "Show Console Logs", action: onToggleDeveloperLogs)

            if canUseMessageTranslations || showTranslations || translationErrorMessage != nil {
              Button(
                showTranslations ? "Hide Translations" : "Show Translations",
                action: onToggleTranslations
              )
            }
          } label: {
            Image(systemSymbol: .ellipsisCircle)
              .font(.title3)
          }
          .buttonStyle(.plain)
        }
      }

      ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 8) {
          HeaderBadge(title: conversation.status.label, tint: conversation.status.statusTint)
          HeaderBadge(title: conversation.priority.label, tint: conversation.priority.priorityTint)

          if conversation.hasUnreadActivity {
            HeaderBadge(title: "Unread", tint: .blue)
          }

          if let realtimeState {
            HeaderBadge(title: realtimeState.phaseDisplayTitle, tint: .indigo)
          }

          HeaderBadge(
            title: connectionStateSummary,
            tint: connectionStateTint
          )
        }
      }

      if let translationErrorMessage, !translationErrorMessage.isEmpty {
        Text(translationErrorMessage)
          .font(.caption)
          .foregroundStyle(.orange)
      }
    }
    .padding(.horizontal, 20)
    .padding(.vertical, 18)
    .background(.regularMaterial)
  }

  private var connectionStateSummary: String {
    switch connectionState {
    case .connected:
      "Live"
    case .connecting:
      "Connecting"
    case .disconnected:
      "Offline"
    case .failed:
      "Realtime Error"
    }
  }

  private var connectionStateTint: Color {
    switch connectionState {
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
}

private struct HeaderFact: View {
  let title: String
  let value: String

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(title.uppercased())
        .font(.caption2.weight(.semibold))
        .foregroundStyle(.tertiary)

      Text(value)
        .font(.caption.weight(.medium))
        .foregroundStyle(.secondary)
    }
  }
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

private struct ConversationTimelineView: View {
  @Environment(AdminAppModel.self) private var model

  private var renderables: [DashboardConversationTimelineRenderable] {
    DashboardConversationTimelinePresentation.build(
      items: model.selectedConversationTimeline,
      includeDeveloperLogs: model.showDeveloperLogs
    )
  }

  private var isShowingInitialLoadingState: Bool {
    model.isLoadingConversation && renderables.isEmpty
  }

  private var isShowingFailedState: Bool {
    model.selectedConversationLoadErrorMessage != nil && renderables.isEmpty && !model.isLoadingConversation
  }

  private var isShowingEmptyState: Bool {
    !model.isLoadingConversation
      && model.selectedConversationLoadErrorMessage == nil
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
          description: Text(model.selectedConversationLoadErrorMessage ?? "Something went wrong while loading this conversation.")
        )
        .overlay(alignment: .bottom) {
          Button("Retry") {
            Task {
              await model.loadSelectedConversation(force: true)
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
              if model.selectedConversationTimelineCursor != nil {
                Button {
                  Task {
                    await model.loadMoreTimeline()
                  }
                } label: {
                  if model.isLoadingMoreTimeline {
                    ProgressView("Loading older messages…")
                  } else {
                    Text("Load older messages")
                  }
                }
                .buttonStyle(.bordered)
                .padding(.top, 8)
              }

              if let aiState = model.selectedConversationAIState {
                StatusCardView(
                  title: aiState.phaseDisplayTitle,
                  message: aiState.statusText,
                  symbol: .sparklesRectangleStack
                )
              }

              if let typingPayload = model.selectedConversationTypingPayload {
                StatusCardView(
                  title: "Visitor typing",
                  message: typingPayload.visitorPreview ?? "A draft is in progress",
                  symbol: .ellipsisBubble
                )
              }

              ForEach(renderables) { renderable in
                ConversationTimelineRenderableView(renderable: renderable)
              }

              Color.clear
                .frame(height: 1)
                .id("conversation-bottom")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 18)
          }
          .defaultScrollAnchor(.bottom)
          .safeAreaInset(edge: .bottom) {
            ConversationComposerBar(
              canUseOpenAIReplyDrafts: model.canUseOpenAIReplyDrafts,
              isGeneratingReplyDraft: model.isGeneratingReplyDraft,
              replyDraftErrorMessage: model.replyDraftErrorMessage,
              onGenerateReplyDraft: { draft in
                await model.generateReplyDraft(from: draft)
              },
              onSend: { text, visibility, attachments in
                await model.sendMessage(text: text, visibility: visibility, attachments: attachments)
              },
              onTypingChanged: { isTyping, preview in
                await model.setTypingStateForSelectedConversation(isTyping: isTyping, preview: preview)
              }
            )
            .background(.ultraThinMaterial)
          }
          .onChange(of: model.selectedConversationTimeline.count) {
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
  @Environment(AdminAppModel.self) private var model

  let renderable: DashboardConversationTimelineRenderable

  var body: some View {
    switch renderable {
    case .day(let marker):
      Text(marker.date.formatted(DashboardFormatters.shortDate))
        .font(.caption.weight(.semibold))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(.thinMaterial, in: Capsule())
        .frame(maxWidth: .infinity)

    case .group(let group):
      switch group.style {
      case .message:
        ConversationBubbleGroupView(group: group)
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
            translation: model.translatedMessagesByID[item.id],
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
      subtitle: model.selectedConversation?.visitorSecondaryLine,
      imageURL: model.selectedConversationVisitor?.contact?.image ?? model.selectedConversation?.visitorAvatarURL,
      diameter: 32
    )
  }

  private var shouldShowSenderName: Bool {
    group.sender.kind == .ai || group.sender.kind == .human
  }

  private var senderName: String {
    switch group.sender.kind {
    case .visitor:
      model.selectedConversationVisitor?.contact?.displayName
        ?? model.selectedConversation?.visitorDisplayName
        ?? "Visitor"
    case .human:
      model.website?.availableHumanAgents.first(where: { $0.id == group.sender.id })?.displayName ?? "Team"
    case .ai:
      model.website?.availableAIAgents.first(where: { $0.id == group.sender.id })?.displayName ?? "AI"
    case .system:
      "System"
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

  var body: some View {
    VStack(alignment: role == .incoming ? .leading : .trailing, spacing: 8) {
      VStack(alignment: .leading, spacing: 10) {
        if let text = item.renderedText, !text.isEmpty {
          Text(text)
            .foregroundStyle(foregroundStyle)
            .textSelection(.enabled)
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
            Text("Translated")
              .font(.caption2.weight(.semibold))
              .foregroundStyle(foregroundStyle.opacity(role == .incoming ? 0.68 : 0.82))

            Text(translatedText)
              .foregroundStyle(foregroundStyle.opacity(role == .incoming ? 0.88 : 1))
              .textSelection(.enabled)
          }
        }
      }
      .padding(.horizontal, 14)
      .padding(.vertical, 11)
      .background(backgroundView)
      .clipShape(.rect(cornerRadius: 22))
      .shadow(color: shadowColor, radius: 10, y: 4)
    }
    .frame(maxWidth: .infinity, alignment: role == .incoming ? .leading : .trailing)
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

  private var translatedText: String? {
    let original = item.renderedText?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    let translated = translation?.text.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

    guard !translated.isEmpty else { return nil }
    guard translated.caseInsensitiveCompare(original) != .orderedSame else { return nil }
    return translated
  }

  private var imageAttachments: some View {
    LazyVGrid(columns: [GridItem(.adaptive(minimum: 148), spacing: 8)], spacing: 8) {
      ForEach(Array(item.imageParts.enumerated()), id: \.offset) { _, imagePart in
        if let url = URL(string: imagePart.url) {
          AsyncImage(url: url) { phase in
            switch phase {
            case .success(let image):
              image
                .resizable()
                .scaledToFill()
            default:
              RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.white.opacity(role == .incoming ? 0.06 : 0.18))
                .overlay {
                  ProgressView()
                }
            }
          }
          .frame(height: 168)
          .clipShape(.rect(cornerRadius: 16))
        }
      }
    }
  }

  private var fileAttachments: some View {
    VStack(alignment: .leading, spacing: 8) {
      ForEach(Array(item.fileParts.enumerated()), id: \.offset) { _, filePart in
        if let url = URL(string: filePart.url) {
          Link(destination: url) {
            HStack(spacing: 10) {
              Image(systemSymbol: .document)
                .font(.headline)
                .foregroundStyle(foregroundStyle)

              VStack(alignment: .leading, spacing: 2) {
                Text(filePart.filename ?? "Attachment")
                  .lineLimit(1)

                Text(filePart.mediaType)
                  .font(.caption)
                  .foregroundStyle(foregroundStyle.opacity(role == .incoming ? 0.7 : 0.85))
              }

              Spacer()

              Image(systemSymbol: .arrowUpRightSquare)
                .font(.caption)
                .foregroundStyle(foregroundStyle)
            }
            .padding(10)
            .background(.white.opacity(role == .incoming ? 0.06 : 0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
          }
          .buttonStyle(.plain)
          .foregroundStyle(foregroundStyle)
        }
      }
    }
  }
}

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
    .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
  }
}

private struct ConversationComposerBar: View {
  let canUseOpenAIReplyDrafts: Bool
  let isGeneratingReplyDraft: Bool
  let replyDraftErrorMessage: String?
  let onGenerateReplyDraft: @MainActor @Sendable (String) async -> String?
  let onSend: @MainActor @Sendable (String, DashboardTimelineItemVisibility, [DashboardComposerAttachment]) async -> Void
  let onTypingChanged: @MainActor @Sendable (Bool, String?) async -> Void

  @State private var draftText = ""
  @State private var visibility: DashboardTimelineItemVisibility = .public
  @State private var attachments: [DashboardComposerAttachment] = []
  @State private var attachmentErrorMessage: String?
  @State private var isImportingAttachments = false
  @State private var isSending = false

  var body: some View {
    VStack(spacing: 10) {
      HStack(spacing: 12) {
        Picker("Visibility", selection: $visibility) {
          Text("Reply").tag(DashboardTimelineItemVisibility.public)
          Text("Note").tag(DashboardTimelineItemVisibility.private)
        }
        .pickerStyle(.segmented)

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
          .buttonStyle(.bordered)
          .disabled(isGeneratingReplyDraft || trimmedDraftText.isEmpty || isSending)
        }
      }
      .padding(.horizontal, 16)
      .padding(.top, 12)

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
          Image(systemSymbol: .paperclipCircleFill)
            .font(.title2)
            .foregroundStyle(.secondary)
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
            Image(systemSymbol: .arrowUpCircleFill)
              .font(.title2)
              .foregroundStyle(canSend ? .blue : .secondary.opacity(0.45))
          }
          .disabled(!canSend || isSending || isGeneratingReplyDraft)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
      }
      .padding(.horizontal, 16)
      .padding(.top, 12)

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
    }
    .padding(.bottom, 12)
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
    draftText = ""
    attachments = []
    await onSend(currentText, visibility, currentAttachments)
    isSending = false
  }

  @MainActor
  private func generateReplyDraft() async {
    let currentText = trimmedDraftText
    guard !currentText.isEmpty else { return }
    guard let generatedDraft = await onGenerateReplyDraft(currentText) else { return }
    draftText = generatedDraft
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
  @Environment(AdminAppModel.self) private var model
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack {
      List {
        if let conversation = model.selectedConversation {
          Section("Conversation") {
            CopyableValueRow(title: "ID", value: conversation.id)
            CopyableValueRow(title: "Status", value: conversation.status.label)
            CopyableValueRow(title: "Priority", value: conversation.priority.label)
            CopyableValueRow(title: "Channel", value: conversation.channelLabel)
            CopyableValueRow(title: "Created", value: absoluteDateText(from: conversation.createdAt) ?? conversation.createdAt)
            CopyableValueRow(title: "Last Activity", value: absoluteDateText(from: conversation.updatedAt) ?? conversation.updatedAt)
          }

          if let metadata = conversation.metadata, !metadata.isEmpty {
            Section("Metadata") {
              ForEach(metadata.dashboardSortedEntries, id: \.0) { key, value in
                CopyableValueRow(title: key, value: value.dashboardDisplayText)
              }
            }
          }
        }

        if let visitor = model.selectedConversationVisitor {
          Section("Visitor") {
            CopyableValueRow(title: "Visitor ID", value: visitor.id)
            CopyableValueRow(title: "Device", value: visitor.device ?? "Unavailable")
            CopyableValueRow(title: "OS", value: visitor.os ?? "Unavailable")
            CopyableValueRow(title: "Browser", value: visitor.browser ?? "Unavailable")
            CopyableValueRow(
              title: "Location",
              value: [visitor.city, visitor.region, visitor.country].compactMap { $0 }.joined(separator: ", ").nilIfEmpty ?? "Unavailable"
            )
            CopyableValueRow(title: "Timezone", value: visitor.timezone ?? "Unavailable")
          }
        }

        if !model.selectedConversationSeenData.isEmpty {
          Section("Seen") {
            ForEach(model.selectedConversationSeenData) { item in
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
