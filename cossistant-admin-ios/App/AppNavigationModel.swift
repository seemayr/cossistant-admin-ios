import Observation
import CossistantAdmin

@Observable @MainActor
final class AppNavigationModel {
  var selectedSidebarItem: AppSidebarDestination? = .inbox(.unseen)
  var selectedConversationID: DashboardConversation.ID?
  var selectedContactID: DashboardContact.ID?
  var selectedKnowledgeID: DashboardKnowledge.ID?
  var selectedAIAgentID: String?
}
