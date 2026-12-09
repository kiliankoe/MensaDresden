fastlane documentation
----

# Installation

Make sure you have the latest version of the Xcode command line tools installed:

```sh
xcode-select --install
```

For _fastlane_ installation instructions, see [Installing _fastlane_](https://docs.fastlane.tools/#installing-fastlane)

# Available Actions

## iOS

### ios beta

```sh
[bundle exec] fastlane ios beta
```

Build and upload a new build to TestFlight

### ios release

```sh
[bundle exec] fastlane ios release
```

Build and upload a new build to App Store Connect (no submission)

### ios screenshots

```sh
[bundle exec] fastlane ios screenshots
```

Generate localized App Store screenshots

### ios screenshots_duo

```sh
[bundle exec] fastlane ios screenshots_duo
```

Generate localized App Store screenshots on a booted iPhone Duo simulator

### ios screenshots_watch

```sh
[bundle exec] fastlane ios screenshots_watch
```

Generate localized App Store screenshots on the Apple Watch Ultra simulator

### ios upload_screenshots

```sh
[bundle exec] fastlane ios upload_screenshots
```

Upload existing screenshots to App Store Connect

### ios download_metadata

```sh
[bundle exec] fastlane ios download_metadata
```

Download App Store metadata into fastlane/metadata

### ios upload_metadata

```sh
[bundle exec] fastlane ios upload_metadata
```

Upload App Store metadata without uploading a build

### ios upload_metadata_and_screenshots

```sh
[bundle exec] fastlane ios upload_metadata_and_screenshots
```

Upload App Store metadata and existing screenshots

----

This README.md is auto-generated and will be re-generated every time [_fastlane_](https://fastlane.tools) is run.

More information about _fastlane_ can be found on [fastlane.tools](https://fastlane.tools).

The documentation of _fastlane_ can be found on [docs.fastlane.tools](https://docs.fastlane.tools).
