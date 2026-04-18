import Observation
import CossistantAdmin

@Observable @MainActor
final class KnowledgeScreenModel {
  let knowledgeID: DashboardKnowledge.ID

  var knowledge: DashboardKnowledge?
  var isLoading = false

  init(knowledgeID: DashboardKnowledge.ID) {
    self.knowledgeID = knowledgeID
  }

  func reset() {
    knowledge = nil
    isLoading = false
  }
}
