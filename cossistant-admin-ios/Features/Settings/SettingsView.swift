import SwiftUI
import SFSafeSymbols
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
            LabeledContent("Active Profile", value: activeProfile.name)
            LabeledContent("API Domain", value: activeProfile.apiBaseURLString)

            if let website = model.website {
              LabeledContent("Website", value: website.name)
              LabeledContent("Domain", value: website.domain ?? "Unavailable")
            }

            if let organization = model.organization {
              LabeledContent("Organization", value: organization.name)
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
            Label("Add Profile", systemSymbol: .plus)
          }
        }

        Section("Behavior") {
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
        }

        Section("Services") {
          VStack(alignment: .leading, spacing: 8) {
            Text("Google Cloud Translate")
              .font(.subheadline.weight(.semibold))

            SecureField("AIza...", text: $globalServiceSettingsDraft.googleCloudTranslateAPIKey)
              .textInputAutocapitalization(.never)
              .autocorrectionDisabled()
          }

          VStack(alignment: .leading, spacing: 8) {
            Text("OpenAI")
              .font(.subheadline.weight(.semibold))

            SecureField("sk-...", text: $globalServiceSettingsDraft.openAIAPIKey)
              .textInputAutocapitalization(.never)
              .autocorrectionDisabled()
          }

          Button("Save Service Keys") {
            model.saveGlobalServiceSettings(globalServiceSettingsDraft)
          }

          Text("Shared across all profiles.")
            .font(.caption)
            .foregroundStyle(.secondary)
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
  }
}
