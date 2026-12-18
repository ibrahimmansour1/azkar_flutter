# Publishing رفيق on Google Play: step by step

Everything to upload is in `store/play/`. The texts are in `store/listing.md`. The build to upload is `store/rafiq-1.2.0.aab` (signed with your upload key).

> Your developer account is personal, so Google requires a **closed test with at least 12 testers who stay opted in for 14 days in a row** before you can apply for production. The plan below starts that test immediately.

---

## 1. Create the app
Play Console → **Create app**
- App name: `رفيق - أذكار وصلاة وقرآن`
- Default language: **Arabic – ar**
- App or game: **App** · Free or paid: **Free**
- Tick both declarations → **Create app**

## 2. Set up your app (Dashboard → "Set up your app")

| Section | Answer |
|---|---|
| **Privacy policy** | `https://ibrahimmansour1.github.io/azkar_flutter/privacy.html` |
| **App access** | All functionality is available without special access |
| **Ads** | No, my app does not contain ads |
| **Content rating** | Email: your email · Category: **All other app types** · Answer **No** to every question (violence, sexuality, language, controlled substances, gambling, user interaction/chat, sharing location with other users, digital purchases). Expected result: Everyone / PEGI 3 |
| **Target audience** | Age groups: **13–15, 16–17, 18 and over** (do not pick under 13, which brings the strict Families policy) · Appeals to children: **No** |
| **News app** | No |
| **Government app** | No |
| **Financial features** | My app doesn't provide any financial features |
| **Health apps** | No health features |
| **Data safety** | see section 3 |
| **Advertising ID** | No, the app does not use advertising ID |
| **Foreground service permissions** | see section 4 |
| **Category & contact** (Store settings) | Category: **Lifestyle** · Email: afnanislamicapp@gmail.com |

## 3. Data safety answers
- Does your app collect or share any of the required user data types? **Yes**
- Is all user data encrypted in transit? **Yes**
- Do you provide a way for users to request that their data is deleted? **No** (nothing is stored on a server; data is deleted by clearing or uninstalling the app)
- Data types: tick only **Location → Approximate location** and **Precise location**
  - Collected: **Yes** · Shared: **No**
  - Processed ephemerally: **Yes**
  - Required or optional: **Optional** (users can pick a city instead)
  - Purpose: **App functionality** (prayer times and Qibla)
- Everything else (personal info, app activity, app info, device IDs…): **not collected**. Usage statistics never leave the device, so they don't count as collected.

## 4. Foreground service declarations
Policy → App content → **Foreground service permissions**. For each type, give the description below and a link to a short video (YouTube **unlisted** is fine). The videos are in `store/fgs/`.

| Type | Description to paste |
|---|---|
| **Special use** | The app shows a short dhikr (remembrance) screen each time the user unlocks the phone, and enforces daily time limits that the user set for apps they choose. Both must react immediately to unlock / app-switch events, so a persistent service is needed; it does no network work and stops when the user turns these features off. |
| **Media playback** | Plays the adhan (call to prayer) audio at prayer time, chosen by the user. The user can stop it from the notification. |

## 5. Store listing (Grow → Store presence → Main store listing)
- App name, short and full description: from `store/listing.md`
- App icon: `store/play/icon-512.png`
- Feature graphic: `store/play/feature-graphic.png`
- Phone screenshots: `store/play/screenshot-1.png` … `screenshot-8.png`
- Optional: add an English (en-US) translation from `store/listing.md`

## 6. Closed test (needed for personal accounts)
Testing → **Closed testing** → Create track (or use "Alpha")
1. **Testers** tab → create an email list with **at least 12 Gmail addresses** (friends, family). Copy the **opt-in link** and send it to them. Each must open the link, tap "Become a tester", then install from Play.
2. **Countries**: Egypt (add others you want).
3. **Create release** → choose **Use Play App Signing** (recommended) → upload `store/rafiq-1.2.0.aab` → release name `1.2.0` → notes: `الإصدار الأول من رفيق`
4. **Review release → Start rollout to Closed testing**.
5. Keep at least 12 testers opted in for **14 days**. Then Dashboard → **Apply for production** and answer the short survey about the test.

## 7. Production
After production access is granted: Production → Create release → reuse the same AAB (or a newer one) → roll out.

---

### Keep these safe (don't lose them)
- Upload key: `~/.keys/rafiq-upload.jks`
- Passwords: `~/.keys/rafiq-key.properties`

Back both up somewhere private (for example a password manager or an encrypted drive). If you lose them, Google can reset the upload key, but it takes days.
