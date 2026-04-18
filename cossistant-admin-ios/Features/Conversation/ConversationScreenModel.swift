import Observation
import CossistantAdmin

@Observable @MainActor
final class ConversationScreenModel {
  let conversationID: DashboardConversation.ID

  var detail: DashboardConversationDetail?
  var visitor: DashboardVisitor?
  var seenData: [DashboardConversationSeen] = []
  var timeline: [DashboardTimelineItem] = []
  var timelineCursor: String?
  var isLoading = false
  var isLoadingMoreTimeline = false
  var loadErrorMessage: String?
  var composerDraftText = ""
  var composerVisibility: DashboardTimelineItemVisibility = .public
  var isTranslatingMessages = false
  var translatedMessagesByID: [String: DashboardMessageTranslation] = [:]
  var translationErrorMessage: String?
  var isGeneratingReplyDraft = false
  var replyDraftErrorMessage: String?

  init(conversationID: DashboardConversation.ID) {
    self.conversationID = conversationID
  }

  func reset() {
    detail = nil
    visitor = nil
    seenData = []
    timeline = []
    timelineCursor = nil
    loadErrorMessage = nil
    isLoadingMoreTimeline = false
    composerDraftText = ""
    composerVisibility = .public
    isTranslatingMessages = false
    translatedMessagesByID = [:]
    translationErrorMessage = nil
    isGeneratingReplyDraft = false
    replyDraftErrorMessage = nil
  }
}
