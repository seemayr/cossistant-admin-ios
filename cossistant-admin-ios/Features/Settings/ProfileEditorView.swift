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
        Section("Profile") {
          TextField("Workspace name", text: $draft.name)
            .textInputAutocapitalization(.words)

          TextField("API domain or base URL", text: $draft.apiBaseURLString)
            .keyboardType(.URL)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()

          SecureField("Private API key", text: $draft.privateAPIKey)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
        }

        Section("Notes") {
          Text("Enter the full API base URL when available. The shared admin client expects a valid base URL such as `https://api.cossistant.com/v1`.")
            .font(.footnote)
            .foregroundStyle(.secondary)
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
          .disabled(
            draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
              || draft.apiBaseURLString.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
              || draft.privateAPIKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
          )
        }
      }
    }
  }
}
