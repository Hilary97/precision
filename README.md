# Precisión

A typing trainer for the iPhone, built for Rioplatense Spanish and the keys the Spanish
layout puts under your thumb: `ñ` on its own key, accented vowels, `¿` and `¡`.

Three ways to practise, one shared engine:

| Mode | What it is |
| --- | --- |
| **Drills** | Strict accuracy, no clock. A wrong key counts as an error and the cursor waits until you press the right one; three perfect passes master a drill. Ten drills unlock in order — home row, top row, bottom row, `ñ`, accents, uppercase, digits, punctuation, phrases — plus a remedial drill built from the keys you actually miss. |
| **Cascada** | Arcade mode. Words fall, you type them before they hit the bottom. Three lives, combo multiplier, best combo, score. |
| **Test de tiempo** | monkeytype-style timed test, 15 / 30 / 60 s. Reports PPM, raw PPM, accuracy and completed words, and keeps a best per duration. The clock starts on the first keystroke. |

Progress lives in `Application Support/Precision/progress.json`: drills mastered, lifetime
accuracy and keystrokes, per-key error profile (what feeds the remedial drills), and timed
test bests. A corrupt file loads as empty progress instead of crashing.

## How typing is read

The app never draws over the system keyboard in its default mode. iOS gives no API to
observe it, and a custom keyboard extension cannot host a text field, so the app puts a
borderless `UITextField` off to the side and lets the real Spanish keyboard type into it
with autocorrection, spell checking, smart quotes and dashes, and inline prediction all
off — every press is the player's own, which is the only reason per-key accuracy is
measurable.

That field reports its whole text on each change, never the keystroke. Feeding that text
back into an engine re-judges characters already accepted and scores an error per
keystroke, so the views diff it: `TypingDelta.appended(accepted:incoming:)` keeps only the
tail beyond the accepted prefix, which also absorbs slide-typing keyboards that insert
several characters at once.

A QWERTY drawn by the app is kept as an optional input mode (Stats → Teclado), with the
next key highlighted and haptics on each press.

## Structure

| Path | What lives there |
| --- | --- |
| `Core/` | Pure Swift package: drill engine, Cascada engine, timed test engine, Spanish curriculum, progress. No UI, no UIKit. |
| `App/` | SwiftUI app: three modes, drill list, stats, the two input paths. |
| `Scripts/` | Test runner, deploy script, icon generator. |
| `odd/tasks/precision-drills.md` | The feature document: verbatim requests, derived specs (`S1…S16`), tasks, decisions. |

`App/` and `Core/Sources/PrecisionCore/` are two file-system-synchronized groups of the
same target, so the core compiles into the app without a package dependency while its
tests still run headless on macOS.

Every engine is time-free: the clock belongs to the view, which hands measured deltas to
`advance(by:)`. That keeps the engines deterministic and testable, and lets a backgrounded
app clamp time instead of skipping it.

## Commands

```bash
./Scripts/test.sh               # core test suite (103 tests), no simulator needed
./Scripts/deploy.sh             # build, install and launch on the iPhone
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
passes, that each isolated drill only uses the keys it announces, and that a single space
separates words — the strict drill asks one press per character, so two spaces would mean
two presses to change word.

## Notes

- Words and phrases are Spanish, stored accent-aware; the Cascada pool and the timed test
  share an accent-free subset, because holding a key for an accent is unplayable in
  real time. The `ñ` keeps its own key and stays in the pool.
- `odd/tasks/precision-drills.md` is the source of truth for *why* each rule exists; the
  tests name the spec they pin.
