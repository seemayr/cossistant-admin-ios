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
    .task(id: model.selectedConversationID) {
      await model.loadSelectedConversation()
    }
    .task(id: model.selectedContactID) {
      await model.loadSelectedContact()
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
        Section("Inbox") {
          ForEach(InboxScope.allCases) { scope in
            NavigationLink {
              CompactInboxView(scope: scope)
                .environment(model)
            } label: {
              SidebarListRow(
                title: scope.title,
                systemSymbol: scope.symbol,
                count: model.conversationCount(for: scope)
              )
            }
          }
        }

        Section("Workspace") {
          NavigationLink {
            CompactContactsView()
              .environment(model)
          } label: {
            SidebarListRow(
              title: "Contacts",
              systemSymbol: .person2,
              count: model.totalContactCount > 0 ? model.totalContactCount : nil
            )
          }
        }
      }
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
      ConversationDetailView()
    case .contacts:
      ContactDetailView()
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

private struct SidebarConnectionFooter: View {
  @Environment(AdminAppModel.self) private var model

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      if model.isLoadingInbox {
        HStack(spacing: 8) {
          ProgressView()
            .controlSize(.small)

          Text("Updating conversations…")
            .font(.caption)
            .foregroundStyle(.secondary)

          Spacer(minLength: 0)
        }
      }

      HStack(spacing: 12) {
        Image(systemName: model.connectionStateSymbol)
          .font(.body.weight(.medium))
          .foregroundStyle(model.connectionStateTint)

        VStack(alignment: .leading, spacing: 2) {
          Text(model.connectionStateSummary)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.primary)

          Text(model.activeProfile?.name ?? "No active profile")
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }

        Spacer(minLength: 0)
      }
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 14)
    .background(.bar)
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
    }
  }
}
