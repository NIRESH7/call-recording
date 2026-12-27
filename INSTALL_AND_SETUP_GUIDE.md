# Sales CRM & Call Recorder — Install & Setup Guide (v1.1.7)

> **Live Cloud Backend:** `http://3.109.200.133:8000` (Swagger Docs: `http://3.109.200.133:8000/docs`)
> **Single Standalone APK:** `Sales_CRM_Call_Recorder_Signed.apk` (100% Free — No Root, No Shizuku, No Paid APIs)

![Android Setup Guide](docs/android_setup_guide.jpg)

---

## Demo Credentials
| Role | Email | Password |
|---|---|---|
| **Admin** | `admin@salescrm.com` | `admin123` |
| **Sales 1** | `sales1@salescrm.com` | `sales123` |
| **Sales 2** | `sales2@salescrm.com` | `sales123` |

---

## Step 1: Install the APK on Android
1. Download and tap **`Sales_CRM_Call_Recorder_Signed.apk`** → tap **Install**.
2. If you see *"Install unknown apps"* → tap **Settings** → allow from your browser / WhatsApp / File Manager → tap **Install**.
3. If **Google Play Protect** blocks the sideloaded APK:
   - Open **Play Store → Profile icon → Play Protect → ⚙️ (Settings)** → temporarily turn OFF **Scan apps with Play Protect**.
   - Install the APK, then turn **Scan apps with Play Protect** right back **ON**.

---

## Step 2: Turn On Developer Options (One-Time Only)
1. Open **Settings → About Phone** *(or About Device → Version)*.
2. Tap **Build Number** **7 times** until it says *"You are now a developer!"*.
3. *(Optional for USB install/debugging: enable **USB Debugging** inside Developer Options.)*

---

## Step 3: Sign In & Enable One-Time Permissions (Sales Role)
1. Open **Sales CRM**, switch to the **Sales** tab, and sign in (`sales1@salescrm.com` / `sales123`).
2. Tap **`Call Setup · Configure`** at the top of **My Leads**:
   - **Call Recorder Accessibility:** Turn **Sales CRM Call Recorder** **ON**.
     - *Android 13–16 Restricted Settings fix:* If the switch is grayed out, open **Phone Settings → Apps → Sales CRM → `⋮` (top-right) → Allow restricted settings** (confirm PIN/fingerprint), then return and turn Accessibility **ON**.
   - **Auto-Return Overlay:** Tap **Allow** *(skip if Android Go says unavailable)*.
   - **2-Way Folder Sync:** Tap **Allow**.

---

## Step 4: Pair HD 2-Way (Wireless ADB) — Android 11–16 (20-Second One-Time Setup)
*Captures true hardware `AudioSource.VOICE_CALL` (both Sales & Client voices cleanly — no speakerphone, no root, no ODialer, works on Realme, Pixel, Motorola, Samsung, OnePlus, Oppo, Vivo, Redmi, Nothing!)*

1. Connect the phone to **Wi-Fi** *(or any Hotspot)*.
2. In **Sales CRM**, tap **`Call Setup · Configure`** → tap **Enable** next to **`HD 2-Way (Wireless ADB)`** *(leave the bottom sheet open)*.
3. Keep both **Sales CRM** and **Settings** visible at the same time:
   - **Option A (Split-Screen):** Open Recent Apps → tap `⋮` above **Sales CRM** → **Split screen** → choose **Settings**.
   - **Option B (No Split-Screen? Use Floating / Pop-up Window):** Keep **Sales CRM** open in the background, then open **Settings** in **Pop-up View / Floating Window** *(Recent Apps → tap `⋮` or app icon above **Settings** → **Floating window / Pop-up view**)*. *(Important: Do not close or minimize the pairing code dialog before tapping Pair & Activate, otherwise Android generates a new code.)*
4. In **Settings**:
   - Go to **System / Additional Settings → Developer Options**.
   - Turn **Wireless Debugging** **ON** → tap **Allow**.
   - Tap the words **Wireless Debugging** → tap **Pair device with pairing code**.
   - Note the **5-digit Port** *(the 5 digits after `:` in `IP address & Port`)* and the **6-digit Pairing Code**.
5. In **Sales CRM**:
   - Enter the **5-digit Port** and **6-digit Code** → tap **`Pair & Activate`**.
   - You will see green **`HD 2-Way VOICE_CALL Active`**! Close Split-Screen.

*(Note: Keep **Wireless Debugging ON** when using HD 2-Way mode; after a phone reboot, simply toggle Wireless Debugging ON once and it auto-reconnects. On Android 8–10 devices like Redmi 9, Wireless ADB is skipped automatically and built-in 2-way recording works natively!)*

---

## Step 5: Call, Auto-Record, Listen & Save
1. Tap green **Call** on any assigned lead → places a direct cellular call (no call picker).
2. Speak normally (**both voices** are recorded cleanly).
3. Hang up → app **automatically opens Post-Call Summary**!
4. Tap **Play** to listen, select Lead Outcome (**Converted / Follow-Up / In Progress / Not Interested**), add **Notes & Remarks**, and tap **Save** → uploaded live to AWS!
5. Both **Sales** (*Call History*) and **Admin** (*Recordings*) can search, filter, and **Play / Replay / Seek** any recording anytime.
