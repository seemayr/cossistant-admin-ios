import SwiftUI
import SFSafeSymbols
import CossistantAdmin

struct ContactDetailView: View {
  @Environment(AdminAppModel.self) private var model

  var body: some View {
    Group {
      if let contact = model.selectedContact {
        List {
          Section {
            HStack(spacing: 14) {
              AvatarView(
                title: contact.displayName,
                subtitle: contact.email,
                imageURL: contact.image,
                diameter: 56
              )

              VStack(alignment: .leading, spacing: 4) {
                Text(contact.displayName)
                  .font(.title3.weight(.semibold))

                if let email = contact.email {
                  Text(email)
                    .foregroundStyle(.secondary)
                }
              }
            }
            .padding(.vertical, 6)
          }

          Section("Details") {
            LabeledContent("Contact ID", value: contact.id)
            LabeledContent("External ID", value: contact.externalId ?? "Unavailable")
            LabeledContent("Organization", value: contact.organizationId)
            LabeledContent("Website", value: contact.websiteId)
            LabeledContent("Created", value: contact.createdAbsoluteText)
            LabeledContent("Updated", value: contact.updatedAbsoluteText)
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
                }
                .padding(.vertical, 2)
              }
            }
          }
        }
        .navigationTitle(contact.displayName)
      } else {
        ContentUnavailableView(
          "Choose a contact",
          systemImage: SFSymbol.personCropCircle.rawValue,
          description: Text("Select a contact to review profile details and metadata.")
        )
      }
    }
  }
}
