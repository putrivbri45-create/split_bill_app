# Panduan Setup Firebase & Uji Coba Realtime 2 Device Android

Aplikasi **Patungan** kini mendukung mode **Firebase Auth + Cloud Firestore Realtime** untuk sinkronisasi multi-user antar perangkat Android, sambil tetap mempertahankan mode lokal SQLite sebagai fallback jika proyek Firebase belum dihubungkan.

---

## 1. Setup Proyek Firebase di Firebase Console
1. Buka [Firebase Console](https://console.firebase.google.com/) dan buat proyek baru (misal: `patungan-split-bill`).
2. Aktifkan **Authentication** -> tab **Sign-in method** -> aktifkan **Email/Password**.
3. Buat **Cloud Firestore Database** (pilih mode *Production* atau *Test*, lalu terapkan aturan dari file `firestore.rules` di tab **Rules**).
4. Daftarkan aplikasi Android di Firebase Console:
   - Package name / Application ID: **`com.patungan.app.patungan`** (sesuai `android/app/build.gradle.kts`).
   - Unduh file **`google-services.json`** dan simpan di:
     ```text
     android/app/google-services.json
     ```
   *(Alternatif jika tidak memakai `google-services.json`, isi nilai `FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_MESSAGING_SENDER_ID`, dan `FIREBASE_PROJECT_ID` pada file `.env` sesuai contoh di `.env.example`.)*

---

## 2. Mengembalikan Progress SQLite Sebelumnya (Jika Diperlukan)
Progress sebelum migrasi Firebase sudah disimpan aman ke Git:
- **Branch backup**: `backup/sqlite-progress`
- **Tag checkpoint**: `checkpoint-sqlite-v1`

Untuk melihat atau kembali ke versi SQLite sebelumnya:
```bash
git checkout backup/sqlite-progress
```

---

## 3. Cara Uji Coba di 2 Device Android Secara Realtime
1. Pastikan kedua HP Android terhubung ke internet (Wi-Fi atau data seluler) dan jalankan build/install ke kedua perangkat:
   ```bash
   flutter pub get
   flutter build apk --debug
   ```
   Lalu install `build/app/outputs/flutter-apk/app-debug.apk` di **HP Android 1** dan **HP Android 2** (atau jalankan `flutter run` ke masing-masing device ID).
2. Di **HP Android 1**:
   - Buka halaman **Daftar** -> buat **Akun A** (misal `andi@test.com`).
   - Buat grup baru via **+ Buat Grup** (isi nama grup, nominal patungan awal, dan pembagiannya).
   - Buka detail grup tersebut -> lihat **Kode Undangan Grup** (6 karakter, misal `A7K9M2`) dan salin/bagikan.
3. Di **HP Android 2**:
   - Buka halaman **Daftar** -> buat **Akun B** (misal `budi@test.com`).
   - Di halaman **Beranda** atau **Grup Saya**, tap **Gabung** -> masukkan kode undangan `A7K9M2`.
4. **Verifikasi Realtime**:
   - **HP Android 1** dan **HP Android 2** langsung masuk ke grup yang sama.
   - Tambah/edit pengeluaran di **HP 1** -> daftar pengeluaran, total belanja, dan saldo **Kamu bayar / Kamu terima** di **HP 2** otomatis ter-update secara realtime.
   - Lakukan pelunasan (**Selesaikan Tagihan -> Bayar via QRIS**) di **HP 2** -> status lunas dan saldo di **HP 1** otomatis ikut ter-update tanpa perlu refresh manual.
