<a href="https://shahriarpshuvo.github.io/menu-bar-deadline/"><img src="docs/images/banner.png" width="100%" alt="Deadline: the task list in the light theme, in front of the deadline window in the dark theme"></a>

# Menu Bar Deadline

Get things done before they are due. Give each task a deadline and see how much time is left, right in your Mac menu bar. Free and open source.

**[Download for Mac](https://github.com/shahriarpshuvo/menu-bar-deadline/releases/latest/download/Deadline.zip)** &nbsp; [Website](https://shahriarpshuvo.github.io/menu-bar-deadline/) &nbsp; [Releases](https://github.com/shahriarpshuvo/menu-bar-deadline/releases)

## What it does

- **Deadlines.** Pick a date and time. The deadline stays fixed when you edit the task.
- **Timers.** Enter days, hours and minutes, or pick a quick choice such as 30 minutes.
- **Menu bar.** The active task shows its icon, color and time left.
- **Several tasks at once.** Click a running task to show it in the menu bar.
- **Pause.** Pausing a timer stops its clock. Pausing a deadline stops its reminders, because the date still arrives.
- **Reminders.** Choose how often, or leave it on Automatic to get more of them near the end.
- **Sound and voice.** A sound plays and a voice tells you when time is up. Speech is made on your Mac.
- **Light and dark.** The app follows the look of your Mac.
- **All your Macs.** Tasks stay the same on each Mac through iCloud Drive.

<p align="center">
  <img src="docs/images/deadline-light.webp" width="47%" alt="Setting a deadline in the light theme">
  &nbsp;
  <img src="docs/images/deadline-dark.webp" width="47%" alt="Setting a deadline in the dark theme">
</p>

## Install

You need macOS 15 or later and a Mac with Apple silicon.

1. [Download Deadline](https://github.com/shahriarpshuvo/menu-bar-deadline/releases/latest/download/Deadline.zip) and open the zip.
2. Drag Deadline to your Applications folder and open it.
3. The first time, macOS stops it, because it is not signed with a paid Apple developer account. Open System Settings, Privacy & Security, scroll down, and click **Open Anyway**.

Look for the hourglass in the menu bar. Allow notifications if you want reminders on screen.

The first time it runs, the app downloads its voice, about 140 MB. Until that is ready it uses the built-in Mac voice.

### Build it yourself

You need Xcode 26 or later.

```sh
git clone https://github.com/shahriarpshuvo/menu-bar-deadline.git
cd menu-bar-deadline
scripts/build.sh --install
```

This builds the app, puts it in Applications and opens it. The first build takes a few minutes.

## Use it on more than one Mac

1. Install Deadline on each Mac.
2. Sign in to the same iCloud account and turn on iCloud Drive.
3. Allow access to iCloud Drive if macOS asks.

Tasks are kept in a `Deadline` folder in iCloud Drive. To keep tasks on one Mac, turn off **iCloud** in Settings.

## Your data

Tasks are saved on your Mac in `~/Library/Application Support/Deadline`, and in your own iCloud Drive when sync is on. The app has no account and no tracking.

## Test

```sh
swift test
```

## License

[MIT](LICENSE). Speech uses the Kokoro voice through [FluidAudio](https://github.com/FluidInference/FluidAudio).
