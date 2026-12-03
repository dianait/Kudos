# 🎉 Kudos

[Español](README.es.md) | **English**

![Kudos Header](public/header.webp)

A jar for your achievements. Write each win on a sticky note, drop it in the jar and look back at everything you've done when you need it.

🌐 [dianait.blog/kudos](https://dianait.blog/kudos/in)

## What it does

- **Write or dictate a kudo.** Type on the sticky, or tap 🎤 and say it: the words appear as you speak.
- **Add a spark ✨.** With Apple Intelligence, rewrite the kudo at four levels: *As is*, *A touch*, *With spark*, *All out*. *As is* always brings your original words back.
- **Add a photo.** Take one or pick it from the library; the text becomes its caption.
- **Look back.** Tap the jar to swipe through your kudos, filtered by year. Open one to edit its text, share it as an image or delete it.
- **On every device.** Kudos sync through your iCloud.
- **Widget.** A kudo of the day on your home screen (small and medium).
- **Siri and Shortcuts.** "Add a kudo in Kudos" saves one without opening the app.
- **Weekly reminder.** Optional, Sundays at 19:00. Tapping it opens the editor.
- **Backups.** Export all your kudos to a file and import them back.
- **Spanish and English**, switchable inside the app. Full VoiceOver support.

## How it works

- **Storage:** kudos are saved on the iPhone with SwiftData, in a store shared with the widget (App Group), and synced to your **private** iCloud database. If iCloud isn't available, the app keeps working without sync.
- **Dictation:** speech is turned into text on the iPhone (`SpeechAnalyzer`). Audio is never saved. The first time, iOS may download the speech model for your language.
- **Spark ✨:** uses Apple's on-device model (Foundation Models). The text never leaves the iPhone. Hidden when Apple Intelligence is off.
- **Widget:** reads the same store and picks a kudo per day: the same one all day, a new one after midnight.
- **Siri:** the shortcut saves with the same rules as the editor (140 characters max).

## Privacy

No analytics, no tracking, no servers of our own. Your kudos live on your devices and in your own iCloud account.

## Requirements

iOS 26 or later. Spark ✨ needs an iPhone with Apple Intelligence.

## For developers

```sh
scripts/test.sh            # unit tests on a simulator
scripts/install-device.sh  # build and install on your iPhone
scripts/testflight.sh      # tests, build number + 1, upload to TestFlight
```

Details and one-time setup in [scripts/README.md](scripts/README.md).

## 👤 Author

Developed with ❤️ by [@Dianait](https://dianait.blog)
