import Foundation
import Security

enum PrivateAPIKeyStoreError: LocalizedError {
  case invalidKeychainValue
  case keychainFailure(OSStatus)

  var errorDescription: String? {
    switch self {
    case .invalidKeychainValue:
      "The stored API key could not be read from the keychain."
    case .keychainFailure(let status):
      "A keychain operation failed with status \(status)."
    }
  }
}

struct PrivateAPIKeyStore {
  private let service = "earth.mizo.cossistant-admin-ios.private-api-key"

  func load(account: String) throws -> String? {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
      kSecReturnData as String: true,
      kSecMatchLimit as String: kSecMatchLimitOne,
    ]

    var result: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &result)

    switch status {
    case errSecSuccess:
      guard let data = result as? Data,
            let key = String(data: data, encoding: .utf8) else {
        throw PrivateAPIKeyStoreError.invalidKeychainValue
      }
      return key
    case errSecItemNotFound:
      return nil
    default:
      throw PrivateAPIKeyStoreError.keychainFailure(status)
    }
  }

  func save(_ value: String, account: String) throws {
    let encodedValue = Data(value.utf8)
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
    ]

    let attributes: [String: Any] = [
      kSecValueData as String: encodedValue,
    ]

    let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
    if updateStatus == errSecItemNotFound {
      var item = query
      item[kSecValueData as String] = encodedValue

      let addStatus = SecItemAdd(item as CFDictionary, nil)
      guard addStatus == errSecSuccess else {
        throw PrivateAPIKeyStoreError.keychainFailure(addStatus)
      }
      return
    }

    guard updateStatus == errSecSuccess else {
      throw PrivateAPIKeyStoreError.keychainFailure(updateStatus)
    }
  }

  func delete(account: String) throws {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
    ]

    let status = SecItemDelete(query as CFDictionary)
    guard status == errSecSuccess || status == errSecItemNotFound else {
      throw PrivateAPIKeyStoreError.keychainFailure(status)
    }
  }
}
