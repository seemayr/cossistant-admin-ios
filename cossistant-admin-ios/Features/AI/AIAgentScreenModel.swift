import Observation
import CossistantAdmin

@Observable @MainActor
final class AIAgentScreenModel {
  let aiAgentID: String

  var agent: DashboardAIAgent?
  var trainingStatus: DashboardAIAgentTrainingStatus?
  var isLoading = false

  init(aiAgentID: String) {
    self.aiAgentID = aiAgentID
  }

  func reset() {
    agent = nil
    trainingStatus = nil
    isLoading = false
  }
}
