import SwiftUI
import SFSafeSymbols
import CossistantAdmin

struct FAQKnowledgeView: View {
  @Environment(AdminAppModel.self) private var model

  var body: some View {
    Form {
      if let statusMessage = model.faqStatusMessage {
        Section {
          Text(statusMessage)
            .foregroundStyle(.secondary)
        }
      }

      if let errorMessage = model.faqErrorMessage {
        Section {
          Text(errorMessage)
            .foregroundStyle(.red)
        }
      }

      Section("FAQ Draft") {
        TextField("Question", text: Binding(
          get: { model.faqDraft.question },
          set: { model.faqDraft.question = $0 }
        ))

        TextField("Categories (comma separated)", text: Binding(
          get: { model.faqDraft.categoriesText },
          set: { model.faqDraft.categoriesText = $0 }
        ))

        TextEditor(text: Binding(
          get: { model.faqDraft.relatedQuestionsText },
          set: { model.faqDraft.relatedQuestionsText = $0 }
        ))
        .frame(minHeight: 100)

        TextEditor(text: Binding(
          get: { model.faqDraft.answer },
          set: { model.faqDraft.answer = $0 }
        ))
        .frame(minHeight: 180)
      }

      Section("Knowledge Owner") {
        Picker("Knowledge Owner", selection: Binding(
          get: { model.faqSelectedAIAgentID ?? model.soleAvailableAIAgentID },
          set: { model.faqSelectedAIAgentID = $0 }
        )) {
          if model.soleAvailableAIAgentID == nil {
            Text("Shared Knowledge").tag(nil as String?)
          }
          ForEach(model.availableAIAgents) { agent in
            Text(agent.displayName).tag(Optional(agent.id))
          }
        }
      }

      Section("Training Stats") {
        labeledRow("Embedded Characters", value: String(model.faqDraft.embeddedTrainingCharacterCount))
        labeledRow("Estimated Chunks", value: String(model.faqDraft.estimatedChunkCount))
        labeledRow("Chunk Status", value: model.faqDraft.chunkStatusLabel)
      }

      if let lastSavedKnowledgeTitle = model.faqLastSavedKnowledgeTitle,
         let lastSavedKnowledgeID = model.faqLastSavedKnowledgeID {
        Section("Last Saved") {
          labeledRow("Title", value: lastSavedKnowledgeTitle)
          labeledRow("Knowledge ID", value: lastSavedKnowledgeID)

          Button("Open in Knowledge") {
            model.selectSidebarDestination(.knowledge)
            model.selectKnowledge(lastSavedKnowledgeID)
          }
        }
      }
    }
    .navigationTitle("FAQ")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarItemGroup(placement: .topBarTrailing) {
        Button("Reset") {
          model.resetFAQComposer()
        }
        .disabled(!model.canSaveFAQDraftToKnowledge)

        Button {
          Task {
            _ = await model.saveFAQToKnowledge(startTraining: false)
          }
        } label: {
          Label(model.isSavingFAQ ? "Saving…" : "Save", systemSymbol: .squareAndArrowDown)
        }
        .disabled(!model.canSaveFAQDraftToKnowledge)

        Button {
          Task {
            _ = await model.saveFAQToKnowledge(startTraining: true)
          }
        } label: {
          Label(
            model.isStartingFAQTraining ? "Training…" : "Save & Train",
            systemSymbol: .sparkles
          )
        }
        .disabled(
          (model.faqSelectedAIAgentID ?? model.soleAvailableAIAgentID) == nil
            || !model.canSaveFAQDraftToKnowledge
        )
      }
    }
  }

  private func labeledRow(_ title: String, value: String) -> some View {
    LabeledContent(title) {
      Text(value)
        .multilineTextAlignment(.trailing)
    }
  }
}
