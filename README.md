# QuickCleanse

Shows what is filling up your Mac, and cleans up only what you pick.

<img src="docs/overview-dark.png" alt="The overview: 38 GB found, split into junk, developer files and large files, with a bar that shows how full the disk is">

QuickCleanse scans, you review, and what you tick goes to the Trash. It never deletes anything in one
step. When you are sure, "Delete these for good" removes exactly those items, and "Put back" returns them.

**[Download the latest version](https://github.com/faalbane/quickcleanse/releases/latest)** for macOS 13 or
later, on Apple silicon and Intel.

Or with Homebrew: `brew install --cask faalbane/nextup/quickcleanse`

## What it finds

| Section | What is in it | |
| --- | --- | --- |
| Junk | Caches and logs by app, crash reports older than 7 days, installers that have been in Downloads for more than 30 days | Free |
| Apps | Your apps with their size and when you last opened them. Uninstalling one also moves the files in your Library that carry its ID | Free |
| Memory | What your open apps really take up, with a Quit button | Free |
| Developer | Xcode builds, old archives, device support, simulators that cannot start, the downloads of 11 package managers and compilers, and `node_modules` in projects nobody touched for 60 days | Pro |
| Large files | Files of 100 MB or more in the folders you choose, with the date you last opened them. Photo, music and film libraries, hidden files and your Library folder are left out | Pro |
| Startup | Programs that start by themselves, with the ones whose program is gone marked | Pro |

Scanning is free in every section, and shows the real total. Moving Pro findings to the Trash, or switching a
startup item, takes QuickCleanse Pro: $29 once, no subscription.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/junk-dark.png">
  <img src="docs/junk-light.png" alt="The Junk section: a list of caches with a check box, the reason why each is safe to remove, its size, and a button that says how much will move to the Trash">
</picture>

## What it never touches

These rules are checked during the scan, and again right before each item moves:

- Mail, Messages and Keychains. Documents, Desktop, Pictures, Music, Movies and iCloud Drive neither, unless you pick a file there yourself in Large files.
- Anything that belongs to macOS or to QuickCleanse itself.
- An app that is open, with its settings and data. Its caches are listed, but not ticked.
- What a symbolic link points to, and anything outside the folder it was found in once links are followed.
- Anything that was replaced since the scan. What changed stays too, except the cache of an open app that you tick yourself, and the leftovers of an app you uninstall.
- Folders named `LocalHistory` or `virtualenvs` among the caches, because no app makes them again. QuickCleanse lists the folders beside them one by one.
- The apps and folders on your keep list.

Whatever is left alone is listed with the reason. The rules are in
[SafetyRules.swift](Sources/QuickCleanse/Engine/SafetyRules.swift) and
[Territory.swift](Sources/QuickCleanse/Engine/Territory.swift), and the only code that changes files is
[Remover.swift](Sources/QuickCleanse/Engine/Remover.swift).

## Uninstalling an app

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/apps-dark.png">
  <img src="docs/apps-light.png" alt="The Apps section: a list of apps by size, and the leftovers of the chosen one">
</picture>

Leftovers are matched by the app's bundle ID, alone or followed by a dot. If that longer ID is the ID of another
app, the files stay. Folders that only have the app's name are not listed, so look in
`~/Library/Application Support` too.

QuickCleanse finds the folders the app shares with others in its signature, and leaves one alone if another
installed app uses it too. Shared folders, and containers with documents in them, start out unticked.

Helpers that run from inside the app are asked to quit first. If one does not, the app stays where it is.

Apps from the App Store belong to the administrator, so only Finder can move them, and it asks for your password.
Once such an app is in the Trash, QuickCleanse offers to move its leftovers too.

## Permissions

Scanning and cleaning work without any. macOS may ask you about:

- **Downloads**, on the first scan, to find old installers.
- **App Management**, when you uninstall an app.
- **Full Disk Access**, never by itself. If macOS keeps a folder closed, or does not let QuickCleanse take something out of the Trash again, one line says so and opens the right page of System Settings.

## Privacy

Nothing leaves your Mac. QuickCleanse has no account, no analytics and no update check, and makes no network
request at all. A license key is checked on your Mac. Links in the app open in your browser.

## Build it yourself

You need Xcode 16 or later.

```sh
swift build && swift test
swift run QuickCleanse --demo        # a made-up Mac: reads and changes nothing on yours
packaging/build_app.sh               # dist/QuickCleanse.app
```

`--demo --pro` shows it with Pro, and `--section large-files` opens a section. The tests work on made-up home
folders in a temporary directory. They never reach your files, the Trash, `launchctl` or another process.

## License

[MIT](LICENSE). Made by [NextUp Technologies](https://nextuptechnologies.co/mac). Found a problem? [Tell us](https://github.com/faalbane/quickcleanse/issues), or read
[SECURITY.md](SECURITY.md) if it is about security.
