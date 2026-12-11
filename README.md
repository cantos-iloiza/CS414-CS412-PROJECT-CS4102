<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/logo_light.png">
  <img src="assets/logo.png" alt="Pawnder" width="480">
</picture>

# Pawnder

### *Spot a stray. Lend a paw. Give them love they've never saw.*


**A Community-Based Mobile App for Reporting, Rescuing, and Adopting Stray Animals**

![platform](https://img.shields.io/badge/platform-Android-3DDC84?logo=android&logoColor=white&labelColor=555555)
![Flutter](https://img.shields.io/badge/Flutter-Dart-02569B?logo=flutter&logoColor=white&labelColor=555555)
![Supabase](https://img.shields.io/badge/Supabase-Auth_%7C_Postgres_%7C_Storage-3ECF8E?logo=supabase&logoColor=white&labelColor=555555)
![Firebase](https://img.shields.io/badge/Firebase-FCM-FFCA28?logo=firebase&logoColor=black&labelColor=555555)
![IT 331](https://img.shields.io/badge/IT_331-App_Development-C4531F?labelColor=555555)

[Features](#-features) · [Download](#-getting-started) · [How it works](#-how-it-works) · [AI: Rescue Run Planner](#-ai-rescue-run-planner-a-search) · [Tech stack](#-tech-stack) · [Backend setup](#-backend-setup-supabase-and-firebase) · [Team](#-team)

</div>

---

**Pawnder** is an Android app that gives community members, pet owners, Verified Rescuers, and administrators one place to **report stray, injured, sick, or trapped animals**, **see nearby reports on a map**, **respond to rescue situations**, and **find pets available for adoption**. It is built with **Flutter and Dart**, with **Supabase** as the backend.

The name combines **"paw"** (animals) and **"finder"** (the act of finding): helping people find animals that need help, and helping those animals be found by rescuers and by families who will give them a home.

> 🎓 Final project for **IT 331: Application Development and Emerging Technologies**, Group 2.
> College of Informatics and Computing Sciences, Batangas State University – The National Engineering University (Alangilan Campus)

---

## ❓ Problem

Stray animals are a large concern in the Philippines. A Mars Petcare Pet Homelessness Project report placed the number of stray cats and dogs in the country at **13.11 million** (Interaksyon, 2024). Information about animals in need is still shared mostly through social media posts and separate online communities. This causes:

- **Scattered animal reports** across different platforms
- **Unclear animal locations**, so helpers cannot find the animal
- **No rescue updates**: people don't know if someone is already responding or if the animal was rescued
- **Scattered and unsafe adoption**: listings are hard to find, and scammers or people posing as adopters can take advantage (Philippine Daily Inquirer, 2022; Cebu Daily News, 2025)

Pawnder keeps reports, locations, rescue status, and adoption screening together in one app.

---

## 🎯 Objectives

1. Allow users to report an animal in need with photos, type, urgency level, description, pinned map location, and contact details.
2. Display reported animals on an interactive map and in a Reports Bulletin so users can easily locate nearby cases.
3. Enable users to respond to reports and track each animal's rescue status from **Needs Rescue** to **Rescued**, with a location-based check-in.
4. Provide an Adoption Bulletin where pets can be posted and browsed, supported by administrator review of posts, screening of applications, and a final decision by the original poster.
5. Provide an administrator dashboard for reviewing adoption posts, applications, reported content, and Verified Rescuer applications.

---

## 🧑‍🤝‍🧑 Target Users

| User | Description |
|---|---|
| **Community members** | Report stray animals and help in rescue situations |
| **Pet owners and rescuers** | Post animals for adoption to find them new homes |
| **Potential adopters** | Browse available pets and submit adoption applications |
| **Verified Rescuers** | Members of rescue organizations, verified by the admin, with extra rescue permissions |
| **Administrators** | Review adoption posts, screen applications, review reported content, and approve Verified Rescuers |

---

## 🚀 Getting Started

There are two ways to run Pawnder.

### Option 1: Install the APK (easiest)

For testers and anyone who only wants to use the app. No coding tools are needed.

1. On an Android phone, download the APK: **[Download Pawnder APK](https://drive.google.com/drive/folders/1h2XuqgSnpk5BAWhn8-PzIENGx4df4o5q?usp=sharing)**
2. Open the downloaded file and allow **Install unknown apps** when asked.
3. If Google Play Protect shows a warning, tap **More details → Install anyway**. This appears because the app is not from the Play Store.
4. Open Pawnder and allow **notifications** and **location**.

> If an older Pawnder build is installed and the new one fails to install ("App not installed"), uninstall the old one first.

### Option 2: Run from the source code

For developers who want to run or change the code.

**Requirements**
- Flutter SDK (Dart SDK `^3.13.4`)
- Android Studio with an Android emulator or a physical Android device
- Internet connection (all data is stored online in Supabase)

```bash
git clone https://github.com/deynblip/IT331_FinalProject_Pawnder.git
cd IT331_FinalProject_Pawnder
flutter pub get
flutter run
```

To build your own APK: `flutter build apk --release` (the file is saved in `build/app/outputs/flutter-apk/app-release.apk`).

The app is already connected to the team's Supabase project (`lib/services/supabase_config.dart` holds the project URL and the public key, which are safe to share).

### Accounts

| Role | How to get one |
|---|---|
| Community Member | Tap **Get Started → Create Account** and sign up as a **Community Member** (an 8-digit code is sent by email), **or** tap **Continue with Google** and choose *Community Member* on the *Complete Your Account* screen |
| Verified Rescuer | Sign up (email or Google) as a **Professional Rescuer**, or apply later from Profile, with your organization details. Rescue permissions unlock after the admin approves the application. Until then, the account works as a regular user. |
| Admin | Created by the team only. Ask the team for the demo admin login. |

> Admin accounts cannot be created from the app. They are assigned in the Supabase dashboard with `supabase/scripts/make_admin.sql`.

> **Note:** the Android application ID is `com.pawnder.app`. *Continue with Google* only works in builds signed with a key registered in Google Cloud (see [Backend Setup](#-backend-setup-supabase-and-firebase)).

---

## ✨ Features

### Accounts
- **Get Started** opens three choices: **Create Account**, **Log In**, or **Continue with Google**
- **Sign Up** as a Community Member or a Professional Rescuer, with an **8-digit email verification code**
- **Continue with Google**: the Google account picker opens inside the app. A new Google user completes their account once (*Community Member* or *Professional Rescuer*, and the Terms & Conditions) with no email code or password
- **Password rules** for new accounts (at least 8 characters, a letter and a number) with a live checklist
- **Terms & Conditions** must be scrolled to the end before *I Agree* can be tapped
- **Log In**, **Forgot Password** (code by email), **Change Password** (hidden for Google-only accounts), and **auto-login** that keeps users signed in when the app is reopened
- **Profile photo** and **editable name**, saved online and shown on the Profile, the side drawer, and the Home greeting (*Welcome* for a new account, *Welcome back* afterwards)

### Reporting and rescue
- **Report a Stray**: up to **3 photos**, animal type, urgency (*Urgent*, *Needs Help*, *Sighted*), condition and behavior, a *"Has a collar / looks like someone's pet"* checkbox, a pinned location (*Use my location* or *Pin on map*), and the reporter's **name, phone number, and email**
- **Home**: quick *Report a Stray* button, nearby reports from other users that still need help, and safety reminders
- **Map**: color-coded pins of animals that still need help, distance filters (*All*, 5, 10, 20 km), a *My Location* button, and a floating preview card
- **Reports Bulletin** with urgency filters, and **Report Details** with a photo gallery, date and time, distance, *Get Directions* (Google Maps), and **Contact the Reporter** (call or email)
- **Rescued animals** leave the Map and Reports Bulletin and stay in *My Reports* and *My Responses*
- **Rescue response**: *I'm on my way!*, *I've arrived · Check in* (within 200 m), *Cancel*, *Take over*, and *Mark as Rescued*
- **Responder track record and trust levels** (New Helper, Active Helper, Trusted Helper)
- **Verified Rescuer** applications and badge

### Adoption
- **Adoption Bulletin** with Dogs / Cats / All Pets and Rescued Stray / Rehoming filters (rescued strays are listed first)
- **Post a Pet** for adoption, reviewed by the admin before it is published
- **Edit an approved post up to 2 times** without another admin review
- **Adoption Application** with a valid-ID agreement for the in-person meet-up
- The poster makes the **final decision** on applications that the admin forwards

### My Activity (Profile)
- **My Reports** (edit or remove while no one is responding)
- **My Responses**: reports you responded to, with *You are responding*, *Completed*, or *You withdrew*
- **Adoption Applications** (edit or withdraw while pending)
- **My Adoption Posts** (status, edits left, edit, or remove)

### Notifications and settings
- **In-app notifications** (bell with unread count) and **push notifications** on the phone, even when the app is closed
- **Dark mode** for the user side, saved on the phone
- **Report Post / Report Content** for anything inappropriate
- Side drawer: Help & Support, About, Settings, Terms & Conditions, Privacy Policy, Log Out

### Administrators
- **Dashboard** with counts and a side drawer (Change Password, About, Log Out, and an admin photo)
- **Adoption Posts**: approve, or reject with a required reason
- **Applications**: forward to the poster or reject with a reason
- **Reported Content**: dismiss the report or remove the content
- **Rescuers**: approve, reject, or remove the Verified Rescuer badge, with the applicant's track record
- **Registered users** count; users can be restricted from the database

---

## 🔄 How It Works

### Rescue flow
1. A user reports an animal. The report shows as **Needs Rescue** on Home, the Map, and the Reports Bulletin.
2. Another user taps **I'm on my way!** The report becomes **Rescue in Progress**, and the reporter is notified. The reporter cannot respond to their own report.
3. At the location, the responder taps **I've arrived · Check in**. This only works within **200 m** of the pinned location.
4. A checked-in responder, a Verified Rescuer, or the reporter taps **Mark as Rescued**. The report becomes **Rescued** and leaves the Map and the Reports Bulletin.
5. If every responder cancels, the report goes back to **Needs Rescue**. If there are no updates for **24 hours**, a Verified Rescuer can **take over** the report.

### Trust levels
Every responder has a track record. A rescue only counts when the responder checked in at the location.

| Level | Requirement |
|---|---|
| **New Helper** | No completed rescues yet |
| **Active Helper** | 3 or more completed rescues |
| **Trusted Helper** | 10 or more completed rescues and a cancel rate below 30% |

### Verified Rescuers
- Users apply during Sign Up (*Professional Rescuer*) or later from Profile, with their organization, role, contact person and number, and official page.
- The admin checks the application with the organization and approves or rejects it. Permissions only unlock after approval.
- Verified Rescuers can respond to several reports at once, become the **lead responder**, choose outcomes such as *Unable to locate*, take over inactive reports, and get a **"Rescued by [Organization]"** tag on their adoption posts.

### Adoption flow
1. A user posts a pet → **Pending** (not shown in the Adoption Bulletin yet).
2. The admin **approves** it (published) or **rejects** it with a reason. The poster can edit a rejected post and resubmit it.
3. An approved post can be edited **up to 2 times** and stays published.
4. A user applies → the admin **screens** the application and **forwards** it to the poster or rejects it.
5. The poster sees the applicant's contact details and makes the **final decision**. The ID is checked in person, never uploaded.

---

## 🤖 AI: Rescue Run Planner (A* search)

> Added in this fork for the AI final project. Full documentation (algorithm, scripts, implementation, testing, results and references): **[`ai/README.md`](ai/README.md)**.

When a **Verified Rescuer** has several open reports nearby, the order of the visits matters. **Plan my run** lets them pick up to 10 open reports and uses **A\* search** to find the order that gets help to every animal soonest, giving **Urgent** cases more weight than *Needs Help* or *Sighted* ones.

- **Where:** Reports → **View All Reports** → **Plan my run** card (shown to Verified Rescuers only).
- **What it shows:** the route on a map with numbered stops, the ordered list of reports, how much less the animals wait than with a closest-first order, and a button that opens the route in **Google Maps**.
- **How it decides:** each km driven adds waiting time for every animal not reached yet. A* searches over (current stop, reports already visited) with an admissible straight-line heuristic, so it always returns the best order.
- **Results (1,400 simulated runs):** going to the closest report each time makes animals wait **7.9% longer** than A*, "all Urgent first" **27.6% longer**, and "oldest report first" **100% longer**. The heuristic cuts the search by about **80%** compared with uniform cost search.

| Code | What it is |
|---|---|
| [`lib/utils/rescue_planner.dart`](lib/utils/rescue_planner.dart) | A* in pure Dart, used by the app |
| [`lib/screens/rescue_run_screen.dart`](lib/screens/rescue_run_screen.dart) | The Plan my run screen |
| [`test/rescue_planner_test.dart`](test/rescue_planner_test.dart) | Unit tests (A* checked against brute force) |
| [`ai/`](ai/) | Python version, comparison scripts, results and charts |

---

## 🛠 Tech Stack

| Category | Tool / Package |
|---|---|
| Language and framework | Flutter, Dart (SDK `^3.13.4`) |
| Backend | **Supabase**: Auth, Postgres database, Storage, Row Level Security, Edge Functions (`supabase_flutter`) |
| Push notifications | **Firebase Cloud Messaging** (`firebase_core`, `firebase_messaging`) through a Supabase Edge Function |
| Maps | `flutter_map` + `latlong2` (OpenStreetMap tiles), Google Maps for directions |
| Location | `geolocator`, `geocoding`, OpenStreetMap Nominatim through `http` |
| Device features | `image_picker` (camera and gallery), `url_launcher` and `android_intent_plus` (maps, calls, and email) |
| Google sign-in | `google_sign_in` (account picker inside the app) with Supabase `signInWithIdToken` |
| Saved settings | `shared_preferences` (dark mode) |
| Tools | Android Studio, Git and GitHub, Canva (UI design) |

---

## 🗄 Backend Setup (Supabase and Firebase)

This is only needed to run Pawnder on a **new** Supabase project. The team's project is already set up.

### Supabase
1. Create a Supabase project and put its URL and publishable key in `lib/services/supabase_config.dart`.
2. In **SQL Editor**, run the migrations in `supabase/migrations/` **once each, in order**:

   | File | What it adds |
            |---|---|
   | `0001_pawnder_init.sql` | Tables, functions, security rules, and storage buckets |
   | `0002_my_activity.sql` | Edit and remove your own reports |
   | `0003_my_applications.sql` | Edit and withdraw your own applications |
   | `0004_device_tokens.sql` | Phone tokens for push notifications |
   | `0005_device_tokens_service_role.sql` | Access for the push Edge Function |
   | `0006_report_contact_and_post_edits.sql` | Reporter contact details and the edit limit for approved posts |
   | `0007_post_edit_limit_two.sql` | Lowers the edit limit for approved posts to 2 |
   | `0008_google_sign_in.sql` | *Complete Your Account* step for new Google accounts |

3. **Authentication**: turn on *Confirm email*, set the email OTP length to **8**, and set up SMTP (the team uses Gmail SMTP).
4. Create the admin: sign up in the app, then run `supabase/scripts/make_admin.sql` (change the email first).
5. Optional: `supabase/scripts/check_setup.sql` checks the setup, `seed_demo.sql` adds demo reports and pets, and `delete_test_accounts.sql` removes test accounts.

> New database changes go in a **new** migration file (`0009_...sql`). Old migrations are never edited or run again.

### Sign in with Google
1. In **Google Cloud Console** (the Firebase project), set up the **OAuth consent screen**: app name, support email, home page (the GitHub repo), privacy policy ([`PRIVACY.md`](PRIVACY.md)), and authorized domains (`<project-ref>.supabase.co` and `github.com`). Then **Publish app**.
2. Create an OAuth client of type **Web application** with the redirect URI `https://<project-ref>.supabase.co/auth/v1/callback`. Put its **Client ID** in `SupabaseConfig.googleWebClientId` (`lib/services/supabase_config.dart`).
3. Create an OAuth client of type **Android** for each computer that builds the app: package `com.pawnder.app` and the **SHA-1** from `cd android && ./gradlew signingReport`.
4. In **Supabase → Authentication → Providers → Google**: enable it, enter the Web **Client ID** and **Client Secret**, and turn on **Skip nonce checks**.

> The Client **Secret** goes in Supabase only. Never put it in the app or on GitHub.

### Push notifications (Firebase)
1. Create a Firebase project with an Android app for `com.pawnder.app`, and put `google-services.json` in `android/app/`.
2. Deploy the Edge Function in `supabase/functions/send-push/` as `send-push` (Verify JWT: off).
3. In **Edge Functions → Secrets**, add `FCM_SERVICE_ACCOUNT` (the Firebase service account JSON) and `WEBHOOK_SECRET`.
4. Add a **Database Webhook** on `notifications` (Insert) that sends a POST to the `send-push` function with the header `x-webhook-secret`.

> Never commit the Supabase secret key, the database password, the Gmail App Password, the Firebase service account key, or the Google OAuth Client Secret.

---

## 📊 Data Science

The **Insights** screen in the app is built from a small data science pipeline in `data_science/`. It looks at reported human rabies deaths in the 10 ASEAN countries, with a focus on the Philippines (SDG 3, target 3.3).

**Research questions:** (1) How has the rabies burden in the Philippines changed from 2010 to 2024? (2) How does the Philippines compare with other ASEAN countries, in total deaths and per million people? (3) Does population size explain the differences between countries?

### Dataset
- **Indicator:** *Reported number of human rabies deaths*, 2010–2024, from the **World Health Organization Global Health Observatory (GHO)**.
- **Access:** downloaded through the **Our World in Data (OWID) Chart API** every time `clean_data.py` runs:
  `https://ourworldindata.org/grapher/reported-rabies-deaths.csv?v=1&csvType=full&useColumnShortNames=false`
- A successful download replaces `data_science/data/raw/reported-rabies-deaths.csv` (and saves `reported-rabies-deaths.metadata.json` next to it). If the request fails or the file has unexpected columns, the script uses the saved copy instead.
- **Population** (for per-million rates and the correlation): OWID's population series (UN World Population Prospects 2024 for 1950–2023), downloaded the same way to `data_science/data/raw/population.csv`:
  `https://ourworldindata.org/grapher/population.csv?v=1&csvType=full&useColumnShortNames=false`
  It ends in 2023, so 2024 rabies rows have no population and are left out of the per-million and correlation figures.
- Population is downloaded from the OWID API and trimmed to the 10 ASEAN countries, 2010–2023 (140 rows), before it is saved, because the API only returns the full series.
- License: CC BY-NC-SA 4.0 (WHO). Details: [`data_science/data/raw/readme.md`](data_science/data/raw/readme.md).

### Running the scripts
Needs Python 3 with `pandas`, `numpy`, and `matplotlib`. Run these from the project folder, in this order:

```bash
python data_science/clean_data.py        # 1. download (or use saved copy), keep ASEAN, clean -> data/clean/rabies_deaths_clean.csv
python data_science/explore.py           # 2. print the analysis and findings, draw charts -> data_science/figures/
python data_science/export_insights.py   # 3. write assets/insights.json for the app's Insights screen
```

Use `python data_science/clean_data.py --offline` to skip the download and use the saved CSVs.

### Descriptive statistics
Yearly reported deaths per country, from `explore.py` (suspect values and the rabies-free countries left out; also saved as `data_science/figures/summary_stats.csv`):

| Country | Years | Mean | Median | Std | Min | Max |
|---|---|---|---|---|---|---|
| Philippines | 15 | 274.9 | 261.0 | 67.5 | 205 | 425 |
| Indonesia | 6 | 95.3 | 101.0 | 38.9 | 40 | 146 |
| Vietnam | 14 | 85.0 | 81.5 | 14.4 | 66 | 110 |
| Myanmar | 14 | 107.3 | 76.5 | 68.8 | 20 | 242 |
| Malaysia | 10 | 8.6 | 8.5 | 6.4 | 0 | 21 |
| Laos | 12 | 7.6 | 5.5 | 5.6 | 2 | 20 |
| Thailand | 15 | 7.3 | 5.0 | 4.9 | 3 | 18 |
| Cambodia | 10 | 4.2 | 4.0 | 2.7 | 1 | 9 |

The Philippines has the highest median, 261 deaths a year, 2.6 times the next country, Indonesia (101). Relative to its own average, Vietnam is the steadiest (standard deviation = 17% of the mean) and Malaysia varies the most (75%). Only 4 of 10 countries (Myanmar, Philippines, Thailand, Vietnam) have a value for every year from 2010 to 2024. Missing years are left as gaps, not filled with 0.

### Distribution
`deaths_distribution.png` shows a box plot of each country's yearly deaths. The Philippines' lowest year (205 deaths) is higher than every other country's highest year except Myanmar. Three years lie beyond the whiskers (more than 1.5 × IQR from the box): Malaysia 2023 (21), Philippines 2024 (425), and Thailand 2018 (18). They are reported values and are kept.

### Correlation
Across 90 country-years (2010–2023, suspect values and rabies-free countries left out), population and reported deaths have a Pearson r of **0.41**, a moderate positive relationship. Population size explains only part of the differences. Per million people per year (2019–2023), the Philippines is still the highest at **2.67**, followed by Laos (1.50), Myanmar (0.94), and Vietnam (0.76). Indonesia, second in total deaths, is sixth per million (0.33). Correlation is not causation: dog vaccination, access to post-exposure shots, and reporting quality also affect deaths.

### Findings
These are printed by `explore.py`:

1. The Philippines reported 425 rabies deaths in 2024, the highest of any year from 2010 to 2024.
2. Philippine rabies deaths rose 42% from 299 in 2010 to 425 in 2024.
3. The Philippines averaged 412.5 deaths a year in 2023-2024, 63% more than its 2010-2022 average of 254.
4. From 2019 to 2023, the Philippines reported 1,508 of ASEAN's 2,738 rabies deaths (55%), the most of any member country.
5. Over the same period the Philippines reported 3.4 times as many deaths as Indonesia, the country with the next-highest count (450).
6. Brunei and Singapore reported zero rabies deaths in every year with data, showing that rabies elimination is achievable in the region.

These are **reported** deaths, so the real numbers are likely higher. Values that look like reporting errors (Myanmar 2017, Vietnam 2024) are kept in the data but left out of trends.

### Charts
Saved in `data_science/figures/`:

| File | Shows |
|---|---|
| `ph_deaths_trend.png` | Reported rabies deaths in the Philippines, 2010–2024 |
| `asean_trends.png` | One small chart per ASEAN country, with missing and excluded years marked |
| `asean_ranking.png` | Total reported deaths by ASEAN country, 2019–2023 |
| `asean_per_million.png` | Reported deaths per million people per year by ASEAN country, 2019–2023 |
| `population_vs_deaths.png` | Population vs reported deaths, one dot per country-year, with Pearson r |
| `deaths_distribution.png` | Box plot of yearly reported deaths per country |
| `summary_stats.csv` | The descriptive statistics table above |

---

## 📁 Project Structure

```
lib/
├── main.dart                 # App entry point, theme, and startup
├── models/                   # StrayReport, AdoptionPet, AdoptionApplication, ContentReport, AppNotification, RescuerApplication
├── services/                 # Supabase services: auth, reports, responses, adoption, applications,
│                             # content reports, notifications, rescuers, push
├── screens/                  # User screens (welcome, login, home, map, reports, adopt, profile, forms, ...)
│   ├── admin/                # Admin dashboard, posts, applications, reported content, rescuers
│   └── drawer/               # About, Settings, Help & Support, Terms, Privacy Policy
├── utils/                    # Colors, styles, validators, date and name formats, theme controller, responsive layout,
│                             # rescue_planner.dart (A* Rescue Run Planner)
└── widgets/                  # Reusable widgets (cards, photo gallery, profile avatar, field labels, ...)

ai/                           # AI component: A* planner in Python, tests, comparison, results and charts (see ai/README.md)

supabase/
├── migrations/               # Database changes (run once each, in order)
├── functions/send-push/      # Edge Function that sends push notifications
└── scripts/                  # Admin, setup check, demo data, and test account scripts

data_science/
├── clean_data.py             # Downloads the WHO data (OWID Chart API) and cleans it for ASEAN
├── rabies_analysis.py        # Shared calculations used by the next two scripts
├── explore.py                # EDA (overview, statistics, distribution), analysis, findings, and charts
├── export_insights.py        # Writes assets/insights.json for the Insights screen
├── data/raw/                 # Downloaded rabies and population CSVs and metadata (also the offline fallback)
├── data/clean/               # Cleaned ASEAN data
└── figures/                  # Charts (PNG)

android/app/google-services.json   # Firebase config for push notifications
PRIVACY.md                         # Privacy policy (linked from the Google sign-in screen)
```

---

## 🔐 Privacy and Security

- **Row Level Security**: users can only change their own data; admin actions are checked in the database.
- **Adoption contact details** are only visible to the poster, admins, and applicants whose application was forwarded.
- **Report contact details** are visible to logged-in users so the owner of a lost pet can reach the reporter.
- **No IDs are uploaded.** Adopters agree to present a valid ID in person, in line with the **Data Privacy Act of 2012 (RA 10173)**.
- **Nothing important is deleted.** Removed reports, posts, and content are hidden and kept for records. Problem accounts are restricted instead of deleted.
- **Passwords** are handled by Supabase Auth and are never stored by the app. With Google sign-in, Pawnder receives only the name, email, and profile picture link, never the Google password.
- Full privacy policy: [`PRIVACY.md`](PRIVACY.md).

---

## ⚠️ Known Limitations

- **Submitting a report does not guarantee immediate rescue or assistance.**
- **Stray vs. lost pet:** Pawnder cannot confirm whether an animal is a stray or someone's lost pet. The *"Possibly a lost pet"* tag depends on what the reporter sees.
- **GPS spoofing:** the 200 m check-in can be bypassed with mock-location apps.
- **Updates are not instant:** lists refresh every 10–20 seconds and with pull-to-refresh (not real-time).
- **Dark mode** is for the user side only. The admin side, Login, and Welcome screens stay light.
- **Older reports** made before contact details were added have no *Contact the Reporter* card.
- **Address text** comes from OpenStreetMap (or the phone's geocoder) and may be incomplete in some areas, such as a missing barangay. The pinned location itself is exact.
- **No payments or vet services:** the app does not handle donations, adoption fees, animal delivery, or veterinary and shelter services.
- **Free services:** OpenStreetMap Nominatim allows about 1 request per second; Gmail SMTP limits how many emails can be sent; the free Supabase project pauses after a week without use.
- **Partner organization:** [Strays Worth Saving](https://swsph.org/) is a proposed partner only and has not been contacted.
- **Rescuer verification depends on the admin**, so approval is not instant.
- **Google sign-in** only works in builds signed with a key whose SHA-1 is registered in Google Cloud. Admin accounts use email and password.
- **Platforms:** built and tested for Android.

---

## 🔮 Future Enhancements

- **Auto-timeout for responders** who do not check in within a set time
- **Photo proof** when marking an animal as rescued
- **Lost & Found** section for lost pets
- **Real-time updates** with Supabase Realtime
- **Nearby alerts** for new urgent reports
- **Optional ID verification** with a *Verified* badge, stored securely and visible only to admins
- **Dark mode** for the admin side

---

## 👥 Team

**Group 2**

- Aniñon, Shanea May B.
- Banaag, Ace Angela P.
- Cura, Dane Mercy J.

**Course Facilitator:** Mr. Maurice Oliver Dela Cruz

## 👥 Data Science & AI Team

**Group [number]**

- Cantos, Iloiza Jhane C.
- Pagdonsolan, Justine A.
- Pontilla, Jaesel S.

**Course Facilitator:** [Facilitator's name]
---

## 📚 References

- Cebu Daily News. (2025). *"Willing to adopt": Puppies, kittens used as food in reptile facilities.* https://cebudailynews.inquirer.net/624809/willing-to-adopt-puppies-kittens-used-as-food-in-reptile-facilities
- Interaksyon. (2024). *Public urged to provide temporary shelter for stray animals.* https://interaksyon.philstar.com/trends-spotlights/2024/07/23/280154/public-urged-provide-temporary-shelter-stray-animals/
- Our World in Data. (2026). *Population* [Chart Data API]. Data: HYDE (2023); Gapminder (2022); UN WPP (2024), with major processing by Our World in Data. https://ourworldindata.org/grapher/population
- Our World in Data. (2026). *Reported deaths from rabies* [Chart Data API]. https://ourworldindata.org/grapher/reported-rabies-deaths
- Philippine Daily Inquirer. (2022). *Saving the homeless: How stray animals struggle to find homes amid pandemic.* https://newsinfo.inquirer.net/1646978/saving-the-homeless-how-stray-animals-struggle-to-find-homes-amid-pandemic
- Strays Worth Saving. https://swsph.org/
- United Nations, Department of Economic and Social Affairs, Population Division. (2024). *World Population Prospects 2024.* https://population.un.org/wpp/
- World Health Organization. (2026). *Global Health Observatory data repository: Reported number of human rabies deaths.* https://www.who.int/data/gho
- References for the AI Rescue Run Planner (A* search) are listed in [`ai/README.md`](ai/README.md#references).