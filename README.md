<div align="center">

<img src="docs/icon.png" width="112" alt="Mood Log app icon: a smiling flower inside a progress ring">

# Mood Log

**An offline mood tracker and small diary for iPhone, with no account.**

![iOS 17+](https://img.shields.io/badge/iOS-17%2B-3D6B4F) ![SwiftUI](https://img.shields.io/badge/SwiftUI-no%20dependencies-3D6B4F) [![MIT license](https://img.shields.io/badge/license-MIT-3D6B4F)](LICENSE)

<img src="docs/entries.webp" width="162" alt="The entries: each day's moods with their activities, notes and photos"> <img src="docs/new.webp" width="162" alt="A new entry: pick a mood, then tap what you did"> <img src="docs/stats.webp" width="162" alt="The stats for a month, in cards"> <img src="docs/calendar.webp" width="162" alt="The calendar: a face for each day, and badges on important days"> <img src="docs/widgets.webp" width="162" alt="Widgets on the Home Screen: the month, today's mood, and five faces to log one">

<img src="docs/themes.webp" width="830" alt="The entries in the five themes: Sage, Plain, Harbor, Rose and Dusk">

</div>

Mood Log is an open-source mood tracker and an alternative to Daylio. Pick a mood, tap what you did, add a note if you like,
and see over time what goes with your better and worse days. Everything stays on your iPhone.

## Features

- **Entries in a few taps.** A mood, the activities, a note, photos, and as many entries a day as you want. Between midnight and 4 am,
  a new entry counts for the day you're finishing, and one tap changes that.
- **Widgets.** Log a mood from the Home Screen, or see your last 7 days, your month or your year in pixels. There are
  small ones for the Lock Screen too.
- **Search.** Find entries by the words in their notes, by mood or by activity.
- **A year ago today.** The entries page shows how you felt on this day in earlier years.
- **Bring your Daylio history.** Load the CSV that Daylio exports, and your entries, moods, activities and notes come along.
- **Your own moods.** Add, rename and archive them. Each has one of 13 faces and one of five levels, from Awful to Great.
- **Your own activities.** Add, edit, archive and reorder them in groups. Each has an icon: search the 144 symbols by a word like "gym",
  or take a letter of the alphabet.
- **Stats in cards.** For a week, a month, a year or all time: streaks, average mood, a mood chart, mood and activity counts,
  mood by weekday and time of day, what goes with better and worse moods, activities often done together, mood stability, and
  the year in pixels. Each activity has its own page too.
- **Calendar.** A face for every day, and important days with a countdown, once or every year.
- **Photos.** Add them to any entry. Tap one to see it full screen, zoom, or share it.
- **Your own reminders.** Up to eight, each with its time, its days and its own words. They can stay quiet on days you've logged.
- **Automatic backups.** Every day, week or month, to a folder you choose, such as one in iCloud Drive.
- **Face ID lock.**
- **Four styles of faces.** Shapes, Soft, Lines or Characters. Every mood, old and new, follows the one you pick.
- **Five themes.** Sage, Plain, Harbor, Rose or Dusk, in light, dark or like your iPhone. Pick one in **Settings → Appearance**, and
  the widgets follow. Large text and VoiceOver work too.
- **Two more just for fun.** Moon, where a better mood is a fuller moon and the month is a dial to turn with your thumb (it's always
  dark), and Fruit Stand, where your moods are fruit.

<div align="center">

<img src="docs/fun.webp" width="830" alt="The two fun themes: Moon, with moods as moon phases and the month as a dial, and Fruit Stand, with moods as fruit under a striped awning">

<img src="docs/faces.webp" width="205" alt="The four styles of mood faces to pick from"> <img src="docs/icons.webp" width="205" alt="The icons for activities, in groups, with a search field"> <img src="docs/backup.webp" width="205" alt="Automatic backup: how often, the folder, how many to keep, and the last one made">

</div>

## How to use it

1. **Log a mood.** Tap **+** on the Entries tab, pick a face, tap what you did, and save. The note and the photos are optional.
2. **Change or delete an entry.** Tap **⋯** beside it.
3. **Make the lists yours.** Your moods and activities are at the top of Settings. Deleting an activity takes it out of your past entries
   too, so archive the ones you no longer do.
4. **Mark a day that matters.** On the Calendar tab, tap the day, then **Add important day**.
5. **Add a widget.** Hold a finger on the Home Screen, tap **Edit → Add Widget**, and look for Mood Log.
6. **Turn on backups.** In **Settings → Your data → Automatic backup**, choose how often and pick a folder. The first backup is made
   right away.

## Privacy and your data

There is no account, no server, no ads and no tracking. The app never goes online.

Your diary is kept in plain JSON files, and its photos as JPEGs, in the app and in your iPhone's own backups. Deleting the app
deletes it from the phone. In **Settings → Your data** you can export everything as one zip file and load it back later or on a new phone. Any computer can
open it: inside are one JSON file and your photos. You can also export the entries as a CSV spreadsheet.

**Automatic backup**, in the same place, saves that zip file by itself. You choose how often, the folder and how many to keep. It's
made as you leave the app, when it's time and something has changed. If the folder is in iCloud Drive, iOS uploads it, not the app.
The app deletes only backups it made itself. The files aren't locked, so choose a folder that only you can open.

The app sees only the photos you pick. It keeps its own smaller copy of each, without the place it was taken, so an entry keeps
its photo if you delete the original.

The widgets get only what they draw: moods and dates, never your notes, activities or photos. The Face ID lock
covers the app, not the widgets, so skip those if nobody should see your moods on the Home Screen.

## Coming from Daylio

Export a CSV in Daylio, save it to Files, then open **Settings → Load backup, export or Daylio CSV** here. Loading the same file twice adds
nothing twice.

Moods and activities are matched by name, and ones the app doesn't have are added. New moods start in the middle, at Okay, so
open **Settings → Moods** afterwards and set how good each one is. The CSV has no photos or goals, so those don't come along.

## Get started

You need a Mac with Xcode 26 or later, and an iPhone on iOS 17 or later.

1. **Get the code.** Download it with **Code → Download ZIP** above, or clone it:

   ```bash
   git clone https://github.com/SavaStosic3/offline-mood-tracker.git
   ```
2. **Set up signing.** Make a file named `Local.xcconfig` beside `Config.xcconfig`. Git ignores it.

   ```
   APP_ID = com.yourname.moodlog
   DEVELOPMENT_TEAM = ABCDE12345
   ```

   Your team ID is under Membership details at [developer.apple.com/account](https://developer.apple.com/account).
   A free Apple account works too, but the app then has to be reinstalled every 7 days.
3. **Run it.** Connect your iPhone, open `MoodLog.xcodeproj`, pick your iPhone at the top and press Run.
4. **If the iPhone won't open it,** turn on **Settings → Privacy & Security → Developer Mode**. With a free Apple account, also trust
   yourself under **Settings → General → VPN & Device Management**.

To just try it, skip step 2 and pick a simulator. For a diary with something in it, drag [docs/sample.csv](docs/sample.csv) onto the
simulator, save it to Files, and load it in Settings. It has about three months of made-up entries, up to December 21, 2026.

## Good to know

- A day with several entries counts as their average.
- "What goes with better and worse moods" compares entries with an activity to entries without it. It shows what happens
  together, not what causes what.
- A mood that's in use can be archived but not deleted, so past entries keep it.
- This is a diary, not medical advice. If you're having a hard time, talk to someone you trust or a health professional.

## Development

The app is SwiftUI with no outside packages. To check its logic on the Mac:

```bash
swiftc -o "$TMPDIR/moodlog-check" MoodLog/Logic.swift MoodLog/Files.swift MoodLog/Themes.swift MoodLog/Icons.swift scripts/check/main.swift && "$TMPDIR/moodlog-check"
```

| File | What's in it |
|---|---|
| `MoodLogApp.swift` | The app and its four tabs |
| `Logic.swift` | Moods, activities, entries, important days, stats and the CSV files, with no UI |
| `Icons.swift` | The icons to pick from, in groups, with the words to find them by |
| `Files.swift`, `Store.swift` | The files on the phone, exports, and the app's state |
| `Themes.swift`, `Style.swift` | The themes' colors, and the fonts, cards and buttons every screen uses |
| `Phone.swift` | The lock |
| `BackupView.swift` | Setting up the automatic backups, which `Files.swift` makes |
| `RemindersView.swift` | The reminders: setting them up and handing them to iOS |
| `PhotoViews.swift` | Adding and showing photos |
| `MoodLogWidgets/Widgets.swift` | The widgets |
| `Faces.swift` | The mood faces, drawn in code in four styles |
| `Bonus.swift` | The two fun themes' drawings: the moon, the fruit, the awning and the scales |
| `EntriesView.swift`, `StatsView.swift`, `CalendarView.swift`, `SettingsView.swift`, `ListsView.swift` | The screens |

The app icon is drawn by `scripts/icon.swift`. Comments that start with `ponytail:` mark a deliberate shortcut and say when to replace it.

Bug reports and pull requests are welcome. Please add a line to the check when you change the logic. GitHub runs the check and
a build on each pull request. Report security problems privately, with **Report a vulnerability** under the Security tab.

## License

[MIT](LICENSE). Mood Log isn't affiliated with Daylio or Apple. The days in the screenshots are made up.
