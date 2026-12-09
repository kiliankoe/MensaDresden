<h1>Mensa Dresden
<img src="https://user-images.githubusercontent.com/2625584/66001401-b2137d00-e4a1-11e9-919a-edb5c9635ec0.png" align="right" width="128" />
</h1>

Looking to see what's for lunch today?

<a href="https://apps.apple.com/us/app/mensa-dresden/id1481891701?ls=1"><img src="https://user-images.githubusercontent.com/2625584/67429359-4b850900-f5e0-11e9-8c0f-467dd638b556.png" alt="app store" width="160"></a>

If you're interested in how this app communicates with the Studentenwerk Dresden server to fetch meal information, your recent Emeal transactions or how it reads your Emeal balance via NFC, check out [EmealKit](https://github.com/kiliankoe/emealkit).

<p>
  <img src="docs/screenshots/menu.png" width="200" alt="Menu" />
  <img src="docs/screenshots/emeal.png" width="200" alt="Emeal" />
  <img src="docs/screenshots/meal.png" width="200" alt="Meal" />
  <img src="docs/screenshots/canteens.png" width="200" alt="Canteens" />
</p>

## Development setup (Tuist)

This repository uses [Tuist](https://tuist.dev) manifests (`Project.swift`) instead of manually editing the Xcode project file.

### Generate the project

```bash
tuist generate
```

This opens `MensaDresden.xcworkspace` in Xcode.

### Fixture mode (stable local data)

The app supports a fixture data mode with static canteens, opening hours and meals.

- In debug builds, enable it in `Settings > Developer > Use fixture data`.
- For automated runs, force it via environment:

```bash
MENSA_DATA_MODE=fixtures
```

This is what the screenshot UI tests use, so screenshots are independent of live API timing (weekends, holidays, current serving windows).

### Onboarding and "What's new"

On launch the app shows an onboarding after a fresh install and a "What's new" sheet after an update, see `LaunchNotice`. UI tests, screenshots and the `MENSA_DATA_MODE` override never show them. Launch with `--show-onboarding` or `--show-whats-new` to force one. A release with changes to show replaces the list in `WhatsNewView.features` and raises `WhatsNewView.version`.

### Shared code

`MensaCore/` holds the code that the app, the watch app and the unit tests share. The widgets only compile `MensaCore/Common/`, so they don't link the packages the rest needs, such as TelemetryDeck. Each of these targets compiles the code as part of its own sources, so it is not a separate module and needs no `public` modifiers. `Project.swift` lists the packages once, as `commonDependencies` and `coreDependencies`. `MensaCore/` also holds `Localizable.xcstrings`, the String Catalog of the apps and widgets.

### Widgets

The `MensaWidgets` extension reads the user's settings, favorites, last Emeal scan and Autoload credentials through the `group.io.kilian.MensaDresden` app group, which is shared by its user defaults suite and keychain access group. Anything a widget needs therefore has to be stored there. Widgets follow the fixture data mode setting in the app, but not the `MENSA_DATA_MODE` launch override.

### Shortcuts

The App Intents in `MensaDresden/Intents/` offer a "Get Meals" action for Shortcuts and Siri, open a canteen's menu, and make canteens findable in Spotlight. They can run without the app's UI, so they load data through `WidgetData` like the widgets do, and they read the user's settings from the app group. `CanteenEntity` lives in `MensaCore/Common/` because the widget configuration uses it too. The App Shortcut phrases are localized in `MensaDresden/AppShortcuts.xcstrings` (English and German), every other string in the shared String Catalog.

### Unit tests

`MensaDresdenTests` tests parts of `MensaCore/` and the widgets' shared logic. It compiles those sources directly instead of hosting the app:

```bash
xcodebuild test -workspace MensaDresden.xcworkspace -scheme MensaDresden \
  -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:MensaDresdenTests
```

### Typical workflow

1. Make project changes in `Project.swift` (targets, dependencies, settings, schemes).
2. Regenerate with `tuist generate`.
3. Build/test in Xcode or with `xcodebuild`.

### Useful commands

```bash
tuist version
tuist dump
tuist generate --no-open
```

### Building & releasing

Builds and releases run locally via fastlane (this project no longer uses Xcode Cloud). Authentication uses an App Store Connect API key — set these (e.g. in a gitignored `.envrc.local`):

```bash
export ASC_KEY_ID="..."
export ASC_ISSUER_ID="..."
export ASC_KEY_FILEPATH="/absolute/path/to/AuthKey_XXXXXXXX.p8"
```

Build and upload a TestFlight build:

```bash
fastlane ios beta
```

Build and upload to App Store Connect (without submitting for review):

```bash
fastlane ios release
```

Both lanes run `tuist generate` first, derive the next build number from the latest TestFlight build, and produce a signed App Store `.ipa`. Signing uses the project's automatic signing, so the distribution certificate/profile must be available in the local keychain.

### App Store screenshots

Fastlane is configured for automated localized screenshots using the `Screenshots` and `WatchScreenshots` UI test targets.

```bash
fastlane ios screenshots
```

This generates fresh screenshots in `appstore_screenshots` and clears the previous ones. The devices and languages (and other snapshot options) are configured in `fastlane/Snapfile`. The Apple Watch screenshots come from `fastlane ios screenshots_watch` on the Apple Watch Ultra 4 (49mm) simulator, which `screenshots` runs at the end, since `snapshot` doesn't run watchOS UI tests.

iPhone Duo screenshots come from a separate lane, since `snapshot` boots the simulator closed and only Xcode's Device Hub can open it. After `fastlane ios screenshots`, boot the iPhone Duo simulator and run the lane twice: once open in landscape for the menu, once closed for the week overview, Emeal and the canteen list on the outer display.

```bash
fastlane ios screenshots_duo
```

To upload screenshots to App Store Connect (without uploading a build or metadata), which replaces every screenshot set of each language, the iPhone Duo's included:

```bash
fastlane ios upload_screenshots
```

### App Store metadata

Fastlane is also configured for localized App Store metadata (name, subtitle, description, keywords, release notes, URLs, review info).

Pull the current metadata from App Store Connect into `fastlane/metadata`:

```bash
fastlane ios download_metadata
```

Upload metadata only (without build and without screenshots):

```bash
fastlane ios upload_metadata
```

Upload metadata and already-generated screenshots together:

```bash
fastlane ios upload_metadata_and_screenshots
```
