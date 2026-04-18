import Foundation
import CossistantAdmin

struct DashboardAppSettings: Codable, Sendable {
  var autoMarkSeenOnOpen = false
  var showTranslationsByDefault = true
}

enum ConfigurationStoreError: LocalizedError {
  case invalidBaseURL

  var errorDescription: String? {
    switch self {
    case .invalidBaseURL:
      "Enter a valid API domain or base URL."
    }
  }
}

final class AppConfigurationStore {
  private enum Keys {
    static let profiles = "dashboard.profiles"
    static let activeProfileID = "dashboard.active-profile-id"
    static let appSettings = "dashboard.app-settings"
    static let googleCloudTranslateAPIKeyAccount = "global.google-cloud-translate"
    static let openAIAPIKeyAccount = "global.openai"
  }

  private let defaults: UserDefaults
  private let keyStore: PrivateAPIKeyStore
  private let globalSecretStore: GlobalSecretStore

  init(
    defaults: UserDefaults = .standard,
    keyStore: PrivateAPIKeyStore = PrivateAPIKeyStore(),
    globalSecretStore: GlobalSecretStore = GlobalSecretStore()
  ) {
    self.defaults = defaults
    self.keyStore = keyStore
    self.globalSecretStore = globalSecretStore
  }

  func loadProfiles() throws -> [DashboardProfile] {
    guard let data = defaults.data(forKey: Keys.profiles) else {
      return []
    }

    return try JSONDecoder().decode([DashboardProfile].self, from: data)
  }

  func loadConfiguration(profileID: String) throws -> DashboardConfiguration? {
    guard let profile = try loadProfiles().first(where: { $0.id == profileID }),
          let privateAPIKey = try keyStore.load(account: profileID) else {
      return nil
    }

    return DashboardConfiguration(
      apiBaseURLString: profile.apiBaseURLString,
      privateAPIKey: privateAPIKey
    )
  }

  func loadAPIKey(profileID: String) throws -> String? {
    try keyStore.load(account: profileID)
  }

  func save(profile: DashboardProfile, privateAPIKey: String) throws {
    let configuration = DashboardConfiguration(
      apiBaseURLString: profile.apiBaseURLString,
      privateAPIKey: privateAPIKey
    )

    guard configuration.apiBaseURL != nil else {
      throw ConfigurationStoreError.invalidBaseURL
    }

    var profiles = try loadProfiles().filter { $0.id != profile.id }
    profiles.append(
      DashboardProfile(
        id: profile.id,
        name: profile.trimmedName,
        apiBaseURLString: configuration.trimmedAPIBaseURLString
      )
    )
    profiles.sort { $0.trimmedName.localizedCaseInsensitiveCompare($1.trimmedName) == .orderedAscending }

    defaults.set(try JSONEncoder().encode(profiles), forKey: Keys.profiles)
    try keyStore.save(configuration.trimmedPrivateAPIKey, account: profile.id)
  }

  func deleteProfile(id: String) throws {
    let profiles = try loadProfiles().filter { $0.id != id }
    defaults.set(try JSONEncoder().encode(profiles), forKey: Keys.profiles)
    try keyStore.delete(account: id)

    if activeProfileID() == id {
      setActiveProfileID(profiles.first?.id)
    }
  }

  func activeProfileID() -> String? {
    defaults.string(forKey: Keys.activeProfileID)
  }

  func setActiveProfileID(_ id: String?) {
    if let id {
      defaults.set(id, forKey: Keys.activeProfileID)
    } else {
      defaults.removeObject(forKey: Keys.activeProfileID)
    }
  }

  func loadAppSettings() -> DashboardAppSettings {
    guard let data = defaults.data(forKey: Keys.appSettings),
          let settings = try? JSONDecoder().decode(DashboardAppSettings.self, from: data) else {
      return DashboardAppSettings()
    }

    return settings
  }

  func saveAppSettings(_ settings: DashboardAppSettings) {
    defaults.set(try? JSONEncoder().encode(settings), forKey: Keys.appSettings)
  }

  func loadGlobalSettings() throws -> GlobalServiceSettings {
    GlobalServiceSettings(
      googleCloudTranslateAPIKey: try globalSecretStore.load(
        account: Keys.googleCloudTranslateAPIKeyAccount
      ) ?? "",
      openAIAPIKey: try globalSecretStore.load(
        account: Keys.openAIAPIKeyAccount
      ) ?? ""
    )
  }

  func saveGlobalSettings(_ settings: GlobalServiceSettings) throws {
    try globalSecretStore.saveOrDelete(
      settings.trimmedGoogleCloudTranslateAPIKey,
      account: Keys.googleCloudTranslateAPIKeyAccount
    )
    try globalSecretStore.saveOrDelete(
      settings.trimmedOpenAIAPIKey,
      account: Keys.openAIAPIKeyAccount
    )
  }
}
