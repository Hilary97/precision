# Precisión

An iPhone typing-accuracy trainer for Spanish. No clock, no rush: a wrong key counts as
an error and the cursor waits until you press the right one. Three perfect passes master
a drill, and drills unlock in order — home row, top row, bottom row, `ñ`, accents,
uppercase, digits, punctuation, phrases.

## Why the app draws its own keyboard

iOS gives no API to read or replace the system keyboard, and a custom keyboard extension
cannot host a text field. A typing trainer therefore has to render its own QWERTY, which
is also what makes per-key accuracy measurable at all: the system keyboard would
autocorrect the mistakes away. The drawn layout follows the Spanish iPhone keyboard —
`ñ` on its own key, accented vowels and `¿`/`¡` behind press-and-hold with a drag.

## Structure

| Path | What lives there |
| --- | --- |
| `Core/` | Pure Swift package: drill engine, Spanish curriculum, progress. No UI, no UIKit. |
| `App/` | SwiftUI app: keyboard, drill screen, drill list, stats. |
| `Scripts/` | Test runner, deploy script, icon generator. |
| `odd/tasks/precision-drills.md` | The feature document: verbatim specs, tasks, decisions. |

`App/` and `Core/Sources/PrecisionCore/` are two file-system-synchronized groups of the
same target, so the core compiles into the app without a package dependency while its
tests still run headless on macOS.

## Commands

```bash
./Scripts/test.sh          # core test suite, no simulator needed
./Scripts/deploy.sh        # build, install and launch on the iPhone
swift Scripts/make-icon.swift   # regenerate AppIcon
```

The deploy script defaults to the device UDID below; override with `DEVICE_ID=...`.

## Signing

The app is signed with the free **Personal Team 26FK2RH8F9** (`com.hilario.precision`),
so the signature expires **7 days** after each build. Run `./Scripts/deploy.sh` again to
reinstall. Xcode must be selected as the developer directory:

```bash
sudo xcode-select -s /Applications/Xcode.app
# or export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
```

Target device: iPhone 16 Pro Max (`iPhone17,2`), iOS 27.2.1,
UDID `00008140-000200893611801C`.

## Adding a drill

Add an entry to `Curriculum.standard` in `Core/Sources/PrecisionCore/Curriculum.swift`
and run the tests: they check that ids are unique, that every drill requires three perfect
passes, and that each isolated drill only uses the keys it announces.
