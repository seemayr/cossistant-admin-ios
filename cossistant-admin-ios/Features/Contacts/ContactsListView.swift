import SwiftUI
import SFSafeSymbols
#if canImport(UIKit)
import UIKit
#endif
import CossistantAdmin

enum ContactsNavigationStyle {
  case splitView
  case stack
}

struct ContactsListView: View {
  @Environment(AdminAppModel.self) private var model

  let navigationStyle: ContactsNavigationStyle

  init(navigationStyle: ContactsNavigationStyle = .splitView) {
    self.navigationStyle = navigationStyle
  }

  var body: some View {
    @Bindable var model = model

    Group {
      if navigationStyle == .splitView {
        List(selection: Binding<DashboardContact.ID?>(
          get: { model.selectedContactID },
          set: { selection in
            if let selection {
              model.selectContact(selection)
            } else {
              model.selectedContactID = nil
            }
          }
        )) {
          listRows
        }
      } else {
        List {
          listRows
        }
      }
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .background(Color(uiColor: .systemGroupedBackground))
    .navigationTitle("Contacts")
    .searchable(text: $model.contactSearchText, prompt: "Search contacts")
    .refreshable {
      await model.refreshContacts()
    }
    .onChange(of: model.contactSearchText) {
      Task {
        await model.refreshContacts()
      }
    }
    .toolbar {
      ToolbarItem(placement: .topBarTrailing) {
        Menu {
          Picker("Sort By", selection: $model.contactSortField) {
            ForEach(ContactSortField.allCases) { field in
              Text(field.title).tag(field)
            }
          }

          Picker("Direction", selection: $model.contactSortDirection) {
            ForEach(ContactSortDirection.allCases) { direction in
              Text(direction.title).tag(direction)
            }
          }

          Picker("Visitor Status", selection: $model.contactVisitorStatus) {
            ForEach(DashboardContactVisitorStatus.allCases) { status in
              Text(status.label).tag(status)
            }
          }
        } label: {
          Label("Filters", systemSymbol: .line3HorizontalDecreaseCircle)
        }
      }
    }
  }

  @ViewBuilder
  private var listRows: some View {
    if model.contacts.isEmpty {
      ContentUnavailableView(
        "No contacts",
        systemImage: SFSymbol.person2.rawValue,
        description: Text("People and visitor profiles will appear here.")
      )
      .frame(maxWidth: .infinity)
      .listRowBackground(Color.clear)
    } else {
      ForEach(model.contacts) { contact in
        if navigationStyle == .splitView {
          ContactRow(contact: contact)
            .tag(Optional(contact.id))
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
              if let email = contact.email, !email.isEmpty {
                Button("Copy Email") {
                  copyText(email)
                }
                .tint(.blue)
              }
            }
            .contextMenu {
              if let email = contact.email, !email.isEmpty {
                Button("Copy Email") {
                  copyText(email)
                }
              }

              Button("Copy Contact ID") {
                copyText(contact.id)
              }
            }
            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
            .listRowBackground(Color.clear)
        } else {
          NavigationLink {
            ContactDetailView(contactID: contact.id)
              .environment(model)
          } label: {
            ContactRow(contact: contact)
          }
          .buttonStyle(.plain)
          .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if let email = contact.email, !email.isEmpty {
              Button("Copy Email") {
                copyText(email)
              }
              .tint(.blue)
            }
          }
          .contextMenu {
            if let email = contact.email, !email.isEmpty {
              Button("Copy Email") {
                copyText(email)
              }
            }

            Button("Copy Contact ID") {
              copyText(contact.id)
            }
          }
          .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
          .listRowBackground(Color.clear)
        }
      }
    }
  }
}

private struct ContactRow: View {
  let contact: DashboardContactListItem

  var body: some View {
    HStack(spacing: 12) {
      AvatarView(
        title: contact.displayName,
        subtitle: contact.email,
        imageURL: contact.image,
        seed: contact.avatarSeed,
        diameter: 42
      )

      VStack(alignment: .leading, spacing: 4) {
        Text(contact.displayName)
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(.primary)

        if let email = contact.email, !email.isEmpty {
          Text(email)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }

        Text(metaSummary)
          .font(.caption)
          .foregroundStyle(.secondary)
      }

      Spacer(minLength: 0)
    }
    .padding(.vertical, 8)
  }

  private var metaSummary: String {
    "\(contact.visitorCount) visitors • seen \(contact.lastSeenRelativeText)"
  }
}

private func copyText(_ text: String) {
#if canImport(UIKit)
  UIPasteboard.general.string = text
#endif
}
