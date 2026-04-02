# LofiNotify

Desktop notifications for the pomodoro timer in **Chill With You Lo-Fi Story**.

The game has a built-in pomodoro timer but no way to notify you when sessions end.
This mod hooks into the timer and sends Linux desktop notifications via `notify-send`.
## Screenshots

Starting a pomodoro session:
![Start](./assets/start.png)

Breaking:
![Break](./assets/break.png)

Pomodoro complete:
![Complete](./assets/complete.png)

## Events

| Event | When |
|---|---|
| POMODORO_START | New pomodoro session started |
| WORK_END | Work timer reached zero, break starting |
| BREAK_END | Break timer reached zero, back to work |
| POMODORO_COMPLETE | All loops finished |
| TIMER_RESET | User stopped the timer early |

## Install (from release)

Download the release zip and extract it.

```
cd LofiNotify
./install.sh
```

The script will:
- Download BepInEx 5.4 if not already present
- Copy the plugin and watcher into the game directory
- Set up a systemd user service for notifications
- Generate an uninstall script at `<game dir>/lofinotify/uninstall.sh`

After installing, you can delete the downloaded folder.

Set the Steam launch option for the game:

```
WINEDLLOVERRIDES="winhttp=n,b" %command%
```

If the game directory isn't auto-detected, pass it explicitly:

```
GAME_DIR=/path/to/game ./install.sh
```

## Uninstall

```
"<game dir>/lofinotify/uninstall.sh"
```

## Build from source

Requires .NET SDK 8.0+ (`dotnet-sdk` on Arch).

The project references game DLLs and BepInEx at build time. Both must be present
in the game directory before building.

Install BepInEx into the game directory if you haven't already:

Change the `/path/to/Chill with You Lo-Fi Story` directory to your game install directory

```
BEPINEX_VERSION=5.4.23.2
curl -fSL "https://github.com/BepInEx/BepInEx/releases/download/v${BEPINEX_VERSION}/BepInEx_win_x64_${BEPINEX_VERSION}.zip" -o /tmp/bepinex.zip
unzip -o /tmp/bepinex.zip -d "/path/to/Chill with You Lo-Fi Story"
rm /tmp/bepinex.zip
```

Then create `LofiNotifyPlugin/GameDir.props` pointing to your game install:

```xml
<Project>
  <PropertyGroup>
    <GameDir>/path/to/Chill with You Lo-Fi Story</GameDir>
  </PropertyGroup>
</Project>
```

Build:

```
cd LofiNotifyPlugin
dotnet build -c Release
```

Package a release zip:

```
./release.sh 1.1.0
```

Output goes to `dist/LofiNotify-1.1.0.zip`.

## How it works

A BepInEx plugin (`LofiNotifyPlugin.dll`) uses Harmony to patch `Bulbul.PomodoroService`.
When timer events fire, the plugin writes to `/tmp/lofinotify/events` through Wine's Z: drive mapping.
A Linux-side watcher script tails that file and calls `notify-send`.

## Platform

Linux only (Proton/Wine). The plugin runs inside Wine, the watcher runs natively.
Windows support would require replacing the watcher with a toast notification sender.
