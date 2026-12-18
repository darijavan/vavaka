# Releasing

How each platform's build reaches its store or host, and the one-time setup each needs.
Every release goes out from a clean commit, built with the Flutter version pinned in `.fvmrc`, after
`flutter analyze` and `flutter test` pass.

Versions come from the commits, not by hand. `scripts/version.sh` takes the latest `vX.Y.Z` tag and
bumps it by the Conventional Commit subjects (the squash-merged PR titles) since then: a breaking
change (`feat!:`, or a `BREAKING CHANGE:` footer) bumps the major version, `feat` the minor, and
`fix` or `perf` the patch. Other types leave it as is. Once tagging is on (below), CI's `release`
job tags the result on every push to `main` and publishes a GitHub release with notes from the
merged PRs. Every build (Android, iOS, macOS) uses the version as its version name and in
Settings. So the PR title decides the bump: the repository squash-merges with the PR title as the
commit title and the PR description as its body. A line starting with `BREAKING CHANGE:` in the
description makes a major bump.

The store uploads (Google Play and TestFlight) run only for pushes whose PRs change the app:
`feat`, `fix`, `perf` or a breaking change. A push whose PRs are all `docs`, `ci`, `chore`,
`refactor`, `test` or `style` ships nothing to the stores. To ship such a change anyway, title its
PR `fix:` or `perf:`. CI judges the commits since the last one it shipped, which the `shipped`
branch marks. So a change whose tests or `release` job
were cancelled or failed still ships with the next push. An upload job that fails doesn't get that
second chance: use "Re-run failed jobs" on it ("Re-run all jobs" would find nothing left to ship).
Keep the `shipped` branch, and don't move it by hand: anyone with write access can, which would
skip or repeat uploads. Uploads switched on later start with the next change after that.

### Before v1 is published

Until v1 is out, the version stays at 1.0.0. The repository variable `RELEASE_TAGGING` is unset,
so the `release` job tags nothing, and with no tag `scripts/version.sh` gives the version in
`pubspec.yaml`. Builds still reach the stores, as 1.0.0 with increasing build numbers.

Once v1 is published, tag the commit that went out and turn tagging on, before merging anything
else: App Store Connect rejects further 1.0.0 uploads once 1.0.0 is approved. Bumps then count from
that commit, so the next release covers everything merged since it:

```sh
gh release create v1.0.0 --target <published commit> --title v1.0.0 --generate-notes
gh variable set RELEASE_TAGGING --body true
```

Run `git fetch --tags` before releasing from this machine, so it computes the same version as CI.
Build numbers are the current Unix time, so they always increase.

| Platform | Destination | How | Automatic? |
|---|---|---|---|
| Web | Cloudflare Pages (vavaka.app) | [darijavan/vavaka-web](https://github.com/darijavan/vavaka-web) | See that repository |
| Android | Google Play | `scripts/play.sh` | CI `upload-play` job uploads each push to `main` that changes the app to internal testing, once enabled |
| iOS, macOS | TestFlight (App Store Connect) | `scripts/testflight.sh` | CI `upload-testflight` job uploads each push to `main` that changes the app, once enabled |
| Windows, Linux | None yet | n/a | n/a |

## Android: Google Play

App ID: `com.darijavan.vavaka`. Release builds are signed with the upload key named in
`android/key.properties`. Without that file they fall back to the debug key, which Play rejects.

### One-time setup

1. **Developer account.** Sign up at [play.google.com/console](https://play.google.com/console)
   (one-time fee). New personal accounts must run a closed test with a minimum number of testers
   for a minimum number of days before they can publish to production. Play Console shows the
   current requirement.
2. **Create the app.** In Play Console, click Create app. Fill in the name, the default language,
   app (not game), free, and the declarations. The package name is fixed by the first upload.
3. **Create the upload key.** Keep the file and its password outside the repo and back them up:

   ```sh
   keytool -genkey -v -keystore ~/vavaka-upload.jks -keyalg RSA -keysize 2048 \
     -validity 10000 -alias upload
   ```

   keytool makes a PKCS12 keystore, where the key password is the store password. CI relies on
   that. Play App Signing is on by default: Google holds the key that signs what users install,
   and this key only proves uploads come from you. If you lose it, Play Console can reset it
   (Setup > App signing).
4. **Point the build at it.** Create `android/key.properties`, which git ignores:

   ```properties
   storeFile=/Users/<you>/vavaka-upload.jks
   storePassword=<password>
   keyAlias=upload
   keyPassword=<password>
   ```

5. **Upload the first release by hand.** Google rejects API uploads until the app has one.
   Build the bundle:

   ```sh
   flutter build appbundle --release --build-number=$(date +%s)
   ```

   Then go to Play Console > Test and release > Testing > Internal testing, create a release,
   upload `build/app/outputs/bundle/release/app-release.aab`, add a tester list, and roll it out.
6. **App content and store listing.** The Play Console dashboard lists what each track still
   needs: privacy policy URL, data safety form, content rating, target audience, ads declaration,
   and the store listing (description, 512×512 icon, 1024×500 feature graphic, phone screenshots).
   Wider tracks require all of them.
   The texts, images and form answers are in [store/play](../store/play/README.md), and the
   privacy policy is [PRIVACY.md](../PRIVACY.md).
7. **Service account for uploads.**
   1. In the [Google Cloud console](https://console.cloud.google.com), pick or create a project.
      Enable the **Google Play Android Developer API** for it.
   2. Go to IAM & Admin > Service accounts and create one. It needs no Cloud roles. Under Keys,
      add a JSON key and download it. Keep the file outside the repo.
   3. In Play Console > Users and permissions, invite the service account's email. Under app
      permissions for Vavaka, grant release rights: testing tracks, and production too if CI or the
      script should release there. The access can take a while to start working.

### Releasing from this machine

```sh
PLAY_SERVICE_ACCOUNT=~/path/to/key.json scripts/play.sh
```

- `PLAY_TRACK`: `internal` (the default), `alpha` (closed testing), `beta` (open testing) or
  `production`.
- `PLAY_STATUS`: `completed` (the default) rolls the release out. Use `draft` while the app
  itself is still a draft in Play Console.

The script refuses to run with uncommitted changes or the wrong Flutter version. It runs the
checks, builds the bundle and uploads it, then sets the track to that release in a single edit.

### Automatic uploads from CI

The `upload-play` job in `.github/workflows/flutter-checks.yml` runs `scripts/play.sh` each time
a push to `main` changes the app (see above). It uploads to the internal track. It is off until
you set it up:

1. In GitHub, go to Settings > Environments, create `play`, and limit its deployment branches to
   `main`. Because the secrets live in this environment rather than the repository, a workflow
   pushed on another branch can't read them.
2. Add the secrets to that environment, and set the variable that turns the job on. The password
   must not contain a backslash, because Java properties files read it as an escape.

   ```sh
   base64 -i ~/vavaka-upload.jks | gh secret set PLAY_UPLOAD_KEYSTORE --env play
   gh secret set PLAY_UPLOAD_KEY_PASSWORD --env play   # prompts for the keystore password
   gh secret set PLAY_SERVICE_ACCOUNT_JSON --env play < ~/path/to/key.json
   gh variable set PLAY_UPLOADS --body true            # only after step 5 above
   ```

To move a build from internal testing to closed or open testing or production, promote the
release in Play Console. You can also run the script locally with `PLAY_TRACK` set.

## iOS and macOS: TestFlight

`scripts/testflight.sh` archives and exports a signed iOS IPA and a signed macOS `.pkg` with
`xcodebuild`, and uploads both with `xcrun altool` once both have built. CI runs it for each push to
`main` that changes the app, once set up (below), and you can run it from a Mac.

The iOS build uploads first. If the macOS upload then fails, the iOS build is already in App Store
Connect. Fix the cause and run the script again, which uploads both under a new build number.

One-time setup:

1. In App Store Connect, create the app record for bundle ID `com.darijavan.vavaka`, then add the
   macOS platform to it so both apps share one record.
2. Under Users and Access > Integrations > Keys, create an API key with the App Manager role and move
   the downloaded `AuthKey_<KEY_ID>.p8` to `~/.appstoreconnect/private_keys/`.
3. Sign in to Xcode (Settings > Accounts) with the team's Apple ID so automatic signing can create the
   distribution certificates (including the Mac Installer one) and profiles. This needs the Account
   Holder or Admin role.

Then release with `ASC_KEY_ID=… ASC_ISSUER_ID=… scripts/testflight.sh`.

The iOS IPA includes the Apple Watch app (`ios/VavakaWatch`, bundle ID
`com.darijavan.vavaka.watchkitapp`), which ships with the iPhone app under the same record and takes
its version and build number. Automatic signing registers its App ID and profile on the first
signed build. The same goes for its complications extension (bundle ID
`com.darijavan.vavaka.watchkitapp.widgets`) and the App Group `group.com.darijavan.vavaka` the two
share: if the first upload after they were added fails on signing, add the App Group to both App IDs
in the Apple Developer portal (Identifiers) and run it again. App Store review (not TestFlight) also needs Apple Watch screenshots for
the version.

The iPhone (6.9" and 6.1"), iPad (13") and Mac screenshots are in `store/app-store/images`,
rendered from the app by `scripts/store_images.sh` at the sizes App Store Connect asks for. The
Apple Watch app is native SwiftUI, so its screenshots come from a watch simulator in Xcode instead,
for example a Series 10 46 mm at 416 × 496.

### Automatic uploads from CI

The `upload-testflight` job in `.github/workflows/flutter-checks.yml` runs `scripts/testflight.sh`
on a macOS runner each time a push to `main` changes the app. Nobody is signed in to Xcode
there, so `xcodebuild` signs with an API key instead: the archives with your Apple Development
identity, and the exports with the team's cloud-managed distribution certificates. It is off until
you set it up:

1. **API key with the Admin role.** Only an Admin key may use cloud-managed distribution
   certificates. In App Store Connect > Users and Access > Integrations > Keys, create one
   (or reuse an existing Admin key) and download its `.p8`.
2. **Export the development identity.** In Keychain Access, under My Certificates, right-click
   "Apple Development: …", choose Export, save it as a `.p12` with a password.
   The iOS archive needs a development profile, which Apple only issues once the team has at
   least one registered iOS device (an iPhone that has run the app from Xcode counts).
3. In GitHub, go to Settings > Environments, create `testflight`, and limit its deployment
   branches to `main`.
4. Add the secrets to that environment and turn the job on:

   ```sh
   gh secret set ASC_KEY_ID --env testflight --body <KEY_ID>
   gh secret set ASC_ISSUER_ID --env testflight --body <ISSUER_ID>
   gh secret set ASC_KEY_P8 --env testflight < ~/path/to/AuthKey_<KEY_ID>.p8
   base64 -i ~/path/to/development.p12 | gh secret set APPLE_DEVELOPMENT_P12 --env testflight
   gh secret set APPLE_DEVELOPMENT_P12_PASSWORD --env testflight   # prompts for the .p12 password
   gh variable set TESTFLIGHT_UPLOADS --body true
   ```

The development certificate expires after a year. Export the renewed one and update
`APPLE_DEVELOPMENT_P12` when it does, or when you revoke or replace it on your Mac. If the macOS
export ever fails for lack of a Mac Installer Distribution certificate, export that identity too
and import it alongside the development one in the job.

## Web: vavaka.app

The website is a separate Next.js app in [darijavan/vavaka-web](https://github.com/darijavan/vavaka-web),
whose CI deploys it to the Cloudflare Pages project `vavaka`. It reads the prayers in `data/` from this
repository, pinned as a submodule. Dependabot looks for changes there once a day, and CI merges and
deploys them when its tests pass.

## Windows and Linux

These platforms aren't published to any store yet.
