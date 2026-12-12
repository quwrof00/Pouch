# Pouch

Pouch is an Android-first personal expense tracker built with Flutter. It watches your payment notifications locally on your phone, prompts you to categorize what you spent, and shows how much you can safely spend each day to stay within your monthly budget.

All data stays on your device in a local SQLite database. There is no backend, no account, no cloud sync, and no analytics.

## How It Works

```mermaid
%%{init: {'theme': 'dark', 'themeVariables': { 'darkMode': true, 'background': '#090A0F', 'primaryColor': '#6366F1', 'primaryTextColor': '#F3F5F8', 'lineColor': '#9BA3B4' }}}%%
flowchart LR
    A["UPI Payment / Bank SMS"] --> B["Android Notification Listener"]
    B --> C["Heads-up Prompt"]
    C --> D["Quick Categorize Modal"]
    D --> E["Local SQLite (Drift)"]
    E --> F["Home & Daily Budget"]

    style A fill:#1E2240,stroke:#6366F1,color:#F3F5F8
    style B fill:#161820,stroke:#3B82F6,color:#F3F5F8
    style C fill:#161820,stroke:#FBBF24,color:#F3F5F8
    style D fill:#161820,stroke:#14B8A6,color:#F3F5F8
    style E fill:#161820,stroke:#22C55E,color:#F3F5F8
    style F fill:#1E2240,stroke:#6366F1,color:#F3F5F8
```

## Features

- **Automatic detection:** Listens to Google Pay and bank SMS notifications (currently tuned for Google Pay and HDFC Bank SMS) and pops up a quick modal to pick a category, edit the merchant, or mark a bill as shared.
- **Personal share for split bills:** If you pay ₹900 for a group dinner and your share is ₹300, only ₹300 counts toward your monthly spending. Unfulfilled shared bills are highlighted until you mark them as reimbursed.
- **Daily safe-to-spend:** Set a monthly budget and see how much you can spend per day for the rest of the month.
- **Activity & filtering:** Search by merchant or note, filter by Expenses/Income, date range, or multiple custom categories, swipe left to delete (with Undo), or hold for quick actions.
- **Insights:** 7-day spending chart, category breakdown, daily average, and a side-by-side comparison of any two months.
- **Daily check-in reminder:** Optional evening notification (defaults to 10:00 PM) to log anything you missed.
- **4 dark themes + light mode:** Indigo, Cobalt, Teal, and Emerald presets, plus CSV export in Settings.

## Installing the APK

1. Download `app-release.apk` from the **Releases** page.
2. Open it on your Android phone and install it.
3. Open Pouch and complete the short setup.
4. Enable **Notification access** for **Expenses GPay Listener** when prompted (or later in **Settings -> Notification access**).
   - On Android 13+, if the toggle is greyed out under Restricted Settings: go to **Settings -> Apps -> Pouch -> 3-dot menu -> Allow restricted settings**, then enable Notification access.
   - Set **App info -> Battery usage** to **Allow background activity** / **Don't optimize** so the OS does not pause notification detection.

## Building from Source

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter test
flutter build apk --release --target-platform android-arm64
```
