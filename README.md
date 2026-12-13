# Garis Komando

## Project EAS · Adaptive Game AI

Buka **Play → pilih faksi → pilih peta**, tekan **J** hingga **MISI ADAPTIF AKTIF**, lalu pilih **Deploy**. Mode satu pemain melawan CPU tersedia di Desert, Volcanic, Jungle, Car Park dan Bridge Game. Amati panel evaluasi setiap 30 detik waktu permainan. Tekanan mengubah ukuran dan jeda gelombang, anggaran, komposisi, serta pilihan aksi NPC.

- **Grafik DDA** menampilkan riwayat skor dan perubahan tekanan selama laga.
- **Sorot Regu** menandai tujuan perintah CPU di minimap. Klik lagi untuk melihat kelompok berikutnya.
- Di layar hasil, tekan **J** atau klik tombol di kanan atas grafik untuk berganti antara laporan adaptasi dan grafik jumlah pasukan.

[Panduan demo dan pengujian EAS](EAS.md) menjelaskan rumus DDA, batas PCG, cara mengulang seed, serta perbedaan antara perilaku bertahan, merebut bendera dan menekan wilayah pemain.

## Build macOS

Untuk bermain dari hasil build, buka **GarisKomando.app**. Untuk membangun dari sumber, gunakan macOS, Python 3, Git LFS dan Unity dengan modul **Mac Standalone (Mono)**. Jalankan dari folder proyek pada volume APFS.

```sh
git lfs pull
python3 Tools/build_macos.py
```

Skrip memilih Unity **6000.3.28f1** jika terpasang, lalu **6000.6.0f1** sebagai alternatif. Gunakan `--editor /path/to/Unity.app` untuk memilih lokasi lain. Skrip menyalin proyek ke direktori sementara agar penggantian API Unity 6.6 dan perubahan paket tidak mengubah sumber Unity 6.3. Proses menjalankan tes Misi Adaptif sebelum membuat aplikasi Universal (Apple Silicon dan Intel) dan memeriksa tanda tangan lokal dengan `codesign`. Aplikasi, laporan dan log tersimpan di `Builds/macOS-<tanggal>-<waktu>/`. Build lokal ini menggunakan tanda tangan ad hoc dan belum melalui notarisasi Apple.

## Clone dan build Windows

Pasang [Git LFS](https://git-lfs.com/) dan **Unity 6.3 LTS 6000.3.28f1** dengan dukungan **Windows Standalone (Mono)**. Gunakan akun GitHub yang sudah menerima undangan repositori.

```sh
git lfs install
git clone https://github.com/jejow/garis-komando.git GarisKomando
cd GarisKomando
git lfs pull
```

1. Di **Unity Hub**, pilih **Add → Add project from disk** dan buka folder `GarisKomando` yang berisi `Assets/`, `Packages/`, dan `ProjectSettings/`. Tunggu proses impor aset dan kompilasi pertama selesai.
2. Buka `Assets/GarisKomando/Scenes/MainMenu.unity` dan tekan **Play** untuk mencoba proyek di Editor. Untuk mencoba PCG, DDA, dan Game AI, pilih salah satu dari lima peta, aktifkan **MISI ADAPTIF**, lalu pilih **Deploy**.
3. Untuk membuat EXE, buka **File → Build Profiles**, aktifkan **Windows**, pilih **Intel 64-bit**, lalu klik **Build**. Simpan hasilnya di folder seperti `Builds/Windows`. Jalankan `GarisKomando.exe` dari folder hasil build bersama folder data dan DLL-nya.

Untuk memeriksa simulasi Misi Adaptif di Editor, pilih **Garis Komando → Misi Adaptif → Jalankan Pengujian** dan lihat hasilnya di Console.

## Peta

- **Level 2, Desert**: blue fort in the north-west, red fort in the south-east, a river with bridges, rock walls.
- **Level 7, Volcano**: a central road between two forts, a maze of rock on either side, lava and erupting volcanoes.
- **Level 16, Jungle**: swamps that only robots can cross, rope bridges, ruins, two pyramids, crocodiles, day rain.
- **Level 17, "Car Park"**: a city of concrete car parks, quays and a canal.
- **Level 18, "Bridge Game"**: a ruined harbour city on a wide river, its three long bridges blown up, robots wading across.

Press PLAY and choose your side on the faction screen: **red** under General Zod of ZodCorp, or **blue** under
General EvilZod of Evil Takeover Industries; the CPU plays the other one. Neutral objects are grey.

## How to play

Capture **flags** to take whole territories: every building and gun in a territory changes sides with its flag. The
more territory you hold, the faster your fort and factories build. Factories keep building the unit you chose.
Any robot can board an empty vehicle or gun, and snipers can shoot a driver out of his seat.

**Winning:** get a robot through the gate into the enemy fort, or destroy the fort. Either one eliminates that team.
A team with no robots, vehicles or guns left also loses its fort.

### Main menu

| Key | Action |
|---|---|
| Arrows / W A S D | Move the focus |
| Enter / Space | Confirm |
| Esc / Backspace | Back |
| ← / → (level select) | Pick the level |
| Enter (level select) | Deploy |
| T (level select) | HIGH SCORES: your ten best victories per level and difficulty |
| N (level select) | UNIT STATS: GARIS KOMANDO (the game's own numbers) or CUSTOM (your numbers from the Unit editor); shown once you have saved Custom stats there |
| C (level select) | Difficulty: **Easy** (every unit unlocked; the CPU waits 45 s, thinks slower and attacks with smaller groups), **Medium** (the default: the standard CPU, your factories two tech levels up) or **Hard** (the standard CPU, base build lists, and a missile cannon on a front tower of each fort) |
| H (level select) | Head start on/off (off by default): level 2 adds 2 light tanks, 2 jeeps and a medium tank at your fort, level 17 an MLRS and a heavy tank. This is a Garis Komando addition. |

Options (in the main menu and the pause menu, on four tabs: MAIN, GAME, GRAPHICS, ADVANCED): volumes, HUD scale,
fullscreen, edge scroll, health bars, screen shake, calm screen, graphics quality and more.

### Camera

| Input | Action |
|---|---|
| W A S D / arrow keys | Scroll the map (W A S D pause while Ctrl or Alt is held, so Ctrl+A etc. stay orders) |
| Mouse at the screen edge | Edge scroll (can be turned off in Options) |
| Middle mouse drag | Turn and tilt the view (FREE CAMERA, on by default); with FREE CAMERA off in Options it drags the view |
| Mouse wheel | Smooth zoom, from a close tactical view out to the whole map |
| Minimap, left click / drag | Jump the view there |

### Selecting

| Input | Action |
|---|---|
| Left click | Select a unit (a click on a squad member selects its squad) |
| Left drag | Box select |
| Shift + click / drag | Add units to the selection or remove them |
| Double-click | Every one of your units of that type on screen |
| Ctrl + R / V / C / A | All robots / all vehicles / all guns / all robots and vehicles |
| R / V / G | Jump to your next robot / vehicle / gun |
| Ctrl + 1 … 9, 0 | Save the selection as a group |
| 1 … 9, 0 | Select that group. Press again to move the camera to it |

### Orders (right mouse button)

| Input | Action |
|---|---|
| Right click | Context order: move (attack-move unless the unit is already next to enemies), attack, capture a flag, board an empty vehicle or gun, enter the enemy fort through its gate, repair at a repair station, crane repair, pick up grenades from a crate |
| Ctrl + right click | Force attack-move |
| Ctrl + right click on an empty vehicle, gun or building | Attack an empty vehicle, gun or building |
| Alt + right click | Plain move (no attack-move) |
| Shift + right clicks | Queue waypoints (shown as markers); releasing Shift sends them |
| Z + right click | Only the selected unit closest to the target obeys |
| Right click on the minimap | Same orders, sent to that spot on the map |

### Buildings and production

| Input | Action |
|---|---|
| Left click your fort or a factory | Open its production window. You can also use the factory list or a "manufactured" message |
| Click a unit tile | Build it now. The last unit in the queue keeps repeating |
| Right click / Shift + click a unit tile | Add it to the queue (up to 5; click an entry to remove it) |
| SET RALLY / CLEAR (window) | Set or clear the factory's rally point. Shift chains several points; Esc cancels |
| Right click on the map with the window open and no units selected | Set a rally point (Shift chains several) |
| B | Factory list |
| C | Place a stored gun (Esc or right click cancels) |
| Space | Jump to the last message's event |
| F10 | Hide or show the HUD |
| U | Hide or show the lower interface panels |
| - / + | Game speed: slower / faster |
| Esc | Pause menu (resume, options, controls, restart, quit). It also closes the production window or cancels a tool |

A production window shows the build time for the selected unit. Each flag you own makes production faster; damage to
the building makes it slower.

### Command line and capture kit (for recording; normal players never need it)
| Option / key | What it does |
|---|---|
| `-level L02` / `-level L17` | Start straight in that level (skips the menu) |
| `-take` | Recording run: music off, Easy CPU and the L02 head start preselected in the menu, exactly 60 fps |
| `-demo` | The CPU plays both sides |
| `-cinematic` | Start in the low fort-to-fort flyover camera |
| `-maptop` | Render a 4096 px top-down map of the level into a `captures` folder next to the game, then quit |
| `-showcase` or Ctrl+Shift+F12 | Enable the capture kit keys below |
| F8 | Demo mode on/off (CPU vs CPU) |
| F9 | Cinematic camera: orbit, chase, flyover, crane-up, back to the RTS camera |
| F10 | Hide / show the HUD |
| F11 | Pause the CPU players only |
| `+` / `-` | Game speed 1x / 2x / 4x |
| `[` / `]` | Cinematic camera slower / faster |
| N | A full day/night cycle in 60 s (again: normal clock) |
| F7, then 1-9, 0 or `-` | Showcase scenes staged with the real simulation: 1 vehicles manoeuvre, 2 driver snipe + steal, 3 rocks and sandbags blasted, 4 flag capture, 5 blue fort falls, 6 bot vs bot 4x, 7 lone robot walks into the blue fort, 8 robot line-up, 9 explosion sizes (turret toss), 0 building breaks apart, `-` weapon line-up |

## Requirements

- **Unity 6.3 LTS** (6000.3.27f2 or a later 6000.3 patch) with the **Universal Render Pipeline** (URP 17.3). The
  packages in `Packages/manifest.json` are resolved automatically.
- Windows 10/11 with a DirectX 11/12 GPU. The game targets 60 fps. It was developed and tested on Windows only.
- EXPERIMENTAL, provided as they are: a Mac build (one app for Apple-chip and Intel Macs, ad-hoc signed only, never run
  on a real Mac), a Linux build (64-bit x86-64, never run on a real Linux machine) and touch screen and gamepad input
  (not tried on real devices).

Simulation checks are under the **Garis Komando** menu: *Run Parity Report*, *Run Bot Checks*,
*Run Pathing Stress Test* and *Audio → Write Sound Coverage Report*. The EditMode tests are in the Unity Test Runner.
Gameplay adjustments are listed by **Garis Komando → Deviations → Write Deviations Block**: bridge auto-repair, a
higher driver-snipe chance, the level 2 head start and the Easy CPU.
