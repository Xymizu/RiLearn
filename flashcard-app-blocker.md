# Sistem Gerbang Hafalan (Flashcard App Blocker) - Android

Dokumen desain untuk upgrade app flashcard: saat membuka aplikasi tertentu (misal TikTok), pengguna harus menyelesaikan hafalan dulu sebelum aplikasi itu bisa dipakai.

---

## 1. Tujuan

- Pengguna memilih aplikasi yang "dijaga" di Settings.
- Pengguna memilih deck flashcard yang dipakai sebagai gerbang.
- Saat aplikasi terjaga dibuka, layar flashcard muncul menutupinya.
- Jika hafalan lulus, aplikasi terbuka selama durasi tertentu (grace window), lalu terkunci lagi.

---

## 2. Alur Sistem

```
Buka TikTok
   |
   v
AccessibilityService mendeteksi paket "com.zhiliaoapp.musically"
   |
   v
Apakah paket ada di daftar terjaga?  --tidak--> abaikan
   | ya
   v
Apakah masih dalam grace window?     --ya-----> biarkan terbuka
   | tidak
   v
Luncurkan GateActivity (flashcard) di atas TikTok
   |
   v
Jawab N kartu, skor >= threshold?
   | ya                         | tidak
   v                            v
Simpan waktu unlock         Ulang kartu / tetap terkunci
Tutup GateActivity          (tombol Home / Kembali)
TikTok terlihat lagi
```

---

## 3. Komponen

| Komponen | Fungsi |
|---|---|
| `BlockerAccessibilityService` | Mendeteksi aplikasi yang sedang di depan |
| `GateActivity` | Layar flashcard gerbang, menampilkan deck terpilih |
| `GraceManager` | Menyimpan dan mengecek masa akses setelah lulus |
| `BlockedAppRepository` | Menyimpan daftar app terjaga + deck per app (Room/DataStore) |
| `SettingsScreen` | Pilih app, deck, jumlah kartu, durasi akses |
| `AppPickerScreen` | Daftar aplikasi terpasang dari `PackageManager` |

---

## 4. Izin dan Setup Pengguna

Pengguna harus mengaktifkan manual:

1. **Accessibility Service**: Settings > Accessibility > nama app kamu > ON.
2. **Display over other apps** (opsional, hanya jika pakai overlay).
3. **Abaikan battery optimization** supaya service tidak dimatikan sistem.
4. **Autostart** di HP tertentu (Xiaomi, Oppo, Vivo, Realme).

Buat layar onboarding yang menuntun langkah-langkah ini, dan cek statusnya setiap app dibuka.

### AndroidManifest.xml

```xml
<uses-permission android:name="android.permission.QUERY_ALL_PACKAGES" />
<uses-permission android:name="android.permission.FOREGROUND_SERVICE" />

<application ...>

    <activity
        android:name=".gate.GateActivity"
        android:exported="false"
        android:excludeFromRecents="true"
        android:launchMode="singleTask"
        android:taskAffinity="" />

    <service
        android:name=".blocker.BlockerAccessibilityService"
        android:exported="true"
        android:permission="android.permission.BIND_ACCESSIBILITY_SERVICE">
        <intent-filter>
            <action android:name="android.accessibilityservice.AccessibilityService" />
        </intent-filter>
        <meta-data
            android:name="android.accessibilityservice"
            android:resource="@xml/accessibility_config" />
    </service>

</application>
```

### res/xml/accessibility_config.xml

```xml
<accessibility-service xmlns:android="http://schemas.android.com/apk/res/android"
    android:accessibilityEventTypes="typeWindowStateChanged"
    android:accessibilityFeedbackType="feedbackGeneric"
    android:canRetrieveWindowContent="false"
    android:notificationTimeout="100"
    android:description="@string/accessibility_desc" />
```

`canRetrieveWindowContent="false"` sengaja dipakai karena kita hanya butuh nama paket, bukan isi layar. Ini lebih aman dan lebih mudah dijelaskan jika suatu hari dipublikasikan.

---

## 5. Implementasi Inti (Kotlin)

### 5.1 Deteksi aplikasi

```kotlin
class BlockerAccessibilityService : AccessibilityService() {

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event?.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) return

        val pkg = event.packageName?.toString() ?: return
        if (pkg == packageName) return                // abaikan app sendiri
        if (pkg == "com.android.systemui") return     // abaikan status bar

        val blocked = BlockedAppRepository.getBlockedPackages()
        if (pkg !in blocked) return
        if (GraceManager.isUnlocked(pkg)) return

        val intent = Intent(this, GateActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            putExtra(GateActivity.EXTRA_TARGET_PKG, pkg)
        }
        startActivity(intent)
    }

    override fun onInterrupt() {}
}
```

Catatan: baca daftar terjaga dari cache di memori (bukan query database tiap event), karena event ini bisa sering terpanggil.

### 5.2 Grace window

```kotlin
object GraceManager {
    private val unlockUntil = mutableMapOf<String, Long>()

    fun unlock(pkg: String, minutes: Int) {
        unlockUntil[pkg] = System.currentTimeMillis() + minutes * 60_000L
    }

    fun isUnlocked(pkg: String): Boolean =
        (unlockUntil[pkg] ?: 0L) > System.currentTimeMillis()
}
```

Untuk bertahan setelah service restart, simpan juga ke DataStore.

### 5.3 GateActivity

```kotlin
class GateActivity : ComponentActivity() {

    companion object { const val EXTRA_TARGET_PKG = "target_pkg" }

    private lateinit var targetPkg: String

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        targetPkg = intent.getStringExtra(EXTRA_TARGET_PKG) ?: run { finish(); return }

        val config = BlockedAppRepository.getConfig(targetPkg)  // deck, jumlah kartu, durasi

        setContent {
            FlashcardGateScreen(
                deckId = config.deckId,
                requiredCards = config.requiredCards,
                minScore = config.minScore,
                onPassed = {
                    GraceManager.unlock(targetPkg, config.graceMinutes)
                    finish()                       // kembali ke app target
                },
                onGiveUp = { goHome() }
            )
        }
    }

    // Tombol Back = kembali ke home, bukan ke app yang diblokir
    override fun onBackPressed() = goHome()

    private fun goHome() {
        startActivity(Intent(Intent.ACTION_MAIN).apply {
            addCategory(Intent.CATEGORY_HOME)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK
        })
        finish()
    }
}
```

---

## 6. Data Model

```kotlin
@Entity
data class BlockedApp(
    @PrimaryKey val packageName: String,
    val appLabel: String,
    val deckId: Long,            // deck flashcard untuk gerbang
    val requiredCards: Int = 5,  // jumlah kartu yang harus dijawab
    val minScore: Float = 0.8f,  // minimal 80% benar
    val graceMinutes: Int = 10,  // durasi akses setelah lulus
    val enabled: Boolean = true
)
```

---

## 7. Halaman Settings

- Daftar aplikasi terpasang dengan search dan toggle on/off (ambil dari `PackageManager.getInstalledApplications`, filter app yang punya launcher intent).
- Per aplikasi: pilih deck, jumlah kartu, skor minimum, durasi akses.
- Pengaturan global: mode darurat, jadwal aktif (misal hanya 08.00-22.00), status izin.

---

## 8. Fitur Tambahan

| Fitur | Keterangan |
|---|---|
| Mode darurat | Tombol "Skip" dengan tunggu 30 detik atau batas 1-2x per hari |
| Pilih kartu cerdas | Prioritaskan kartu yang sering salah / jatuh tempo (spaced repetition) |
| Statistik | Berapa kali gerbang dibuka, akurasi, streak |
| Jadwal | Gerbang hanya aktif pada jam tertentu |
| Pengacakan | Kartu diacak tiap sesi supaya tidak hafal urutan |
| Anti-cheat | Mode ketik jawaban atau multiple choice, bukan sekadar "flip lalu klik benar" |

---

## 9. Edge Case dan Masalah Umum

- **Service dimatikan sistem**: minta whitelist battery optimization, tampilkan peringatan jika service tidak aktif.
- **Gate muncul berulang**: pastikan `GraceManager` dicek sebelum launch dan Activity memakai `singleTask`.
- **Gate muncul saat pindah layar di dalam app target**: event `WINDOW_STATE_CHANGED` bisa terpicu berkali-kali, jadi debounce beberapa ratus ms.
- **Pengguna menonaktifkan service**: deteksi dengan mengecek `Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES` saat app dibuka.
- **Pengguna menghapus app kamu**: tidak bisa dicegah, itu batasan sistem.
- **Multi-window / floating window**: perlu diuji karena event bisa berbeda.
- **Android 13+**: butuh izin notifikasi jika memakai foreground service dengan notifikasi.
- **Distribusi Play Store**: penggunaan AccessibilityService harus dideklarasikan dan dijelaskan di Play Console. Untuk pemakaian pribadi (APK langsung) tidak masalah.

---

## 10. Rencana Pengerjaan

1. **Tahap 1 (MVP)**: AccessibilityService + GateActivity + 1 deck tetap + grace window.
2. **Tahap 2**: Halaman Settings (pilih app, pilih deck, durasi) dan penyimpanan Room.
3. **Tahap 3**: Onboarding izin, deteksi service mati, whitelist battery.
4. **Tahap 4**: Spaced repetition di gerbang, statistik, mode darurat.
5. **Tahap 5**: Jadwal aktif dan polishing UI.

---

## 11. Catatan Keamanan dan Privasi

- Hanya baca nama paket aplikasi (`canRetrieveWindowContent=false`).
- Jangan mengirim data aplikasi yang dibuka ke server.
- Simpan semua konfigurasi secara lokal.
