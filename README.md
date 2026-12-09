# restez
![The break card, 41 seconds left](docs/break.jpg)

**Twenty minutes on. One minute away from the screen.**

Restez is a native macOS app that lives in your menu bar, when its time for a break a beautifully designed glass card takes the middle of the screen and gives you something to do: look twenty feet away, blink slowly, drop your shoulders.

![Break's over](docs/done.jpg)

![The posture pill under the notch](docs/posture.jpg)

> Every few minutes a pill drops under the notch to check your posture. A click dismisses it.

## Install

macOS 26 or later. One line installation:

```sh
curl -fsSL https://raw.githubusercontent.com/vovirexu/restez/main/install.sh | sh
```

It downloads the latest release, puts `restez.app` in Applications and opens it. If macOS asks the first time, right-click the app and choose Open.

To uninstall, turn off **Start at login** in its menu, then drag `restez.app` from Applications to the Trash.

<details>
<summary>Build from source</summary>

Xcode Command Line Tools (`xcode-select --install`), then from the repo folder:

```sh
make install
```

</details>

## What it does

- **Menu bar.** App icon and minutes left
- **Break card.** Centered on the screen your pointer is on, above normal windows, on every desktop by default. One tip from a rotation of ten, a countdown and a thin progress line. No close button, no Escape, no keyboard focus.
- **Posture pill.** A glass capsule under the notch, one short line, a warm dot breathing underneath.
- **Sleep and lock.** Both countdowns pause. Nothing is up while you are away, and a break never greets you the second you unlock.
- **Quiet.** No notifications, no analytics, no Dock icon.

Click or right-click the eye. Everything lives in that one menu.

| What | Choices | Default |
| --- | --- | --- |
| Break every | 10, 15, 20 minutes | 20 |
| Break length | 1 to 5 minutes | 1 |
| Posture check | 3, 5, 10 minutes | 5 |
| Bell at break | on, off | on |
| Show on all desktops | on, off | on |
| Start at login | on, off | on |
