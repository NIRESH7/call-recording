# Sales CRM & Android Call Recorder — Complete Install & Setup Guide

![Sales CRM — Android Setup & Permissions Guide](docs/android_setup_guide.jpg)

**Live AWS Backend & Swagger Docs:** `http://3.109.200.133:8000/docs` *(pre-configured as the default URL in the APK)*

---

## Option A: Install Directly via APK (`Sales_CRM_Call_Recorder_Signed.apk`)

### 1. Install the APK
1. **Uninstall any older version** of *Sales CRM* if already installed on your phone.
2. **Temporarily pause Play Protect** *(only needed when installing directly from WhatsApp)*:
   - Open **Google Play Store** → tap your **Profile icon** (top-right) → **Play Protect** → tap **⚙️ Settings** → turn **OFF** *"Scan apps with Play Protect"*.
3. Tap **`Sales_CRM_Call_Recorder_Signed.apk`** to install.
   - If prompted for *Unknown Apps*, tap **Settings** → turn **ON** *"Allow from this source"* → press Back → tap **Install**.
4. **Turn Play Protect back ON:** Go back to **Play Store → Play Protect → ⚙️** → turn *"Scan apps with Play Protect"* back **ON** *(this will not affect the installed app)*.

---

## Option B: Enable USB Debugging & Install via USB (No Play Protect / Restricted Prompts)

### 1. Turn ON Developer Options & USB Debugging on Android
1. Open **Phone Settings → About phone** *(on Samsung/Vivo/iQOO: **About phone → Software information**)*.
2. Tap **Build number** *(or **Software version** / **MIUI / HyperOS version**)* **7 times** until it says *"You are now a developer!"* (enter your PIN if asked).
3. Go back to **Settings → System → Developer options** *(or **Additional settings → Developer options**)*.
4. Scroll down and turn **ON** **USB debugging** *(on Xiaomi/Vivo/iQOO, also turn ON **Install via USB** if shown)*.
5. Connect your phone to your PC via USB cable → choose **File Transfer (MTP)** → tap **Allow** on the *"Allow USB debugging?"* popup (tick *Always allow from this computer*).

### 2. Install via ADB from PC
```powershell
adb devices
adb install -r "Sales_CRM_Call_Recorder_Signed.apk"
```

---

## Step 2: Enable the 2 One-Time App Permissions (Sales Mode)

1. Open **Sales CRM** and log in as Sales (`sales1@salescrm.com` / `sales123`).
2. **Allow Auto-Return Overlay** *(automatically returns to Sales CRM when a call ends)*:
   - Tap **Allow Auto-Return Overlay** in the yellow banner → select **Sales CRM** → turn **ON** → press Back.
3. **Allow Call Recorder Accessibility** *(enables full-call audio recording on Android 10–15)*:
   - Tap **Enable Call Recorder Accessibility** → **Downloaded apps** → **Sales CRM Call Recorder** → tap the toggle.
   - If Android shows **"Access denied / Restricted setting"**:
     - If **`Remove setting restrictions`** appears inside the popup → tap it and confirm PIN/fingerprint.
     - Otherwise → long-press the **Sales CRM** app icon → **App info (ⓘ)** → tap **⋮ (top-right)** *(on Vivo/iQOO/Xiaomi/OnePlus/Realme, scroll to the very bottom of App info instead)* → **Allow restricted settings** → confirm PIN/fingerprint.
   - Return to **Accessibility → Downloaded apps → Sales CRM Call Recorder** → turn **ON**.

---

## Step 3: Demo Credentials & Walkthrough

| Role | Email | Password |
| :--- | :--- | :--- |
| **Admin** | `admin@salescrm.com` | `admin123` |
| **Sales 1 (Arun)** | `sales1@salescrm.com` | `sales123` |
| **Sales 2 (Priya)** | `sales2@salescrm.com` | `sales123` |

### Admin Demo
- **Sales Team tab:** Add new sales team members and monitor assigned/converted counts.
- **Leads tab:** Add leads manually or upload `sample_leads.xlsx` via **Bulk Excel**.
- **Overview tab:** Tap **Auto-Assign Unassigned Leads (Average Balance)** or assign leads manually.
- **Recordings tab:** Play, pause, replay, and scrub through every sales rep's call recordings, notes, remarks, and lead status.

### Sales Demo
- **My Leads tab:** Tap **Call Now** on any assigned lead → allow **Phone & Microphone** permissions on first tap → phone dials directly (no call picker) and records audio *(turn **Speaker ON** during the call for clearest 2-way voice on non-rooted Android)*.
- **Cut the call:** App automatically navigates back to the **Post-Call Summary** screen → listen to the recording, choose Lead Status (`Converted`, `Follow-Up`, `In Progress`, `Not Interested`), add Notes & Remarks, and tap **Save Call Recording & Notes**.
- **Call History tab:** Play, replay, scrub audio, or edit Notes/Status anytime!
