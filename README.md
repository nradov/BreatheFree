# BreatheFree

An open source [Connect IQ](https://developer.garmin.com/connect-iq/) watch app for recording breathwork as a Garmin activity.

The built-in **Breathwork** activity only lets you pick from a few guided techniques. BreatheFree just records: breathe on your own, or follow any protocol you like from a book, a coach, an app on your phone or an inspiratory muscle training (IMT) device. The watch saves it as a normal activity in Garmin Connect.

Runs on about 116 Garmin watches (Connect IQ API level 3.3.0 and later, which `respirationRate` requires). Bike computers and handhelds aren't included.

## Features

- Data screens styled like the built-in Cardio profile: white background with black labels and values (black with white on AMOLED watches, or with Background Color set to Black), orange separator lines, small upper-case labels.
- **One data screen** in the built-in 4-field layout: Resp Rate on top, Timer | Stress in the middle, Heart Rate at the bottom. Stress is the watch's current stress score (`ActivityMonitor.Info.stressScore`, 0–100, API 5.0.0+; on older watches the newest stress history sample, `SensorHistory.getStressHistory`). Watches with neither use the built-in 3-field layout instead, with the Timer across the middle row. Before start and while stopped the timer shows hundredths as a small superscript, like the built-in Timer field.
- **Laps:** BACK/LAP records a new lap. As on the built-in profiles, a lap banner shows the lap number with the last lap time and the total time, along with a tone and vibration.
- **Start/stop feedback** like the built-in profiles: when the timer starts or resumes, a green ring around the display for 2 seconds and a large green right arrow for a second; when it stops, a red square (80 px with a black border on a 280 px screen) with the red ring, then the stop menu.
- **Stop menu** like the built-in profiles: a red ring around the display, a black header rotating through Time, Heart Rate, Avg Resp and Total Calories, and a white Resume / Save / Discard list (focused item large, next item smaller, a full-width line under every item including the last, and a down arrow). Discard asks "Discard?" with No / Yes in the same style. BACK from the stop menu returns to the data screen with the red ring around it (the TIMER label stays); after 10 seconds without input the stop menu comes back, and after 30 minutes stopped the activity is saved automatically, as on the built-in profiles.
- **Start screen** like the built-in profiles: the data screen is already showing, under a black banner across the top that alternates between battery level + heart-rate sensor status (the heart flashes until heart rate is found) and an "▲ Options" hint.
- **Summary** after Save, like the built-in profiles: three pages switched with UP/DOWN (time, avg heart rate and calories; training effect; respiration: avg, min and max). START slides in a menu from the right: Done, All Stats (scrolling list of totals), Training Effect (overview plus aerobic and anaerobic pages with the benefit), Heart Rate (time in zones), Laps (time and average heart rate per lap; START on a lap opens its summary), Delete. These detail screens use the built-in white style. The activity file is written on Done (or BACK, or leaving the app); Delete asks "Delete activity?" and discards it.
- **Settings:** press UP (Options) or hold MENU on the start screen — on touch watches without an UP button (Venu, vívoactive), swipe right — or use the Connect IQ phone app.
  - *Activity Type:* **Breathwork** (default), **Strength Training** or **Meditation**. Use Strength Training for IMT devices such as POWERbreathe.
  - *Background Color:* **Default**, **White** or **Black**, like the built-in setting. Default is white on memory-in-pixel screens and black on AMOLED screens (Venu, epix, Forerunner 265/965…), where white backgrounds cost battery. Menus and summary detail screens follow the display type (white lists on MIP, black on AMOLED).
- **Instinct watches:** on black-and-white displays the accents (orange lines, green battery, red/green rings, zone colours) use the text colour; the subscreen shows heart rate during the activity and the START check mark on the summary, and other content is kept clear of it.
- **Garmin Connect data:** a respiration-rate chart, avg respiration rate in the summary, and avg respiration rate per lap in the Laps table. These are FIT developer fields.

### How activities are saved

| Setting | FIT sport | FIT sub-sport | Shows in Connect as |
|---|---|---|---|
| Breathwork | Training (10) | Breathing (62) | Breathwork, same as the built-in activity |
| Strength Training | Training (10) | Strength Training (20) | Strength (activity named "Strength", like the built-in profile) |
| Meditation | Meditation (67) | Generic (0) | Meditation, the type used by watches with a built-in Meditation activity |

## Buttons

| Button | Before start | Timer running | Timer stopped |
|---|---|---|---|
| START/STOP | Start | Stop and open the menu | Resume |
| BACK/LAP | Exit app | **New lap** | Open the menu |
| UP, or hold MENU (swipe right on touch watches without UP) | Settings (Options) | – | – |

On touch watches, screen taps and swipe-right are ignored during an activity so it can't be ended by accident. Use the buttons instead.

## How respiration rate is measured

- **Resp Rate** is the watch's own estimate, `Toybox.ActivityMonitor.Info.respirationRate` (API 3.3.0+), a whole number of breaths per minute. It shows `-----` while the watch has no value. Min and max are shown as whole numbers too.
- **Avg Resp** (in the stop menu, summary and Garmin Connect) is the time-weighted average of that value while the timer is running, shown with one decimal.

**Limitations**
- Garmin developers have reported on the Connect IQ forum that `respirationRate` can read unusually low (4–5 brpm) during Breathing-type activities ([bug report](https://forums.garmin.com/developer/connect-iq/i/bug-reports/respiration-rate-returning-too-low-values-for-breathing-activity-when-using-connect-iq-api)). If you see this, try the Strength Training type to compare.

## Building

1. Install the [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/) and the devices you need with the SDK Manager. Then generate a developer key.
2. Build for one watch (here the Forerunner 265):
   ```sh
   monkeyc -f monkey.jungle -d fr265 -o bin/BreatheFree.prg -y /path/to/developer_key.der
   connectiq &                       # start the simulator
   monkeydo bin/BreatheFree.prg fr265
   ```
   Or open the folder in VS Code with the Monkey C extension and use **Run App**.
3. To sideload, copy `BreatheFree.prg` to `GARMIN/APPS/` on the watch over USB.
4. Store package: `monkeyc -e -f monkey.jungle -o bin/BreatheFree.iq -y developer_key.der -r`.

In the simulator, use **Simulation → FIT Data → Simulate Data** or play back a FIT file to get heart rate. Beat intervals are only available on real hardware or from FIT playback.

## Continuous integration

`.github/workflows/build.yml` builds the app for every watch in `manifest.xml` on each push to `main`. The per-watch logs and a summary (failures plus distinct compiler warnings) go to the `ci-results` branch and to the run's summary page.

One-time setup (repository **Settings > Secrets and variables > Actions > New repository secret**):

1. `GARMIN_USERNAME` and `GARMIN_PASSWORD`: a Garmin account used to download the SDK and device files. A separate account just for CI is safer than your main one.
2. `CIQ_AGREEMENT_HASH`: install [connect-iq-sdk-manager](https://github.com/lindell/connect-iq-sdk-manager-cli), run `connect-iq-sdk-manager agreement view`, read the Connect IQ SDK license agreement, and copy the hash it prints. Accepting the agreement is your decision as the account holder.

Then re-run the workflow from the **Actions** tab.

The workflow runs in parallel jobs: one builds every watch (a single store export, so one compiler run), four run a screenshot tour in the Connect IQ simulator (on a virtual display, one simulator per job) for the 12 watches in `tools/screen_devices.txt`, chosen to cover Connect IQ versions, screen sizes and shapes, display types and button layouts. A test build (`tools/tour.jungle`, or `tools/tour_full.jungle` for the Descent Mk2 and Venu 3S, which get every screen and font measurements) adds `source/Tour.mc`, which normal builds leave out; it steps through the screens with fixed sample values, and `tools/ci_screens.py` saves each one at the watch's native resolution, plus a contact sheet per watch, under `screens/` on the `ci-results` branch. The SDK and device files are cached between runs. Commit message switches (`[skip build]`, `[skip screens]`, `[screens: watch ...]`, `[full]`) are listed at the top of the workflow file.

Random-input ("monkey") testing is a separate workflow, `.github/workflows/fuzz.yml`, run on demand from the **Actions** tab (**Random-input testing > Run workflow**, choosing the watches and seconds per watch). It sends random button presses, taps and swipes through the app (`source/Fuzz.mc`, built with `tools/fuzz.jungle`) and reports crashes and memory use to the run summary and the `fuzz-results` branch.

## Store screenshots

`art/store_screenshots/` holds screenshots for the Connect IQ store listing, taken from the CI simulator tour (Descent Mk2 and Venu 3S, at their native resolution, with transparent corners outside the round display). To refresh them, take the matching PNGs from `screens/<watch>/` on the `ci-results` branch.

## Project layout

```
manifest.xml                 app id, permissions, supported watches
monkey.jungle                maps each watch to its launcher icon size
art/launcher_icon.png        master icon artwork
tools/make_launcher_icons.py regenerates icons + jungle lines (run after adding a watch)
resources-launcher-WxH/      launcher icon at each native size
resources/
  strings/strings.xml        all user-visible text (add resources-xxx/ folders to translate)
  settings/                  activityType property + phone-app setting
  fit/fitcontributions.xml   how developer fields appear in Garmin Connect
  drawables/                 default 40x40 launcher icon
source/
  BreatheFreeApp.mc          entry point
  ActivityModel.mc           session, sensors, laps, FIT fields
  DataView.mc                pre-start, data pages, lap banner
  DataDelegate.mc            buttons and stop-menu actions
  StopMenu.mc                stop menu and Discard? prompt (drawn by the app)
  SettingsMenu.mc            on-watch settings
  SummaryView.mc             post-save summary pages and summary menu
  SummaryDetails.mc          All Stats, Training Effect, Heart Rate and Laps screens
  Theme.mc                   colours for the device and the Background Color setting; UP-button detection
  Layout.mc                  scales positions measured on the 280 px reference screen to the actual screen
  DrawUtil.mc                drawing and formatting helpers
```

## Contributing

Issues and pull requests are welcome. These would be especially useful:
- Layout checks on more screen shapes, for example Instinct sub-screens and rectangular Venu Sq screens.
- Translations.

## License

MIT. See [LICENSE](LICENSE).

BreatheFree is not a medical device. Don't practice breath-hold exercises in or near water.
