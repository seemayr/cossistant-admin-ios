import SwiftUI
import SFSafeSymbols
import CossistantAdmin

struct AppRootView: View {
  @Environment(AdminAppModel.self) private var model
  @Environment(\.horizontalSizeClass) private var horizontalSizeClass

  var body: some View {
    Group {
      if !model.hasProfiles {
        emptyProfilesView
      } else if model.website == nil {
        loadingView
      } else if horizontalSizeClass == .compact {
        compactRootView
      } else {
        NavigationSplitView {
          sidebar
        } content: {
          contentColumn
        } detail: {
          detailColumn
        }
      }
    }
    .task {
      await model.bootstrapIfNeeded()
    }
    .task(id: model.selectedSidebarItem) {
      await model.handleSidebarSelectionChange()
    }
    .sheet(isPresented: Binding(
      get: { model.isShowingSettings },
      set: { model.isShowingSettings = $0 }
    )) {
      SettingsView()
        .environment(model)
    }
  }

  private var compactRootView: some View {
    NavigationStack {
      List {
        Section("Browse") {
          NavigationLink {
            CompactInboxHubView()
              .environment(model)
          } label: {
            CompactHomeDestinationRow(
              title: "Inbox",
              subtitle: "All conversations",
              systemSymbol: .bubbleLeftAndBubbleRight,
              count: model.conversationCount(for: .all)
            )
          }

          NavigationLink {
            CompactContactsView()
              .environment(model)
          } label: {
            CompactHomeDestinationRow(
              title: "Contacts",
              subtitle: "People and metadata",
              systemSymbol: .person2,
              count: model.totalContactCount > 0 ? model.totalContactCount : nil
            )
          }

          NavigationLink {
            CompactKnowledgeView()
              .environment(model)
          } label: {
            CompactHomeDestinationRow(
              title: "Knowledge",
              subtitle: "FAQs, articles, and sources",
              systemSymbol: .booksVertical,
              count: model.knowledgeTotalCount > 0 ? model.knowledgeTotalCount : nil
            )
          }

          NavigationLink {
            CompactFAQView()
              .environment(model)
          } label: {
            CompactHomeDestinationRow(
              title: "FAQ",
              subtitle: "Create backend knowledge entries",
              systemSymbol: .questionmarkBubble,
              count: nil
            )
          }

          NavigationLink {
            CompactAIAgentsView()
              .environment(model)
          } label: {
            CompactHomeDestinationRow(
              title: "AI Agents",
              subtitle: "Training and knowledge ownership",
              systemSymbol: .sparkles,
              count: model.availableAIAgents.isEmpty ? nil : model.availableAIAgents.count
            )
          }
        }
      }
      .listStyle(.insetGrouped)
      .navigationTitle(model.activeProfile?.name ?? "cossistant")
      .safeAreaInset(edge: .bottom) {
        SidebarConnectionFooter()
      }
      .toolbar {
        ToolbarItem(placement: .topBarLeading) {
          Button {
            model.isShowingSettings = true
          } label: {
            Label("Settings", systemSymbol: .gearshape)
          }
        }

      }
    }
  }

  private var sidebar: some View {
    VStack(spacing: 0) {
      List(selection: Binding(
        get: { model.selectedSidebarItem },
        set: { selection in
          if let selection {
            model.selectSidebarDestination(selection)
          } else {
            model.selectedSidebarItem = nil
          }
        }
      )) {
        Section("Inbox") {
          ForEach(InboxScope.allCases) { scope in
            SidebarListRow(
              title: scope.title,
              systemSymbol: scope.symbol,
              count: model.conversationCount(for: scope)
            )
            .tag(Optional(AppSidebarDestination.inbox(scope)))
          }
        }

        Section("Workspace") {
          SidebarListRow(
            title: "Contacts",
            systemSymbol: .person2,
            count: model.totalContactCount > 0 ? model.totalContactCount : nil
          )
          .tag(Optional(AppSidebarDestination.contacts))

          SidebarListRow(
            title: "Knowledge",
            systemSymbol: .booksVertical,
            count: model.knowledgeTotalCount > 0 ? model.knowledgeTotalCount : nil
          )
          .tag(Optional(AppSidebarDestination.knowledge))

          SidebarListRow(
            title: "FAQ",
            systemSymbol: .questionmarkBubble,
            count: nil
          )
          .tag(Optional(AppSidebarDestination.faq))

          SidebarListRow(
            title: "AI Agents",
            systemSymbol: .sparkles,
            count: model.availableAIAgents.isEmpty ? nil : model.availableAIAgents.count
          )
          .tag(Optional(AppSidebarDestination.aiAgents))
        }
      }
      .listStyle(.sidebar)

      Divider()

      SidebarConnectionFooter()
    }
    .navigationTitle(model.activeProfile?.name ?? "cossistant")
    .toolbar {
      ToolbarItem(placement: .topBarLeading) {
        Button {
          model.isShowingSettings = true
        } label: {
          Label("Settings", systemSymbol: .gearshape)
        }
      }

      ToolbarItem(placement: .topBarTrailing) {
        Button {
          Task {
            await model.refreshCurrentRoute()
          }
        } label: {
          Label("Refresh", systemSymbol: .arrowClockwise)
        }
      }
    }
  }

  @ViewBuilder
  private var contentColumn: some View {
    switch model.selectedSidebarItem {
    case .inbox:
      InboxListView()
    case .contacts:
      ContactsListView()
    case .knowledge:
      KnowledgeListView()
    case .faq:
      FAQKnowledgeView()
    case .aiAgents:
      AIAgentListView()
    case nil:
      ContentUnavailableView(
        "Select an inbox",
        systemImage: SFSymbol.trayFull.rawValue,
        description: Text("Choose a queue to browse conversations.")
      )
    }
  }

  @ViewBuilder
  private var detailColumn: some View {
    switch model.selectedSidebarItem {
    case .inbox:
      ConversationDetailView(conversationID: model.selectedConversationID)
    case .contacts:
      ContactDetailView(contactID: model.selectedContactID)
    case .knowledge:
      KnowledgeDetailView(knowledgeID: model.selectedKnowledgeID)
    case .faq:
      FAQKnowledgeView()
    case .aiAgents:
      AIAgentDetailView(aiAgentID: model.selectedAIAgentID)
    case nil:
      ContentUnavailableView(
        "Select an inbox",
        systemImage: SFSymbol.trayFull.rawValue,
        description: Text("Choose a queue to browse conversations.")
      )
    }
  }

  private var emptyProfilesView: some View {
    NavigationStack {
      ContentUnavailableView(
        "Add your first workspace",
        systemImage: SFSymbol.personCropRectangleStack.rawValue,
        description: Text("Save a profile with an API key and API domain to connect this admin workspace.")
      )
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button {
            model.isShowingSettings = true
            model.openNewProfileEditor()
          } label: {
            Label("Add Profile", systemSymbol: .plus)
          }
        }
      }
    }
  }

  private var loadingView: some View {
    NavigationStack {
      Group {
        if model.isBootstrapping {
          ProgressView("Connecting \(model.activeProfile?.name ?? "Workspace")…")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
          ContentUnavailableView(
            "Workspace unavailable",
            systemImage: SFSymbol.exclamationmarkTriangle.rawValue,
            description: Text(model.errorMessage ?? "Review the active profile or try reconnecting.")
          )
        }
      }
      .navigationTitle(model.activeProfile?.name ?? "cossistant")
      .toolbar {
        ToolbarItem(placement: .topBarLeading) {
          Button {
            model.isShowingSettings = true
          } label: {
            Label("Settings", systemSymbol: .gearshape)
          }
        }

        ToolbarItem(placement: .topBarTrailing) {
          Button {
            Task {
              await model.connectActiveProfile(force: true)
            }
          } label: {
            Label("Reconnect", systemSymbol: .arrowClockwise)
          }
        }
      }
    }
  }
}

private struct SidebarListRow: View {
  let title: String
  let systemSymbol: SFSymbol
  let count: Int?

  var body: some View {
    HStack(spacing: 12) {
      Label(title, systemSymbol: systemSymbol)

      Spacer(minLength: 8)

      if let count {
        Text("\(count)")
          .font(.caption.weight(.semibold))
          .foregroundStyle(.secondary)
      }
    }
  }
}

private struct CompactHomeDestinationRow: View {
  let title: String
  let subtitle: String
  let systemSymbol: SFSymbol
  let count: Int?

  var body: some View {
    HStack(spacing: 14) {
      Image(systemSymbol: systemSymbol)
        .font(.title3)
        .foregroundStyle(Color.accentColor)
        .frame(width: 36, height: 36)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

      VStack(alignment: .leading, spacing: 3) {
        Text(title)
          .font(.body.weight(.semibold))

        Text(subtitle)
          .font(.footnote)
          .foregroundStyle(.secondary)
      }

      Spacer(minLength: 12)

      if let count {
        Text(count.formatted())
          .font(.footnote.weight(.semibold))
          .foregroundStyle(.secondary)
          .padding(.horizontal, 10)
          .padding(.vertical, 6)
          .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
      }
    }
    .padding(.vertical, 4)
  }
}

private struct CompactInboxView: View {
  @Environment(AdminAppModel.self) private var model

  let scope: InboxScope

  var body: some View {
    InboxListView(navigationStyle: .stack, scopeOverride: scope)
      .environment(model)
      .task(id: scope) {
        model.selectSidebarDestination(.inbox(scope))
        await model.handleSidebarSelectionChange()
      }
  }
}

private struct CompactInboxHubView: View {
  @Environment(AdminAppModel.self) private var model
  @State private var selectedScope: InboxScope = .unseen

  var body: some View {
    InboxListView(
      navigationStyle: .stack,
      scopeOverride: selectedScope,
      titleOverride: "Inbox",
      showsScopePicker: true,
      onSelectScope: { selectedScope = $0 }
    )
    .environment(model)
    .task {
      let initialScope = model.selectedInboxScope ?? .unseen
      selectedScope = initialScope
      model.selectSidebarDestination(.inbox(initialScope))
      await model.handleSidebarSelectionChange()
    }
    .task(id: selectedScope) {
      model.selectSidebarDestination(.inbox(selectedScope))
      await model.handleSidebarSelectionChange()
    }
  }
}

private struct CompactContactsView: View {
  @Environment(AdminAppModel.self) private var model

  var body: some View {
    ContactsListView(navigationStyle: .stack)
      .environment(model)
      .task {
        model.selectSidebarDestination(.contacts)
        await model.handleSidebarSelectionChange()
      }
  }
}

private struct CompactKnowledgeView: View {
  @Environment(AdminAppModel.self) private var model

  var body: some View {
    KnowledgeListView(navigationStyle: .stack)
      .environment(model)
      .task {
        model.selectSidebarDestination(.knowledge)
        await model.handleSidebarSelectionChange()
      }
  }
}

private struct CompactFAQView: View {
  @Environment(AdminAppModel.self) private var model

  var body: some View {
    FAQKnowledgeView()
      .environment(model)
      .task {
        model.selectSidebarDestination(.faq)
        await model.handleSidebarSelectionChange()
      }
  }
}

private struct CompactAIAgentsView: View {
  @Environment(AdminAppModel.self) private var model

  var body: some View {
    AIAgentListView(navigationStyle: .stack)
      .environment(model)
      .task {
        model.selectSidebarDestination(.aiAgents)
        await model.handleSidebarSelectionChange()
      }
  }
}

private struct SidebarConnectionFooter: View {
  @Environment(AdminAppModel.self) private var model

  var body: some View {
    HStack(spacing: 12) {
      Image(systemName: model.connectionStateSymbol)
        .font(.body.weight(.medium))
        .foregroundStyle(model.connectionStateTint)

      VStack(alignment: .leading, spacing: 2) {
        Text(model.connectionStateSummary)
          .font(.footnote.weight(.semibold))

        if model.isLoadingInbox {
          Text("Refreshing conversations")
            .font(.caption)
            .foregroundStyle(.secondary)
        } else {
          Text(model.activeProfile?.name ?? "No active profile")
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
      }

      Spacer(minLength: 0)

      if model.isLoadingInbox {
        ProgressView()
          .controlSize(.small)
      }
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
    .background(.ultraThinMaterial)
  }
}

extension InboxScope {
  var symbol: SFSymbol {
    switch self {
    case .all:
      .trayFull
    case .unseen:
      .eyeSlash
    case .open:
      .bubbleLeftAndBubbleRight
    case .humanIntervention:
      .handRaised
    case .clarification:
      .questionmarkBubble
    case .resolved:
      .checkmarkCircle
    case .spam:
      .exclamationmarkShield
    case .archived:
      .archivebox
    }
  }
}
