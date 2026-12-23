# Spark Orbit — standalone + companion

Target: Samsung Galaxy Watch8 40 mm. Federick approved companion mode with these seat rules:

- The watch may change only its assigned seat. Opponents stay visible and read-only.
- Own-seat control covers life, poison, commander/partner damage, and counters. Attacks stay on the phone.
- A spectator watch is read-only and never occupies a seat.

Standalone play still works with no phone. Sharing is off until the One View host enables **Share with watch**. Connecting never turns Track Turns on. The phone stays authoritative. Snapshots omit decks, claim codes, reward credentials, and private profile data.

Debug Wear and the QA phone app both use `app.lifespark.mtg.oneviewqa`. Pair only that QA phone build. **Never install the watch APK on the phone.** Never replace the main phone app.

From `android` in PowerShell:

```powershell
.\gradlew.bat -PwithWear :wear:assembleDebug :wear:testDebugUnitTest :wear:lintDebug
```

Watch output: `build/wear/outputs/apk/debug/wear-debug.apk`. Keep phone QA builds isolated in `$HOME\sparkQA1222`. Preserve unrelated local edits. No commit or push unless asked.

On the watch, open **Table** from setup to wait for the phone. If the host assigned a seat, ± edits that seat and waits for the phone snapshot. If sharing stops or the phone goes quiet, the table is marked stale and edits lock. Physical Watch8 testing is still pending.
