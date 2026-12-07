# 🎉 Kudos

[Español](README.es.md) | **English**

![Kudos Header](public/header.webp)

A jar for your achievements. Write each win on a sticky note, drop it in the jar and look back at everything you've done when you need it.

📱 [Download on the App Store](https://apps.apple.com/app/kudos/id6756174447) · 🌐 [dianait.blog/kudos](https://dianait.blog/kudos/in)

## What it does

- **Write or dictate a kudo.** Type on the sticky, or tap 🎤 and say it: the words appear as you speak.
- **Add a spark ✨.** With Apple Intelligence, rewrite the kudo at four levels: *As is*, *A touch*, *With spark*, *All out*. *As is* always brings your original words back.
- **Add a photo.** Take one or pick it from the library; the text becomes its caption.
- **Look back.** Tap the jar to swipe through your kudos, filtered by year. Open one to edit its text, share it as an image or delete it.
- **Areas.** With Apple Intelligence, each kudo is tagged by area (Work, Health, Learning, People, Creativity) and the carousel filters by area.
- **Recap.** Apple Intelligence writes a short recap of a month or a whole year of kudos.
- **Your year.** A story-style summary of the year: how many kudos, your brightest month, your areas and your photos.
- **Illustration.** No photo? Create an illustration for the kudo with Image Playground.
- **On every device.** Kudos sync through your iCloud.
- **Widget.** A kudo of the day on your home screen (small and medium).
- **Siri and Shortcuts.** "Add a kudo in Kudos" saves one without opening the app.
- **Weekly reminder.** Optional, Sundays at 19:00. Tapping it opens the editor.
- **Backups.** Export all your kudos to a file and import them back.
- **Spanish and English**, switchable inside the app. Full VoiceOver support.

## How it works

- **Storage:** kudos are saved on the iPhone with SwiftData, in a store shared with the widget (App Group), and synced to your **private** iCloud database. If iCloud isn't available, the app keeps working without sync.
- **Dictation:** speech is turned into text on the iPhone (`SpeechAnalyzer`). Audio is never saved. The first time, iOS may download the speech model for your language.
- **Spark ✨, areas and recap:** use Apple's on-device model (Foundation Models). The text never leaves the iPhone. Hidden when Apple Intelligence is off.
- **Widget:** reads the same store and picks a kudo per day: the same one all day, a new one after midnight.
- **Siri:** the shortcut saves with the same rules as the editor (140 characters max).

## Privacy

No analytics, no tracking, no servers of our own. Your kudos live on your devices and in your own iCloud account.

## Requirements

iOS 26 or later. Spark ✨, areas, recap and illustrations need an iPhone with Apple Intelligence.

## For developers

```sh
scripts/lint.sh            # Kudos guardrails (SwiftLint rules)
scripts/check-project.sh   # new Swift files registered in the Xcode project
scripts/check-strings.sh   # same keys in English and Spanish
scripts/test.sh            # unit tests on a simulator
scripts/install-device.sh  # build and install on your iPhone
scripts/testflight.sh      # tests, next build number, upload to TestFlight
```

- **TestFlight without the Mac:** Actions → [TestFlight](../../actions/workflows/testflight.yml) → Run workflow uploads `main`.
- **After every App Store release, raise the version** (`scripts/set-version.sh x.y`, in a PR) before the next TestFlight build: App Store Connect takes no more builds for an approved version. `testflight.sh` checks it first.
- `main` only takes PRs whose **Tests** check passed; they merge on their own once it's green.

Details and one-time setup in [scripts/README.md](scripts/README.md).

## What's next

- **Onboarding images without text** ([#66](../../issues/66)): new illustrations, so each image exists once and the text isn't shown twice.
- **Measure performance on a real iPhone** ([#102](../../issues/102)): launch, scrolling and memory with Instruments.
- **Xcode 27 / iOS 27 SDK before April 2027**: Apple won't accept uploads built with older SDKs after that.

## 👤 Author

Developed with ❤️ by [@Dianait](https://dianait.blog)
