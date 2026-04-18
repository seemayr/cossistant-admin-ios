import SwiftUI

struct ProfileEditorView: View {
  @Environment(\.dismiss) private var dismiss

  let onSave: (ProfileEditorDraft) -> Void
  let onCancel: () -> Void

  @State private var draft: ProfileEditorDraft

  init(
    draft: ProfileEditorDraft,
    onSave: @escaping (ProfileEditorDraft) -> Void,
    onCancel: @escaping () -> Void
  ) {
    self.onSave = onSave
    self.onCancel = onCancel
    _draft = State(initialValue: draft)
  }

  var body: some View {
    NavigationStack {
      Form {
        Section {
          TextField("Workspace name", text: $draft.name)
            .textInputAutocapitalization(.words)

          TextField("https://api.cossistant.com/v1", text: $draft.apiBaseURLString)
            .keyboardType(.URL)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()

          SecureField("Private API key", text: $draft.privateAPIKey)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
        } header: {
          Text("Profile")
        } footer: {
          VStack(alignment: .leading, spacing: 6) {
            Text("Use the full API base URL when available.")

            if let validationMessage {
              Text(validationMessage)
                .foregroundStyle(.orange)
            }
          }
          .font(.footnote)
        }
      }
      .navigationTitle(draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Profile" : draft.name)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") {
            onCancel()
            dismiss()
          }
        }

        ToolbarItem(placement: .confirmationAction) {
          Button("Save") {
            onSave(draft)
            dismiss()
          }
          .disabled(!canSave)
        }
      }
    }
  }

  private var canSave: Bool {
    validationMessage == nil
  }

  private var validationMessage: String? {
    if draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      return "Enter a workspace name."
    }

    let apiBaseURLString = draft.apiBaseURLString.trimmingCharacters(in: .whitespacesAndNewlines)
    if apiBaseURLString.isEmpty {
      return "Enter the API base URL."
    }

    if URL(string: apiBaseURLString) == nil {
      return "Enter a valid URL."
    }

    if draft.privateAPIKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      return "Enter the private API key."
    }

    return nil
  }
}
