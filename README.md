<img src="docs/icon.png" width="96" alt="Deadline app icon">

# Deadline

A Mac menu bar app that shows how much time is left before your work is due.

<img src="docs/new-deadline.png" width="380" alt="Adding a new deadline with a calendar, time, reminder, icon and color">

## What it does

- Set a deadline by date and time. It never moves when you edit the task.
- Or set a timer by days, hours and minutes.
- See the active task's time left in the menu bar, with its icon and color.
- Pause a timer, or quiet the reminders for a deadline.
- Get reminders as often as you choose. Automatic reminders come more often near the end.
- Hear a sound and a spoken message when time is up. Speech uses the Kokoro voice and runs on your Mac.
- See the same tasks on all your Macs through iCloud Drive.

## Install

You need a Mac with Apple silicon, macOS 15 or later, and Xcode 26 or later.

```sh
git clone https://github.com/shahriarpshuvo/deadline.git
cd deadline
scripts/build.sh --install
```

This builds the app, puts it in your Applications folder and opens it. The first build takes a few minutes.

The first time it runs, the app downloads the Kokoro voice, about 140 MB. Until that is ready it uses the built-in Mac voice.

## Use it on more than one Mac

Install the app on each Mac, sign in to the same iCloud account and turn on iCloud Drive. Allow access if macOS asks. Tasks are kept in a `Deadline` folder in iCloud Drive.

Turn off **iCloud** in the app to keep tasks on one Mac.

## Test

```sh
swift test
```

## License

MIT. Speech uses [FluidAudio](https://github.com/FluidInference/FluidAudio).
