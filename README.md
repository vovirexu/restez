# restez

**Twenty minutes on. One minute away from the glass.**

restez sits in the menu bar with an eye and the minutes to your next break. At zero, a glass card takes the middle of the screen for one minute and gives you something to do: look twenty feet away, blink slowly, drop your shoulders. It has no close button, so the minute happens.

![The break card, 41 seconds left](docs/break.jpg)

Between breaks the eye counts down. Every few minutes a pill drops under the notch to check your posture. Any click dismisses it. Left alone, it fades after two minutes.

![The posture pill under the notch](docs/posture.jpg)

When the minute is done the card says so, and one white button starts the next twenty.

![Break's over](docs/done.jpg)

## Install

macOS 26 or later, and the Command Line Tools (`xcode-select --install`).

From the repo folder:

```sh
make install
```

That builds the release binary, signs it with the first development identity on the Mac (ad-hoc if there is none), copies `restez.app` to `/Applications` and opens it. The app starts at login by default.

`make test` runs the logic checks. `make uninstall` removes the app, the login item and its settings.

## What it does

- **Menu bar.** Eye, minutes left, digits that do not jitter.
- **Break card.** Centered on the screen your pointer is on, above normal windows, on every desktop by default. One tip from a rotation of ten, a countdown and a thin progress line. No close button, no Escape, no keyboard focus.
- **Posture pill.** A glass capsule under the notch, one short line, a warm dot breathing underneath.
- **Sleep and lock.** Both countdowns pause. Nothing is used up while you are away, and a break never greets you the second you unlock.
- **Quiet.** No notifications, no network calls, no analytics, no Dock icon.

## Settings

Click or right-click the eye. Everything lives in that one menu, with the current value on each row.

| What | Choices | Default |
| --- | --- | --- |
| Break every | 10, 15, 20 minutes | 20 |
| Break length | 1 to 5 minutes | 1 |
| Posture check | 3, 5, 10 minutes | 5 |
| Bell at break | on, off | on |
| Show on all desktops | on, off | on |
| Start at login | on, off | on |

The bottom of the menu has **Take a break now**, **Pause reminders** and **Quit restez**. Pause stops both countdowns without quitting.

## How it is built

Swift and SwiftUI over AppKit, one binary, no dependencies. The card and the pill use the system glass effect, so they take their color from the wallpaper behind them and follow Reduce Motion. The menu bar item, the panels and the login item are native. No Dock icon.

The README images are rendered from [`docs/shots.html`](docs/shots.html) with `docs/export.sh`, so they can be regenerated when the UI changes. The wallpaper is by [Andrei Castanha](https://unsplash.com/photos/SkKDnhdxojU) on Unsplash.

## License

Public domain under the [Unlicense](LICENSE). Use it, change it, ship it.
