<img src="docs/hero.jpg" alt="A closed laptop on a dark desk. Blue light shines out of the gap under the lid. Headline: Lid closed. Still awake." width="100%">

# Blue Awake

Close your MacBook and let it keep working. Blue Awake lives in the menu bar and keeps your Mac awake, also with the lid closed. No screen or charger needed.

It is free, it has no ads and it sends nothing anywhere.

## Install

Open Terminal, paste this line and press Return:

```sh
curl -fsSL https://raw.githubusercontent.com/zDefault-dev/blue-awake/main/install.sh | bash
```

Then look for the eye in your menu bar, at the top right. You need macOS 13 or newer. It runs on Apple silicon and Intel.

<details>
<summary>I would rather download it myself</summary>

Get `Blue-Awake.zip` from the [latest release](https://github.com/zDefault-dev/blue-awake/releases/latest), open it and move Blue Awake into Applications.

Blue Awake is not registered with Apple, so macOS blocks the first start of an app you downloaded in a browser. If you trust it, open System Settings, go to Privacy & Security and choose Open Anyway.

</details>

## How it looks

| Off | On | With a timer |
| :-- | :-- | :-- |
| <img src="docs/panel-off.png" alt="Blue Awake is off. The eye is closed and the text says: Normal sleep." width="250"> | <img src="docs/panel-on.png" alt="Blue Awake is on. The eye is open and the text says: Staying awake. You can close the lid." width="250"> | <img src="docs/panel-timer.png" alt="Blue Awake is on with a timer. The text says: Off in 1 h 42 min." width="250"> |

The eye in the menu bar always tells you what is going on:

| | |
| :-- | :-- |
| <img src="docs/eye-closed.png" alt="Closed eye" width="36"> | Your Mac sleeps as usual |
| <img src="docs/eye-open.png" alt="Open eye" width="36"> | It stays awake |
| <img src="docs/eye-battery.png" alt="Open eye with a dot" width="36"> | It stays awake and runs on battery |

Click the eye to open the window. Right-click it to switch on or off right away.

## It knows when to stop

Blue Awake switches itself off

- after 1, 2 or 4 hours, if you want that
- when the battery gets low. You choose the limit, from 5 to 50 %
- in Low Power Mode on battery
- when your Mac gets too hot with the lid closed

If you quit the app or it crashes, your Mac sleeps as usual again.

> [!WARNING]
> Do not put your MacBook into a bag while Blue Awake is on and the lid is closed. It can get hot.

## From a script

`"/Applications/Blue Awake.app/Contents/MacOS/Blue Awake" --on` and `--off` flip the switch of the running app. The state is in `~/Library/Application Support/Blue Awake/state.json`.

## Why it asks for your password

macOS only lets an administrator change what happens when the lid is closed. That is why the normal macOS password window appears when you switch it on. Blue Awake never sees your password and never saves it. Switching off needs no password.

Click Cancel if you don't want that. Your Mac then stays awake only while the lid is open.

<details>
<summary>What happens in the background</summary>

With your permission, macOS starts a tiny watcher that runs `pmset -a disablesleep 1`. It checks once a second if Blue Awake is still running and still switched on. If not, it runs `pmset -a disablesleep 0` and ends. You can read it in [LidGuard.swift](Sources/LidGuard.swift).

</details>

## Remove it

```sh
curl -fsSL https://raw.githubusercontent.com/zDefault-dev/blue-awake/main/uninstall.sh | bash
```

This removes the app and its settings.

## Build it yourself

You need Apple's command line tools (`xcode-select --install`).

```sh
git clone https://github.com/zDefault-dev/blue-awake.git
cd blue-awake
./build.sh
open "build/Blue Awake.app"
```

Before every release, a Mac at GitHub builds the app, switches it on and off, crashes it on purpose, installs it and removes it again.

## License

[MIT](LICENSE). Designed by [Blaubeermus](https://blaubeermus.com).
