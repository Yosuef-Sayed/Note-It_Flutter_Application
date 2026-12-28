# Answers for the three open declarations

Play Console → **Policy and programs → App content**. Google asks for these before it reviews the closed test. They describe what the app does, so the account owner sends them. The facts below were read from the released bundle, 2.0.0 (24).

## Advertising ID

**No.** The app has no ads, no analytics and no `AD_ID` permission.

## Full-screen intent

**Other.** The app is mainly for notes and tasks, and the alarm clock is one of its tools. With this answer Android doesn't grant the permission by itself. The app already handles that: the Alarms page shows whether it is allowed and opens the right settings page.

## Foreground service permissions

Google asks for a link to a video for each of the three. One video that shows all three can be used three times. It has to open without signing in (YouTube: "Unlisted").

| Permission | Tick | What it is for |
|---|---|---|
| Data sync | Network processing → Other | Downloading an on-device AI model the person chose, 190 MB to 5 GB |
| Media playback | Media playback | The sound of an alarm or a finished timer, until it is turned off |
| Microphone | Background audio input | A voice note goes on while the person uses another app, until they stop it |

What the video should show, about a minute in all:

1. **Microphone:** press the record button, go to the home screen, pull down the notifications to show that it is recording, go back and stop.
2. **Data sync:** Settings → On-device AI → download the "Light" speech model (190 MB), go to the home screen, show the progress in the notifications.
3. **Media playback:** set an alarm one or two minutes ahead, lock the phone, let it ring, turn it off.

Clear the phone's notifications first, because the video is open to anyone with the link.

## Then

1. **Test and release → Closed testing → Alpha → 24 (2.0.0) → Next → Save**. The release is saved as a draft with its notes, countries and testers.
2. **Publishing overview → Send app for review**.
