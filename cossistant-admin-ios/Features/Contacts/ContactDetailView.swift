import SwiftUI
import SFSafeSymbols
#if canImport(UIKit)
import UIKit
#endif
import CossistantAdmin

struct ContactDetailView: View {
  @Environment(AdminAppModel.self) private var model
  let contactID: DashboardContact.ID?

  init(contactID: DashboardContact.ID? = nil) {
    self.contactID = contactID
  }

  private var activeScreen: ContactScreenModel? {
    guard let activeContactID = contactID ?? model.selectedContactID else {
      return nil
    }
    guard let screen = model.contactScreen, screen.contactID == activeContactID else {
      return nil
    }
    return screen
  }

  var body: some View {
    Group {
      if let contact = activeScreen?.contact {
        List {
          Section {
            HStack(spacing: 14) {
              AvatarView(
                title: contact.displayName,
                subtitle: contact.email,
                imageURL: contact.image,
                seed: contact.avatarSeed,
                diameter: 56
              )

              VStack(alignment: .leading, spacing: 4) {
                Text(contact.displayName)
                  .font(.title3.weight(.semibold))

                if let email = contact.email, !email.isEmpty {
                  Text(email)
                    .foregroundStyle(.secondary)
                }

                Text("Updated \(contact.updatedAbsoluteText)")
                  .font(.footnote)
                  .foregroundStyle(.secondary)
              }
            }
            .padding(.vertical, 6)
          }

          Section("Overview") {
            if let email = contact.email, !email.isEmpty {
              CopyableLabeledContent(title: "Email", value: email)
            }
            CopyableLabeledContent(title: "Created", value: contact.createdAbsoluteText)
          }

          Section("Workspace") {
            CopyableLabeledContent(title: "Organization", value: contact.organizationId)
            CopyableLabeledContent(title: "Website", value: contact.websiteId)
          }

          if let metadata = contact.metadata, !metadata.isEmpty {
            Section("Metadata") {
              ForEach(metadata.dashboardSortedEntries, id: \.0) { key, value in
                VStack(alignment: .leading, spacing: 4) {
                  Text(key)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                  Text(value.dashboardDisplayText)
                    .font(.body)
                    .textSelection(.enabled)
                }
                .padding(.vertical, 2)
                .contextMenu {
                  Button("Copy Value") {
                    copyText(value.dashboardDisplayText)
                  }

                  Button("Copy Key and Value") {
                    copyText("\(key): \(value.dashboardDisplayText)")
                  }
                }
              }
            }
          }

          Section("Technical") {
            CopyableLabeledContent(title: "Contact ID", value: contact.id)
            CopyableLabeledContent(title: "External ID", value: contact.externalId ?? "Unavailable")
            CopyableLabeledContent(title: "Updated", value: contact.updatedAbsoluteText)
          }
        }
        .navigationTitle(contact.displayName)
        .textSelection(.enabled)
      } else if activeScreen?.isLoading == true || routeIsLoading {
        ProgressView("Loading contact…")
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        ContentUnavailableView(
          "Choose a contact",
          systemImage: SFSymbol.personCropCircle.rawValue,
          description: Text("Select a contact to review profile details.")
        )
      }
    }
    .task(id: contactID) {
      guard let contactID else { return }
      if model.selectedContactID != contactID {
        model.selectContact(contactID)
      }
      await model.loadContact(contactID)
    }
  }

  private var routeIsLoading: Bool {
    guard let contactID else { return false }
    return model.selectedContactID != contactID
  }
}

private struct CopyableLabeledContent: View {
  let title: String
  let value: String

  var body: some View {
    LabeledContent(title, value: value)
      .contextMenu {
        Button("Copy") {
          copyText(value)
        }
      }
  }
}

private func copyText(_ text: String) {
#if canImport(UIKit)
  UIPasteboard.general.string = text
#endif
}
