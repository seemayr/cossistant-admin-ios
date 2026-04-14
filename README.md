# cossistant-admin-ios

Native iOS admin client for cossistant, built with SwiftUI and the shared `cossistant-admin-swift` package.

## Current scope

- Workspace profiles with secure API key storage
- Inbox browsing with filters, sorting, pagination, and realtime status
- Conversation detail with chat-style timeline, metadata, attachments, and base actions
- Contacts browsing
- Optional Google Translate message translations
- Optional OpenAI-assisted reply drafting

## Requirements

- Xcode 26 or newer
- iOS 26.0+
- Valid cossistant admin API credentials

## Run

1. Open `cossistant-admin-ios.xcodeproj` in Xcode.
2. Select the `cossistant-admin-ios` scheme.
3. Build and run on an iOS 26 simulator or device.
4. Add a workspace profile in Settings.
5. Optionally add Google Translate and OpenAI API keys in Settings to enable those features.
