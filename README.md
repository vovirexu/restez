# restez

A menu bar app that makes you rest your eyes. Eye icon with the minutes left;
when the count runs out, a glass card asks for a short break and will not let
you click it away until the minute is up. Every few minutes a small pill under
the notch reminds you to sit up.

## Build and install

```sh
make test      # core logic: countdowns, wording, rotation, settings
make install   # builds, signs, copies to /Applications, launches
make uninstall # removes the app and the login agent
```

Requires macOS 26 or later and the command line developer tools. No Xcode
project, no dependencies.

## What it does

- **Menu bar:** eye glyph and minutes to the next break. Both mouse buttons
  open the same menu.
- **Break:** centered glass card, one rotating tip, countdown. No close button.
  When the minute ends the card turns into "Break's over" with one button.
- **Posture:** glass pill under the notch every few minutes, direct reminder
  text with a warm dot and a slow breath of light on its rim. Any click
  dismisses it; an untouched pill fades after two minutes.
- **Sleep and lock pause both countdowns.** Nothing is used up while you are
  away, and a break never greets you the second you unlock.
- **Every desktop.** Both reminders stay with you when you switch desktops.
  Untick "Show on all desktops" to keep them on the one you were on.

## Settings

Live in the right-click menu: break every 10/15/20 minutes, rest 1–5 minutes,
posture check 3/5/10 minutes, bell on/off, show on all desktops, start at
login, pause, quit.

Break every 20 · rest 1 minute · posture 5 are the defaults.

## Where things live

```
Sources/RestezCore/   pure logic: Countdown, ClockText, Rotator, Settings, Lines
Sources/restez/       AppKit + SwiftUI: status item, panels, views, login item
Tests/                XCTest coverage for the core
```
