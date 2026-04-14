import Foundation
import CossistantAdmin

enum DashboardConversationTimelineStyle: Hashable, Sendable {
  case message
  case publicActivity
  case developerLog
}

enum DashboardConversationTimelineSenderKind: String, Hashable, Sendable {
  case visitor
  case human
  case ai
  case system
}

struct DashboardConversationTimelineSender: Hashable, Sendable {
  let id: String
  let kind: DashboardConversationTimelineSenderKind
}

struct DashboardConversationTimelineDayMarker: Identifiable, Hashable, Sendable {
  let date: Date

  var id: Date { date }
}

struct DashboardConversationTimelineGroup: Identifiable, Hashable, Sendable {
  let style: DashboardConversationTimelineStyle
  let sender: DashboardConversationTimelineSender
  var items: [DashboardTimelineItem]

  var id: String {
    "\(style)-\(sender.kind.rawValue)-\(sender.id)-\(firstItemID)"
  }

  private var firstItemID: String {
    items.first?.id ?? UUID().uuidString
  }
}

enum DashboardConversationTimelineRenderable: Identifiable, Hashable, Sendable {
  case day(DashboardConversationTimelineDayMarker)
  case group(DashboardConversationTimelineGroup)

  var id: String {
    switch self {
    case .day(let marker):
      "day-\(marker.date.timeIntervalSince1970)"
    case .group(let group):
      "group-\(group.id)"
    }
  }
}

enum DashboardConversationTimelinePresentation {
  private static let groupWindow: TimeInterval = 5 * 60

  static func build(
    items: [DashboardTimelineItem],
    includeDeveloperLogs: Bool
  ) -> [DashboardConversationTimelineRenderable] {
    let orderedItems = items.sorted {
      ($0.createdAtDate ?? .distantPast) < ($1.createdAtDate ?? .distantPast)
    }

    var renderables: [DashboardConversationTimelineRenderable] = []
    var currentGroup: DashboardConversationTimelineGroup?
    var currentDay: Date?
    let calendar = Calendar.current

    for item in orderedItems {
      guard let itemDate = item.createdAtDate else { continue }
      let itemStyle = style(for: item)

      if itemStyle == .developerLog, !includeDeveloperLogs {
        continue
      }

      let itemDay = calendar.startOfDay(for: itemDate)

      if currentDay != itemDay {
        if let currentGroup {
          renderables.append(.group(currentGroup))
        }
        currentGroup = nil
        currentDay = itemDay
        renderables.append(.day(DashboardConversationTimelineDayMarker(date: itemDay)))
      }

      let candidateGroup = DashboardConversationTimelineGroup(
        style: itemStyle,
        sender: sender(for: item),
        items: [item]
      )

      guard let existingGroup = currentGroup else {
        currentGroup = candidateGroup
        continue
      }

      if canMerge(item: item, into: existingGroup) {
        currentGroup?.items.append(item)
      } else {
        renderables.append(.group(existingGroup))
        currentGroup = candidateGroup
      }
    }

    if let currentGroup {
      renderables.append(.group(currentGroup))
    }

    return renderables
  }

  static func style(for item: DashboardTimelineItem) -> DashboardConversationTimelineStyle {
    switch item.type {
    case .message:
      .message
    case .tool:
      item.isCustomerFacingTool ? .publicActivity : .developerLog
    case .event, .identification:
      .publicActivity
    }
  }

  static func sender(for item: DashboardTimelineItem) -> DashboardConversationTimelineSender {
    if let userId = item.userId {
      return DashboardConversationTimelineSender(id: userId, kind: .human)
    }

    if let aiAgentId = item.aiAgentId {
      return DashboardConversationTimelineSender(id: aiAgentId, kind: .ai)
    }

    if let visitorId = item.visitorId {
      return DashboardConversationTimelineSender(id: visitorId, kind: .visitor)
    }

    return DashboardConversationTimelineSender(id: item.id, kind: .system)
  }

  static func activitySummary(for item: DashboardTimelineItem) -> String {
    if let message = item.eventPreviewText, !message.isEmpty {
      return message
    }

    if let text = item.renderedText, !text.isEmpty {
      return text
    }

    if let summary = item.toolSummary, !summary.isEmpty {
      return summary
    }

    return item.previewText
  }

  private static func canMerge(
    item: DashboardTimelineItem,
    into group: DashboardConversationTimelineGroup
  ) -> Bool {
    guard group.style == style(for: item) else { return false }
    guard group.sender == sender(for: item) else { return false }
    guard let itemDate = item.createdAtDate,
          let lastDate = group.items.last?.createdAtDate else {
      return false
    }

    return abs(itemDate.timeIntervalSince(lastDate)) <= groupWindow
  }
}
