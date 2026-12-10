[![restez — twenty minutes on, one minute away](docs/hero.jpg)](https://github.com/vovirexu/restez/releases/latest)

Restez is a native macOS app that lives in your menu bar. When it is time for a break, a beautifully designed glass card takes the middle of the screen and gives you something to do: look twenty feet away, blink slowly, drop your shoulders.

## Install

Open [the latest release](https://github.com/vovirexu/restez/releases/latest) and download **restez.dmg**. Open it, drag **restez** into Applications, then open it.

The app is signed but not notarized, so the first launch may be blocked. Right-click **restez** in Applications, choose **Open**, then **Open** again. If macOS only offers **Done**, allow it under **System Settings → Privacy & Security → Open Anyway**. After that it opens normally, and updates itself from its menu.

To uninstall, turn off **Start at login** in its menu, then drag `restez.app` from Applications to the Trash.

<details>
<summary>Build from source</summary>

Xcode Command Line Tools (`xcode-select --install`), then from the repo folder:

```sh
make install
```

</details>

## What it does

- **Menu bar.** Eye, minutes left, digits that do not jitter. The eye half closes while a break runs, and a small person stands in while a posture check is up.
- **Break card.** Centered on the screen your pointer is on, above normal windows, on every desktop by default. One tip from a rotation of ten, a countdown and a thin progress line. No close button, no Escape, no keyboard focus.
- **Posture pill.** A glass capsule under the notch, one short line, a warm dot breathing underneath.
- **Sleep and lock.** Both countdowns pause. Nothing is used up while you are away, and a break never greets you the second you unlock.
- **Updates itself.** The last row of the menu shows the version, quietly gray while it is current. When a newer release exists it reads **Update available**, and one click installs it, checks the download against its SHA-256, and restarts the app.
- **Quiet.** No notifications, no analytics, no Dock icon. The only network call is the update check, every six hours.

![The posture pill under the notch](docs/posture.jpg)

> Every few minutes a pill drops under the notch to check your posture. A click dismisses it.

## Settings

Click or right-click the eye. Everything lives in that one menu.

| What | Choices | Default |
| --- | --- | --- |
| Break every | 10, 15, 20 minutes | 20 |
| Break length | 30 seconds, 1, 2, 3 minutes | 1 minute |
| Posture check | off, 3, 5, 10 minutes | 5 minutes |
| Sound cues | on, off | on |
| Show on all desktops | on, off | on |
| Start at login | on, off | on |
