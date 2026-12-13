# Garis Komando · Project EAS Adaptive Game AI

**Mulai dari Play → pilih faksi → Desert → J sampai MISI ADAPTIF AKTIF → Deploy.** Pilih CPU Medium agar perbandingan antarpercobaan konsisten. Mode ini tersedia di Desert (L02), Volcanic (L07), Jungle (L16), Car Park (L17) dan Bridge Game (L18) untuk satu pemain melawan satu CPU. Pilihan **J** tersimpan untuk semua peta. Matikan **Misi Adaptif** untuk kembali ke mode klasik. Pertandingan adaptif dipisahkan dari peringkat klasik.

Bagian yang ditunjukkan untuk EAS adalah evaluasi performa, pembangkitan gelombang valid, pemilihan taktik dan panel Misi Adaptif. Sistem ini berbasis aturan. Tidak ada model ML/RL atau proses pelatihan.

## Apa yang berubah saat bermain

Tata letak dan bangunan awal setiap peta tetap. PCG membentuk bala bantuan CPU selama pertandingan. Pilihan CPU di menu mengatur lawan dasar. Panel **Misi Adaptif** memperlihatkan tingkat tekanan yang dihitung ulang tiap 30 detik waktu permainan.

| Tekanan | Regu atau kendaraan per gelombang | Jeda dasar | Anggaran | Batas kendaraan | Pilihan NPC |
|---|---:|---:|---:|---:|---|
| Ringan | 2 | 90 dtk | 2 | 0 | Infanteri bergerak ke pos sendiri, berjaga, lalu kembali ke kendali CPU. |
| Sedang | 3 | 60 dtk | 5 | 1 | Satu jeep dan dua regu. Utamakan bendera netral yang dapat dijangkau. |
| Berat | 5 | 45 dtk | 10 | 2 | Sedikitnya satu unit light. Utamakan wilayah pemain dan lawan musuh di sepanjang rute. |

Jumlah di panel menghitung satu regu sebagai satu perintah. Batas kapasitas menghitung setiap anggota regu. Jeda dihitung sejak gelombang terakhir. Saat tingkat berubah, pemain mendapat sedikitnya 8 detik pemberitahuan. Hitung mundur bisa lebih panjang jika titik masuk atau kapasitas belum tersedia.

### Cara membaca keputusan DDA

Panel menunjukkan seed, tingkat sebelum dan sesudah evaluasi, skor, jumlah musuh yang dikalahkan, unit sendiri yang hilang, bendera pemain dan CPU, perubahan bendera pemain dalam tanda kurung, serta persentase kesehatan benteng. Dua angka pertempuran dan perubahan bendera mencakup 30 detik terakhir. Jam evaluasi menunjukkan waktu pengambilan data. Angka bendera di panel mengikuti evaluasi terakhir. Bilah wilayah di atas layar menghitung zona yang dikuasai saat ini, termasuk kawasan benteng.

- Buka **Grafik DDA** untuk melihat skor pada sumbu kiri (emas, −1 sampai +1) dan tingkat tekanan pada sumbu kanan (biru, Ringan hingga Berat). Saat benteng kritis, tingkat bisa turun walau skor tinggi.
- Klik notifikasi gelombang atau **Sorot Regu** untuk memindahkan kamera ke tujuan perintah awal. Klik tombol lagi untuk berpindah kelompok. Garis di minimap menghubungkan titik masuk dan sasaran selama delapan detik. Jalur sebenarnya mengikuti rintangan di peta. Status gerak, kontak atau penjagaan ditampilkan saat radar dan visibilitas mengizinkan.
- Setelah pertandingan, laporan menampilkan seed, tingkat akhir, jumlah evaluasi dan perubahan tingkat, gelombang yang masuk, penundaan, jumlah kelompok dan unit, serta pembagian perintah CPU. Jumlah perintah menunjukkan keputusan awal saat pengiriman. Tekan **J** atau klik tombol di grafik untuk berganti antara laporan adaptasi dan grafik jumlah pasukan.

### Rumus dan ambang keputusan

- **Pertempuran** dihitung dari selisih musuh yang dikalahkan dan unit sendiri yang hilang, dibagi empat dan dibatasi antara −1 dan +1.
- **Wilayah** dihitung dari selisih bendera pemain dan CPU, dibagi jumlah seluruh bendera.
- **Kemajuan** dihitung dari perubahan bendera pemain sejak evaluasi sebelumnya, dibagi dua dan dibatasi antara −1 dan +1.
- **Skor** = 0,45 × pertempuran + 0,30 × wilayah + 0,25 × kemajuan.

Dari Sedang, skor ≥ 0,32 menaikkan tekanan dan skor ≤ −0,32 menurunkannya. Dari Ringan, skor ≥ 0,08 memulihkan Sedang. Dari Berat, skor ≤ 0,12 mengembalikan Sedang. Ambang masuk dan keluar berbeda agar tingkat stabil. Kesehatan benteng ≤ 40% langsung memicu Ringan, termasuk saat skor tinggi.

Jika belum terjadi banyak pertempuran, selisih wilayah saja hanya bisa menyumbang sampai 0,30 ke skor. Karena itu mode Sedang juga menggunakan **Dominasi wilayah**. Syaratnya adalah selisih bendera sedikitnya 60% dari jumlah bendera di peta selama dua evaluasi berturut-turut dengan pihak yang sama unggul. Kalau pemain memimpin, tekanan menjadi Berat selama jumlah benderanya tidak berkurang dan skor mencapai minimal +0,08 di kedua evaluasi. Kalau pemain tertinggal, tekanan menjadi Ringan selama jumlah benderanya tidak bertambah dan skor paling tinggi −0,08 di kedua evaluasi. Merebut kembali satu bendera memutus rangkaian ketertinggalan. Aturan skor dan darurat benteng tetap didahulukan.

### Validasi PCG dan keputusan NPC

1. Generator mengundi jenis unit yang memenuhi tingkat, anggaran, kapasitas tim, dan batas 18 bala bantuan aktif. Biaya grunt dan psycho masing-masing 1, tough dan jeep masing-masing 2, light bernilai 3. Saat satu pilihan membuat sisa regu tidak muat, generator menelusuri pilihan lain sebelum menunda gelombang. Dengan pengaturan bawaan, gelombang Berat bisa muat dalam sembilan slot unit.
2. Kandidat lokasi di sekitar benteng harus berada di zona CPU, di tanah atau jalan kering, cukup luas, bebas dari lava, objek, area pendaratan shuttle dan jalur keluar, serta berjarak setidaknya 96 piksel simulasi dari unit pemain. Titik masuk antarkelompok memiliki jarak sedikitnya empat petak pada salah satu sumbu.
3. Untuk setiap kandidat, AI memeriksa konektivitas rute sesuai jenis unit, kepemilikan bendera dan jarak. Jika sasaran prioritas tidak ada, AI mempertimbangkan bendera lain yang belum dikuasai. Jika tidak ada bendera yang dapat dijangkau atau tekanan Ringan, AI mencari pos pertahanan. Penjagaan berakhir 40 detik setelah penempatan.
4. Sistem memeriksa seluruh rencana sebelum memunculkan unit. Jika satu titik gagal atau kapasitas kurang, seluruh gelombang ditunda dan diperiksa lagi 12 detik kemudian. Evaluasi dan pengiriman berhenti saat pertandingan selesai.

## Urutan demo dan pengujian

| Bagian | Tindakan | Bukti yang perlu terlihat |
|---|---|---|
| 1. Kondisi awal | Aktifkan J di Desert dan mulai pertandingan. | Seed pada HUD, Sedang, 3 kelompok, jeda 60 detik. |
| 2. Performa naik | Sebar empat regu merah ke bendera yang berbeda sejak awal. | Bandingkan perubahan jumlah bendera dengan skor pada detik ke-30. Jika ambang terlewati, tunjukkan 5 kelompok, jeda 45 detik dan taktik Tekan Wilayah. |
| 3. Performa turun | Tunjukkan sesi saat unit dan wilayah hilang. | Tunjukkan metrik sebelum dan sesudah evaluasi. Saat Ringan, sorot 2 regu, jeda 90 detik dan aksi Bertahan jika gelombang sudah masuk. |
| 4. Variasi PCG | Ulangi dengan faksi dan tingkat yang sama, lalu bandingkan dua seed. | Komposisi, posisi, atau sasaran dapat berbeda. Sebagian seed bisa menghasilkan jenis regu yang sama. |
| 5. Batas dan pengulangan | Di Unity, pilih **Garis Komando → Misi Adaptif → Jalankan Pengujian**. | Buka Console dan cari `[Misi Adaptif]`. Tunjukkan hasil tes seed, batas unit, area tertutup, pemulihan dan akhir laga. |

Sesudah laga, buka grafik adaptasi dan cocokkan perubahan tingkat dengan keputusan yang tampak di rekaman. Perlihatkan satu perpindahan regu menuju sasaran dan satu regu berjaga. Masukkan juga satu contoh pengujian ketika generator menolak lokasi atau kapasitas yang tidak sesuai.

**Bedakan jenis bukti.** Pertandingan menggunakan kondisi aktual pemain. Pengujian Editor memakai skenario terkendali agar ambang tertentu, kondisi berbahaya dan perilaku saat gagal dapat diuji berulang. Pada tingkat Sedang, pengujian menjalankan 300 langkah simulasi dengan CPU aktif untuk setiap kombinasi peta dan faksi. Log keputusan per pertandingan memakai penanda `[Misi Adaptif/DDA]` dan `[Misi Adaptif/PCG+AI]`.

Setiap pertandingan adaptif mendapat seed baru. Untuk mengulang seed di macOS, tutup game, jalankan perintah berikut dari folder aplikasi, lalu pilih mode adaptif seperti biasa.

```sh
open -n GarisKomando.app --args -adaptiveSeed 42
```

Di Windows, bila berkas permainan tersedia, jalankan dari PowerShell di folder hasil build.

```powershell
.\GarisKomando.exe -adaptiveSeed 42
```

Nilai yang diterima adalah 1 sampai 999999. Hasil identik memerlukan faksi, kondisi dunia, pengaturan, urutan tindakan, dan waktu evaluasi yang sama. Seed ini hanya mengendalikan generator gelombang.

## Pengujian lima peta

Perintah **Garis Komando → Misi Adaptif → Jalankan Pengujian** menjalankan pengujian dasar dan pemeriksaan tambahan berikut. Gunakan pengaturan bawaan untuk waktu dan jumlah pasukan yang konsisten.

| Skenario | Kriteria lulus |
|---|---|
| Lima peta × dua faksi × tiga tingkat | Seluruh 30 kombinasi mengirim kelompok sesuai aturan. Lokasi kering, jarak aman, biaya, rute, jumlah unit dan ringkasan diperiksa. |
| Desert, dua faksi, seed 1–16 per kapasitas | 32 kasus dengan 8 slot ditunda. Semua 96 kasus dengan 9, 10 atau 18 slot tersedia mengirim gelombang Berat lengkap. |
| Desert merah, seed 42, empat bendera awal | Dua gelombang berisi masing-masing 9 unit masuk pada detik 45 dan 90. Batas 18 unit aktif menahan gelombang ketiga. |
| Dominasi wilayah di Jungle | Saat bendera tertinggal 0–10 lalu 0–12, evaluasi pertama mempertahankan Sedang dan evaluasi kedua memicu Ringan meskipun satu musuh dikalahkan. Merebut kembali satu bendera memutus rangkaian ketertinggalan. Keunggulan bertahap juga diuji untuk kedua faksi. |
| Evaluasi dan hasil | Riwayat menyimpan urutan waktu, skor, tingkat dan metrik setiap evaluasi. Jumlah perintah sesuai jumlah kelompok yang dikirim. |
| Pemisahan mode | Mode klasik, Unit Editor dan pertandingan dua CPU tetap terpisah. |

### Hasil pengujian di Windows

Di Unity Editor 6000.3.28f1, pengujian simulasi pada salinan terpisah lulus untuk 30 kombinasi peta, faksi dan tingkat serta 128 kasus kapasitas. Pengujian komponen antarmuka mencakup pemilihan kelima peta, pencegahan klik menembus panel, grafik, dua sasaran di minimap, serta pergantian laporan akhir. Pengujian ini berjalan tanpa tampilan grafis.

Dalam uji terpisah, simulator C# menjalankan 20 sesi dengan CPU aktif selama 150 detik per sesi. Tiap peta diuji dari kedua faksi dengan dua pola permainan. Pada pola pertama pemain diam. Pada pola kedua pemain mengirim hingga enam kelompok ke bendera terdekat di awal laga. Semua sesi menggunakan seed dunia 1 dan seed gelombang 42.

| Peta | Gelombang | Unit masuk | Perintah bertahan | Rebut bendera | Tekan wilayah |
|---|---:|---:|---:|---:|---:|
| Desert | 8 | 55 | 4 | 15 | 5 |
| Volcanic | 8 | 54 | 4 | 18 | 0 |
| Jungle | 8 | 58 | 0 | 21 | 5 |
| Car Park | 8 | 57 | 4 | 15 | 5 |
| Bridge Game | 8 | 66 | 2 | 12 | 15 |
| **Total** | **40** | **290** | **14** | **81** | **30** |

Dari 100 evaluasi, 23 menghasilkan tekanan Ringan, 71 Sedang dan 6 Berat. Di Desert, faksi merah yang diam menghadapi tekanan Ringan pada detik ke-120. Dengan empat perintah awal, faksi yang sama mencapai tekanan Berat pada detik ke-30. Di Jungle, faksi merah yang tertinggal 0–10 lalu 0–12 mendapat tekanan Ringan pada detik ke-150. Hasil ini mencakup pembukaan pertandingan dengan satu seed gelombang. Keseimbangan hingga pertandingan berakhir masih perlu diuji lewat permainan penuh.

## Bukti versi sebelumnya di Unity 6000.6.0f1

Gambar dan cuplikan log di bawah berasal dari uji macOS pada commit `9585379b`. Tampilan grafik, ringkasan akhir dan dukungan lima peta ditambahkan sesudah pengambilan gambar.

### Rekaman tiga pertandingan di Mac M4

Pengujian menggunakan build uji macOS pada 1440 × 810, faksi merah, CPU Medium, dan Head Start nonaktif. Skrip perekam mengirim perintah pemain dan mengarahkan kamera. Permainan menghitung sendiri kepemilikan bendera, kerugian, skor, dan keputusan CPU. Waktu pada tabel mengikuti jam simulasi. Perekam dan perintah otomatis hanya disertakan pada build uji.

| Sesi | Kondisi yang diamati | Keputusan yang terlihat |
|---|---|---|
| A · Seed 42, empat regu disebar | Detik 30, bendera 4–1, skor +0,38 | Sedang → Berat. Pada detik 45 CPU mengirim satu light, satu jeep, satu psycho, dan dua tough ke wilayah pemain. Detik 60, skor +0,04 mengembalikan Sedang. |
| B · Seed 42, tanpa perintah | Detik 60, bendera 0–3, skor −0,13 | Sedang. Jeep, grunt, dan psycho mendapat perintah Rebut Bendera. Jeep masuk di petak (32, 21). |
| C · Seed 914, tanpa perintah | Detik 60, bendera 0–3, skor −0,13 | Sedang. Jeep, tough, dan psycho mendapat perintah Rebut Bendera. Jeep masuk di petak (29, 20). |
| C · Performa turun | Detik 120, tujuh unit hilang, skor −0,66 | Sedang → Ringan. Pada detik 150, tepat 90 detik setelah gelombang pertama, psycho dan grunt menuju pos pertahanan. |
| C · Pemulihan | Detik 210, empat musuh kalah tanpa kehilangan unit, skor +0,15 | Ringan → Sedang. Pada detik 218 CPU mengirim tiga kelompok. CPU sudah menguasai semua bendera sehingga ketiganya memilih Bertahan. |

Bandingkan **A dan B** untuk melihat pengaruh performa pada seed yang sama. Bandingkan **B dan C di detik 60** untuk melihat variasi PCG dengan skor dan tingkat yang sama. Dalam **sesi C**, gelombang pertama dan ketiga sama-sama Sedang tetapi memilih aksi berbeda karena perubahan kepemilikan bendera.

| A · Tekan Wilayah | C · Bertahan |
|---|---|
| [![Tekanan Berat dengan lima kelompok](Docs/EAS/berat.webp)](Docs/EAS/berat.webp) | [![Tekanan Ringan dengan dua regu](Docs/EAS/ringan.webp)](Docs/EAS/ringan.webp) |
| **B · Sedang dengan seed 42** | **C · Sedang dengan seed 914** |
| [![Jeep, grunt, dan psycho](Docs/EAS/sedang42.webp)](Docs/EAS/sedang42.webp) | [![Jeep, tough, dan psycho](Docs/EAS/sedang914.webp)](Docs/EAS/sedang914.webp) |

Klik gambar untuk memperbesar panel. [Cuplikan log pengujian](Docs/EAS/Bukti-Pengujian.txt) mencatat skor setiap evaluasi, waktu masuk, jenis unit, petak awal, petak tujuan dan perintah NPC.

Pada Mac uji, persiapan shader Desert mencapai batas 120 detik saat pertama dibuka. Pada percobaan berikutnya tahap tersebut memerlukan sekitar 0,68 detik. Ini hanya waktu persiapan shader. Sediakan waktu tambahan untuk pemuatan aset sebelum demo.

### Pengujian terkontrol di Editor

| Uji terkontrol | Hasil |
|---|---|
| Seed 1–8 untuk setiap faksi, dunia dan kondisi awal tetap | 16 percobaan menghasilkan 5 komposisi unik setelah urutan jenis unit diabaikan. Pengulangan seed 1 pada masing-masing faksi memberi jenis, titik masuk, tujuan dan aksi yang sama. |
| Kinerja naik atau turun | Pada kedua faksi, kondisi unggul menghasilkan 5 kelompok di detik ke-45. Kondisi sulit menunda gelombang hingga detik ke-90 dengan 2 regu bertahan. |
| Evaluasi beruntun | Penghitung pertempuran dan perubahan bendera direset. Kesehatan benteng 40% memicu Ringan walaupun skor tinggi. Pemulihan kembali melalui Sedang. |
| Zona CPU ditutup lalu dibuka | Tidak ada tambahan unit pada detik ke-60. Setelah zona dibuka, gelombang valid muncul pada detik ke-72. |
| CPU aktif dan akhir laga | Sedikitnya satu kelompok berpindah lebih dari satu petak menurut jumlah perpindahan pada kedua sumbu selama 300 langkah simulasi. Kemenangan mengakhiri evaluasi dan pengiriman. |
| Batas dan pemisahan mode | Tim penuh menunda gelombang. Pertandingan klasik tanpa aktivasi, tanpa CPU, dan dua CPU tidak memulai Misi Adaptif. |

## Lokasi implementasi

| Sistem | Berkas |
|---|---|
| DDA, PCG, pemilihan sasaran dan penjagaan | [ZAdaptiveMission.cs](Assets/GarisKomando/Scripts/Sim/ZAdaptiveMission.cs) |
| Pencatatan unit yang hilang dan jam simulasi | [ZWorld.cs](Assets/GarisKomando/Scripts/Sim/ZWorld.cs) |
| Perencana CPU dan status penjaga | [ZBot.cs](Assets/GarisKomando/Scripts/Sim/ZBot.cs) dan [ZBot.CpuDefend.cs](Assets/GarisKomando/Scripts/Sim/ZBot.CpuDefend.cs) |
| Inisialisasi dan panel | [ZGame.cs](Assets/GarisKomando/Scripts/View/ZGame.cs) dan [AdaptiveMissionUi.cs](Assets/GarisKomando/Scripts/UI/AdaptiveMissionUi.cs) |
| Grafik skor dan tekanan | [AdaptiveTrendGraphic.cs](Assets/GarisKomando/Scripts/UI/AdaptiveTrendGraphic.cs) |
| Laporan akhir laga | [GarisKomandoEndScreen.cs](Assets/GarisKomando/Scripts/UI/GarisKomandoEndScreen.cs) |
| Skenario uji | [ZAdaptiveMissionChecks.cs](Assets/GarisKomando/Scripts/Editor/ZAdaptiveMissionChecks.cs) |

## Pengumpulan di Classroom

Cantumkan identitas kelompok, nama dan NRP setiap anggota, serta tautan video yang dapat dibuka dosen. Jelaskan bagian Misi Adaptif yang dikembangkan di proyek ini. Simpan data pribadi anggota di pengumpulan Classroom.
