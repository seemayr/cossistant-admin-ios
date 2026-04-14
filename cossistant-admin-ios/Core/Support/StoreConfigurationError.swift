import Foundation

enum StoreConfigurationError: LocalizedError {
  case notConfigured

  var errorDescription: String? {
    switch self {
    case .notConfigured:
      "Select a profile with a valid API domain and API key."
    }
  }
}
