import Foundation

enum DashboardFormatters {
  static let absoluteDateTime: Date.FormatStyle = .dateTime
    .year()
    .month(.abbreviated)
    .day()
    .hour()
    .minute()

  static let shortDate: Date.FormatStyle = .dateTime
    .month(.abbreviated)
    .day()

  static let shortTime: Date.FormatStyle = .dateTime
    .hour()
    .minute()
}

extension Date {
  var dashboardAbsoluteText: String {
    formatted(DashboardFormatters.absoluteDateTime)
  }
}
