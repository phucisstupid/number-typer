# Number Typer

Number Typer is a native macOS app that types a sequence of numbers into a document or web editor. It sends a separate key press and release for each character. You can also copy the list with **Copy All** in Mac & Web mode.

## Build and run

Use macOS 13 or later with Xcode or the Xcode Command Line Tools installed. The build script compiles Swift for the current Mac, creates the app icon, and signs the app locally.

```sh
./build.sh
open "build/Number Typer.app"
```

To send keystrokes, enable Number Typer in **System Settings → Privacy & Security → Accessibility**. You may need to grant access again after rebuilding.

## Try a short sequence

1. Open a blank document or the included [offline typing test](Typing%20Test.html) in a browser.
2. Select **Mac & Web**. Set **From** to 1, **To** to 10, **Minimum digits** to Automatic, and **Between numbers** to Space.
3. Click **Start Typing**, then click in the editor during the five-second countdown.
4. Press **Esc** or click **Stop** to cancel.

The example types `01 02 03 04 05 06 07 08 09 10`. The offline test checks the text and counts keyboard events.

## Adjust the speed

Speed is measured in **numbers per second**. At 2 numbers per second, a four-digit number with no separator gets one key press every 125 milliseconds. Separators share the time allotted to the number that follows them.

You can also drag the slider in the floating progress window during the countdown or while typing. A change applies to the next key. Each mode keeps its own speed until you quit the app.

## Defaults

| Setting | Value |
| --- | --- |
| Range | 0 through 9999, inclusive |
| Minimum digits | Automatic |
| Between numbers | None |
| Target speed | 8 numbers per second |

Automatic padding uses the wider of the two range entries. The default sequence starts with `000000010002`. You can choose up to 12 digits and generate up to 1,000,000 numbers in one run.

## iPhone Mirroring

Open a blank note in iPhone Mirroring, select **iPhone Mirroring** in Number Typer, start typing, and click inside the mirrored note during the countdown. Test a short range first. macOS may expose only the mirroring window, so check that the cursor is in the note before typing starts.

The progress display counts numbers sent. It cannot verify what the destination received. Lower the speed if the editor misses characters.

## Tests

Run `./test.sh` from a logged-in macOS desktop session. The tests check formatting, range validation, timing, and keyboard events in memory. The optional WebKit test uses its own local window.

```sh
mkdir -p build
swiftc -swift-version 5 Sequence.swift Typing.swift Mirror.swift WebTest.swift -o build/web-test
./build/web-test
```
