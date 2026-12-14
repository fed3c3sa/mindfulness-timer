<p align="center"><img src="docs/icon.png" width="128" alt="Mindfulness Timer icon"></p>

<h1 align="center">Mindfulness Timer</h1>

<p align="center">A tiny macOS menu bar app that reminds you to take breaks.<br>
It starts a work session the moment you type or click, tells you when it's time to stop,<br>
and notices on its own when you have stepped away.</p>

<p align="center">
  <img src="docs/widget-session.png" width="200" alt="Session running">
  <img src="docs/widget-overdue.png" width="200" alt="Time for a break">
  <img src="docs/widget-break.png" width="200" alt="On a break">
</p>

## How it works

- **Starts on input.** The first keystroke, click or mouse movement starts a session. Nothing to press.
- **Break reminder.** When the session time is up you get a notification. If you keep working, it reminds you again every minute.
- **Idle time is pause.** With no input for the idle threshold (even mid-session) the time counts as a pause. When the pause reaches the break length, the next input starts a fresh session. If you come back sooner, the session picks up where it left off.
- **Sleep and lock count too.** Putting the Mac to sleep, locking the screen or switching user is a pause.

Tip: set the break length shorter than the idle threshold and any idle stretch counts as a full break straight away.

## The widget and the menu bar

- A small floating widget, always on top and on every Space. Drag it anywhere; it remembers where you left it.
- An icon in the menu bar that follows the state: leaf (ready), timer (session), cup (time for a break), meditating figure (on a break).
- Right-click the widget, or click the menu bar icon, for: restart session, hide/show widget, settings, quit.
- Opening the app again (Finder, Spotlight) while it runs shows the settings.

## Settings

<img src="docs/settings.png" width="440" alt="Settings">

| Setting | Default |
|---|---|
| Session | 25 min |
| Break | 5 min |
| Pause after | 60 s without input |
| Open at login | on |

The interface is in English and Italian.

## Privacy

The app never reads what you type. It only asks macOS how many seconds have passed since the last keyboard, mouse or trackpad event (\`CGEventSource.secondsSinceLastEventType\`), so it needs no Accessibility or Input Monitoring permission. The only permission it asks for is notifications. Nothing leaves your Mac.

## Install

Requires macOS 14 or later and Xcode (Swift 6).

\`\`\`sh
git clone https://github.com/fed3c3sa/mindfulness-timer.git
cd mindfulness-timer
./scripts/install.sh
\`\`\`

This builds \`Mindfulness Timer.app\`, copies it to \`/Applications\` and starts it. Allow notifications when macOS asks.

The app is signed ad-hoc by default. To sign with your own certificate (keeps the notification permission stable across rebuilds):

\`\`\`sh
SIGN_IDENTITY="Apple Development: Your Name (TEAMID)" ./scripts/install.sh
\`\`\`

## Development

\`\`\`sh
swift test                      # timer rules (Sources/MindfulnessCore)
./scripts/build-app.sh          # build/Mindfulness Timer.app
swift scripts/make-icon.swift Resources/AppIcon.icns docs/icon.png
"$(swift build --show-bin-path)/MindfulnessTimer" --snapshot docs   # README images
\`\`\`

- \`Sources/MindfulnessCore\`: the timer rules as a pure, tested state machine.
- \`Sources/MindfulnessTimer\`: the AppKit/SwiftUI app (floating panel, menu bar item, notifications, settings).

## License

MIT
