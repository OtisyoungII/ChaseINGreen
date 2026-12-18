# ChaseINGreen 1.1.1 Apple release source

Both Release archives used the same app files on December 17, 2026. The branch release/apple-1.1.1-20261217 reconstructs the archive inputs on the published e4942b6 baseline, including seven working-tree source edits absent from the local 54991cd snapshot. The later 42617fd Discover changes are excluded.

| Platform | Tag | CURRENT_PROJECT_VERSION | Archive UTC |
| --- | --- | --- | --- |
| iPhone and iPad | ios-v1.1.1-2612.17.5 | 2612.17.5 | 23:39:41 |
| Native Mac | macos-v1.1.1-2612.17.6 | 2612.17.6 | 23:37:28 |

Xcode 27B52 used the ChaseINGreen project and scheme with MARKETING_VERSION=1.1.1 and the per-platform overrides above. The project defaults remain unchanged. Both bundles specified https://api.otisexecutionsystems.com/chaseingreen. The Mac upload was for TestFlight only.

The two pre-upload checks matched the same 195 tracked files under ChaseINGreen. The SHA-256 list was generated from the reconstructed files after matching each to the original SHA-1 input manifest. Run the following from the repository root in a checkout with original line endings.

    shasum -a 256 -c releases/apple-1.1.1/source.sha256

The manifest covers app sources and assets. Project metadata, package resolution and tests are included in Git outside that manifest. No signed archives or signing materials are included.
