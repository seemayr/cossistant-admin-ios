import SwiftUI
import SFSafeSymbols
import CossistantAdmin

enum AIAgentNavigationStyle {
  case splitView
  case stack
}

struct AIAgentListView: View {
  @Environment(AdminAppModel.self) private var model

  let navigationStyle: AIAgentNavigationStyle

  init(navigationStyle: AIAgentNavigationStyle = .splitView) {
    self.navigationStyle = navigationStyle
  }

  var body: some View {
    List(selection: Binding(
      get: { navigationStyle == .splitView ? model.selectedAIAgentID : nil },
      set: { selection in
        if let selection {
          model.selectAIAgent(selection)
        }
      }
    )) {
      if model.availableAIAgents.isEmpty {
        ContentUnavailableView(
          "No AI agents",
          systemImage: SFSymbol.sparkles.rawValue,
          description: Text("This workspace does not currently expose any AI agents.")
        )
        .frame(maxWidth: .infinity)
      } else {
        ForEach(model.availableAIAgents) { agent in
          if navigationStyle == .stack {
            NavigationLink {
              AIAgentDetailView(aiAgentID: agent.id)
                .environment(model)
            } label: {
              AIAgentRow(agent: agent)
            }
          } else {
            AIAgentRow(agent: agent)
              .tag(agent.id)
          }
        }
      }
    }
    .listStyle(.insetGrouped)
    .navigationTitle("AI Agents")
    .navigationBarTitleDisplayMode(.inline)
    .refreshable {
      await model.loadSelectedAIAgent(force: true)
    }
  }
}

private struct AIAgentRow: View {
  let agent: DashboardWebsite.AIAgent

  var body: some View {
    HStack(spacing: 12) {
      Image(systemSymbol: .sparkles)
        .foregroundStyle(Color.accentColor)
        .frame(width: 32, height: 32)
        .background(Color(uiColor: .tertiarySystemFill), in: Circle())

      VStack(alignment: .leading, spacing: 4) {
        Text(agent.displayName)
          .font(.headline)

        Text(agent.id)
          .font(.caption.monospaced())
          .foregroundStyle(.secondary)
          .lineLimit(1)
      }
    }
    .padding(.vertical, 4)
  }
}

struct AIAgentDetailView: View {
  @Environment(AdminAppModel.self) private var model
  let aiAgentID: String?

  init(aiAgentID: String? = nil) {
    self.aiAgentID = aiAgentID
  }

  private var activeScreen: AIAgentScreenModel? {
    guard let activeAIAgentID = aiAgentID ?? model.selectedAIAgentID else {
      return nil
    }
    guard let screen = model.aiAgentScreen, screen.aiAgentID == activeAIAgentID else {
      return nil
    }
    return screen
  }

  var body: some View {
    Group {
      if let agent = activeScreen?.agent,
         let trainingStatus = activeScreen?.trainingStatus {
        List {
          if let statusMessage = model.aiAgentStatusMessage {
            Section {
              Text(statusMessage)
                .foregroundStyle(.secondary)
            }
          }

          if let errorMessage = model.aiAgentErrorMessage {
            Section {
              Text(errorMessage)
                .foregroundStyle(.red)
            }
          }

          Section("Overview") {
            labeledRow("Name", value: agent.displayName)
            labeledRow("Description", value: agent.description ?? "None")
            labeledRow("Model", value: agent.model)
            labeledRow("Active", value: agent.isActive ? "Yes" : "No")
            labeledRow("Usage Count", value: String(agent.usageCount))
            labeledRow(
              "Last Used",
              value: agent.lastUsedAtDate?.formatted(.dateTime.year().month().day().hour().minute()) ?? "Never"
            )
          }

          Section("Training") {
            labeledRow("Public Status", value: trainingStatus.publicStatusLabel)
            labeledRow("Internal Status", value: trainingStatus.internalStatusLabel)
            labeledRow("Progress", value: "\(trainingStatus.progress)%")
            labeledRow("Updated Sources", value: String(trainingStatus.updatedSourcesCount))
            labeledRow(
              "Last Trained",
              value: trainingStatus.lastTrainedAtDate?.formatted(.dateTime.year().month().day().hour().minute()) ?? "Never"
            )
            labeledRow(
              "Cooldown Ends",
              value: trainingStatus.canTrainAtDate?.formatted(.dateTime.year().month().day().hour().minute()) ?? "Ready"
            )
            if let lastError = trainingStatus.lastError, !lastError.isEmpty {
              labeledRow("Last Error", value: lastError)
            }
          }

          Section("Prompt") {
            Text(agent.basePrompt)
              .font(.body.monospaced())
              .textSelection(.enabled)
          }
        }
        .navigationTitle(agent.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItemGroup(placement: .topBarTrailing) {
            Button {
              Task {
                await model.refreshAIAgentTrainingStatus(
                  agent.id,
                  announcesRefresh: true
                )
              }
            } label: {
              Label("Refresh", systemSymbol: .arrowClockwise)
            }

            Button {
              Task {
                await model.startAIAgentTraining(agent.id)
              }
            } label: {
              Label(
                model.isStartingAIAgentTraining ? "Starting…" : "Train",
                systemSymbol: .sparkles
              )
            }
            .disabled(model.isStartingAIAgentTraining || trainingStatus.isTrainingInProgress)
          }
        }
        .task(id: pollingKey(trainingStatus: trainingStatus)) {
          guard trainingStatus.isTrainingInProgress else { return }

          while !Task.isCancelled,
                activeScreen?.trainingStatus?.isTrainingInProgress == true {
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled else { return }
            await model.refreshAIAgentTrainingStatus(agent.id)
          }
        }
      } else if activeScreen?.isLoading == true || routeIsLoading {
        ProgressView("Loading AI agent…")
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        ContentUnavailableView(
          "Choose an AI agent",
          systemImage: SFSymbol.sparkles.rawValue,
          description: Text("Select an AI agent to inspect its training and knowledge state.")
        )
      }
    }
    .task(id: aiAgentID) {
      guard let aiAgentID else { return }
      if model.selectedAIAgentID != aiAgentID {
        model.selectAIAgent(aiAgentID)
      }
      await model.loadAIAgent(aiAgentID)
    }
  }

  private var routeIsLoading: Bool {
    guard let aiAgentID else { return false }
    return model.selectedAIAgentID != aiAgentID
  }

  private func pollingKey(trainingStatus: DashboardAIAgentTrainingStatus) -> String {
    "\(trainingStatus.aiAgentId)|\(trainingStatus.progress)|\(trainingStatus.status.rawValue)"
  }

  private func labeledRow(_ title: String, value: String) -> some View {
    LabeledContent(title) {
      Text(value)
        .multilineTextAlignment(.trailing)
        .textSelection(.enabled)
    }
  }
}

private extension DashboardAIAgentTrainingStatus {
  var publicStatusLabel: String {
    switch status {
    case .outOfDate:
      "Out of Date"
    case .trained:
      "Trained"
    case .trainingOngoing:
      "Training Ongoing"
    }
  }

  var internalStatusLabel: String {
    switch internalStatus {
    case .idle:
      "Idle"
    case .pending:
      "Pending"
    case .training:
      "Training"
    case .completed:
      "Completed"
    case .failed:
      "Failed"
    }
  }
}
