import Observation
import CossistantAdmin

@Observable @MainActor
final class ContactScreenModel {
  let contactID: DashboardContact.ID

  var contact: DashboardContact?
  var isLoading = false

  init(contactID: DashboardContact.ID) {
    self.contactID = contactID
  }

  func reset() {
    contact = nil
    isLoading = false
  }
}
