import SwiftUI
import SFSafeSymbols
#if canImport(UIKit)
import UIKit
#endif
import CossistantAdmin

struct SettingsView: View {
  @Environment(AdminAppModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @State private var globalServiceSettingsDraft = GlobalServiceSettings.empty

  var body: some View {
    NavigationStack {
      List {
        Section("Workspace") {
          if let activeProfile = model.activeProfile {
            SettingsInfoRow(title: "Active Profile", value: activeProfile.name)
            SettingsInfoRow(title: "API Domain", value: activeProfile.apiBaseURLString)

            if let website = model.website {
              SettingsInfoRow(title: "Website", value: website.name)
              SettingsInfoRow(title: "Domain", value: website.domain ?? "Unavailable")
            }

            if let organization = model.organization {
              SettingsInfoRow(title: "Organization", value: organization.name)
            }
          } else {
            ContentUnavailableView(
              "No active profile",
              systemImage: SFSymbol.personCropRectangleStack.rawValue,
              description: Text("Add a workspace profile to connect the app.")
            )
            .frame(maxWidth: .infinity)
          }

          Button {
            model.openNewProfileEditor()
          } label: {
            Label("Add Workspace", systemSymbol: .plus)
          }
        }

        Section("Profiles") {
          if model.profiles.isEmpty {
            ContentUnavailableView(
              "No profiles yet",
              systemImage: SFSymbol.personCropRectangleStack.rawValue,
              description: Text("Create a workspace profile to connect this app.")
            )
            .frame(maxWidth: .infinity)
          } else {
            ForEach(model.profiles) { profile in
              ProfileRow(profile: profile)
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                  Button("Edit") {
                    model.openProfileEditor(profile)
                  }
                  .tint(.blue)

                  Button("Delete", role: .destructive) {
                    model.deleteProfile(profile)
                  }
                }
            }
          }
        }

        Section("Services") {
          VStack(alignment: .leading, spacing: 8) {
            Text("Google Cloud Translate")
              .font(.subheadline.weight(.semibold))

            SecureField("AIza...", text: $globalServiceSettingsDraft.googleCloudTranslateAPIKey)
              .textInputAutocapitalization(.never)
              .autocorrectionDisabled()

            Text("Used for inline message translations across all workspaces.")
              .font(.caption)
              .foregroundStyle(.secondary)
          }

          VStack(alignment: .leading, spacing: 8) {
            Text("OpenAI")
              .font(.subheadline.weight(.semibold))

            SecureField("sk-...", text: $globalServiceSettingsDraft.openAIAPIKey)
              .textInputAutocapitalization(.never)
              .autocorrectionDisabled()

            Text("Used for reply drafting across all workspaces.")
              .font(.caption)
              .foregroundStyle(.secondary)
          }

          Button("Save Service Keys") {
            model.saveGlobalServiceSettings(globalServiceSettingsDraft)
          }
        }

        Section("Advanced") {
          Toggle(
            "Mark conversation as seen when opened",
            isOn: Binding(
              get: { model.appSettings.autoMarkSeenOnOpen },
              set: { value in
                model.updateAppSettings {
                  $0.autoMarkSeenOnOpen = value
                }
              }
            )
          )

          Toggle(
            "Show translations automatically",
            isOn: Binding(
              get: { model.appSettings.showTranslationsByDefault },
              set: { value in
                Task {
                  await model.setShowMessageTranslations(value)
                }
              }
            )
          )
        }
      }
      .navigationTitle("Settings")
      .task {
        globalServiceSettingsDraft = model.globalServiceSettings
      }
      .toolbar {
        ToolbarItem(placement: .topBarLeading) {
          Button("Done") {
            dismiss()
          }
        }
      }
      .sheet(item: Binding(
        get: { model.profileEditorDraft },
        set: { model.profileEditorDraft = $0 }
      )) { draft in
        ProfileEditorView(
          draft: draft,
          onSave: { updatedDraft in
            model.saveProfile(updatedDraft)
          },
          onCancel: {
            model.profileEditorDraft = nil
          }
        )
      }
      .textSelection(.enabled)
    }
  }
}

private struct ProfileRow: View {
  @Environment(AdminAppModel.self) private var model

  let profile: DashboardProfile

  var body: some View {
    Button {
      guard model.activeProfileID != profile.id else { return }
      model.setActiveProfile(profile.id)
    } label: {
      HStack(spacing: 12) {
        VStack(alignment: .leading, spacing: 4) {
          Text(profile.name)
            .font(.headline)
            .foregroundStyle(.primary)

          Text(profile.apiBaseURLString)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }

        Spacer(minLength: 12)

        if model.activeProfileID == profile.id {
          Image(systemSymbol: .checkmarkCircleFill)
            .font(.title3)
            .foregroundStyle(.green)
        }
      }
      .padding(.vertical, 4)
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .contextMenu {
      Button("Use This Workspace") {
        model.setActiveProfile(profile.id)
      }

      Button("Copy API Domain") {
        copyText(profile.apiBaseURLString)
      }
    }
  }
}

private struct SettingsInfoRow: View {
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
