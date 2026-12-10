[![restez — twenty minutes on, one minute away](docs/hero.jpg)](https://github.com/vovirexu/restez/releases/latest)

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
