# Changelog

Pockette is pre-release: no release has been published. Versions here are the repository's checkpoints (`VERSION`, tags).
What ran on a real R36S is said in each entry; everything else is untested on a unit.

## Unreleased

## 0.0.19

- **PlayFont and Hydrolik are not in the first release.** The menu shows each only where it is: in an image built with it, or added from a card.
- **Names as their makers write them:** NTT-Files in the menu, its messages and on its own screens (1.5.1), and an app added from a card by its printed name (NTT-Piano, not `nttpiano`); MIDIDOS in capitals. Folders and packages keep their names.
- **Known: USB headphones in the USB-C port are not always found,** at the start or after sleep, mostly on consoles with built-in Wi-Fi. The speaker and the headphone jack are not affected.

## 0.0.18

Ran on the 2 GB unit (2027-01-01): first start, NTT-Files, DOS, sleep and wake, power off; no kernel error but the USB headset's.

- **Cards start through Pockette's own loader,** built from published source, so a release can carry it. It has started both units; on the 1 GB one from a whole new card, with sleep, Restart and Power off right (2027-01-01).
- **"Can you see this?" fills the screen** on a card's first start: big block letters with an eye, the four buttons to press, and colours that change with each ping. It was four small lines of text. Not run on a unit.
- **USB headphones come back after sleep** on a board with built-in Wi-Fi when they were in from power on: once the radio has been told to let go of the port, the port is restarted at once. Before, it could take until
  *Tools > USB devices*. Tested against a fake USB bus, not run on a unit.
- **More DOS logs are kept:** the newest 200 starts on a data card (30 on the boot drive, as before).
- **The unit goes to sleep by itself** after 10 minutes with no button, no sound and a still screen; *Settings > Auto sleep* sets the time or turns it
  off. A message comes 15 seconds before, and any button keeps it awake. Copies, checks, downloads and file transfers are not interrupted. DOS and PlayFont do not
  sleep by themselves yet. Not run on a unit.
- **A freeze leaves its log:** the kernel's messages are kept over a reset again; since 2026-12-14 only the first second and a half was. Not run on a unit.
- **DOS programs run in mididos 0.7.0** (was 0.4.0): old sequencers such as Cakewalk 3.0 can record from a MIDI keyboard, big chords keep all their notes, the built-in synthesizer is a little
  louder and no longer distorts when it and the program are loud together, and a file keeps the date a program gives it. Tried on a computer, not run on a unit.
- **Newer music programs in the image:** nttplay 0.2.5, NTT-Files 1.5, PlayFont 0.4.6 (messages show during its report) and LAUNCHER, which now rests when nothing happens. Not run on a unit.
- **Your own SoundFont in NTT-Files:** a `.sf2` in its data folder plays MIDI in place of the image's. The image's nttplay can make one from a Gravis UltraSound folder. Played on the unit.
- **NTT-Files shows a MIDI song's voices** as it plays: how many sound, of how many allowed, on which instruments, and how many notes were cut short. Seen on the unit.
- **A bigger battery in the menu:** five characters wide, green with a bolt and a slow pulse while charging, yellow and red when low. Seen on the unit.
- **The volume as five rising steps in the menu,** next to the battery, lit by tens of a percent; both percentages stand right after their pictures. Seen on the unit.
- **Smooth bars are right:** six characters of the font (the left eighth blocks) had their widths reversed; the menu's theme, the screen mirror and NTT-Files have the corrected font.
- **The charger is seen:** Pockette says when it is plugged in or out, and the battery reads *Charging* (it read *Not charging*). Not run on a unit.
- **USB headphones on a board with built-in Wi-Fi:** the Wi-Fi radio, which Pockette does not use and which shares the USB-C port's wires, is now told to let go of them at the start.
  On the unit headphones then came at once in 9 of 10 plugs. For headphones already in at power on, the port's 5 V now goes off for a moment so the radio can be told (not run on a unit). A file `pockette/keep-radio` on the boot drive leaves it alone.
- **MIDI plays with 256 voices** (was 64) in NTT-Files, Hydrolik and apps that use the image's nttplay, so dense songs no longer lose notes: at 64 the last chord of
  `STRIVING.MID` lost most of its orchestra hit. The same engine played 240 voices at twice real time on a unit in NTT-Tracker; not heard through nttplay there yet.
- **A piece of music comes with the image:** "Citadel at Dawn" (74 s, up to 252 voices) is put in `Music/` on the games card once. Not run on a unit.
- **`pockette/install` is there on a new card:** the folder was only made once there was something to install.
- **A loader that a release can carry** (started a unit on 2026-12-24: picture, sound, Restart, power off and charging while off were right): mainline U-Boot 2026.01 from its published source, unpatched, in the same places on the
  card and behind the same Rockchip start-up code as the loader used until now. `image/loader/build-loader.sh` builds it, `image/write-loader.sh` changes only the
  loader of a card and puts the old one back, `make-card.sh --loader pockette` makes a whole card. Its boot commands are tested in QEMU.
- **File transfer:** send files and folders to the cards, and get them back, from any web browser on the same network, with a PIN from the handheld's
  screen. Needs a USB Ethernet adapter. A cut transfer leaves no half files. Tested on a computer only, not run on a unit.
- **Device Calibration is taken out:** on a unit it found nothing to change and froze in its GPU stage. The battery run-down stays, now under
  *Settings > Battery* with *Run-down results* (not run on a unit).

## 0.0.17

`pockette-next-14` booted on the 2 GB unit (2026-12-17); its menu, NTTFiles and PlayFont ran, and its endings and LAUNCHER were not tried. The entries below are otherwise not run on a unit.

- **Device Calibration:** stress tests of the screen, CPU, GPU, sound, memory and cards find this unit's useful clocks and what they cost, and a
  battery run-down records its discharge curve, which Battery status then shows. Nothing changes until *Use the results* is chosen.
  Either run can be started silently (X).
- **nttplay 0.2.3:** a chord no longer loses notes when voices run out, a loud module is turned down instead of clipping, and the number of MIDI
  voices can be set (`NTTPLAY_VOICES`; not set yet). Not heard on a unit.
- **mididos 0.4.0:** a splash while DOS loads, Pockette's notices over DOS programs, load times in `engine.log`, the Sound Blaster's MIDI port
  and System Exclusive in.
- **A board with built-in Wi-Fi is remembered,** and the USB port restarts on it take turns between a plain one and one with the OTG switch and
  the old enumeration scheme: the second alone often failed to find a headset.
- **USB devices** (Tools): lists what is on the USB port and what each thing is wired to, and searches for one that did not show up by
  restarting the port, with a progress bar; it says why boards with built-in Wi-Fi need that.
- **Top bar marks** for headphones, USB sound, MIDI, keys, network, storage and other USB devices.
- **Only LÖVE and DOS built in:** Solarus, AGS, Godot, Ren'Py and Pyxel are now opt-in packages (`r36s-runtime-*.deb` in
  `pockette/install/`), built with the image.
- **nttplay 0.2.1:** MIDI and tracker endings are no longer cut off or click.
- **Reports on the data card:** with a data card in, every report, log, benchmark and check result goes to its `pockette-units/<unit>/`, what was
  written to BOOT is copied there, and each shutdown adds the kernel's log.
- **From r3i6nos, which is retiring:** command-line tool packages install from a card and are on `PATH`; a template and build script
  for ports of open-source programs (`ports/_template/`, `tools/build-port.sh`). Stream tool packages (yt-dlp, gallery-dl, streamlink) ported and built; each starts under Python 3.14 in Docker.
- **Apps and tools over the network:** Settings > Packages checks a signed catalog, gets updates and adds packages (USB Ethernet).
- **Screen mirror:** Settings > Screen mirror shows an app's screen as a web page on the same network.
- **IO Checker** (input and output checks) ported; its package is not built yet.
- **Image build fixes:** Python is built again when its module options change (an image came out with no TLS), the build stops when a
  module asked for is missing, and Hydrolik's package is taken under either of its file names, stopping when the folder holds neither.
- **The shared R36S build images are here now** (moved from r3i6nos): `tools/r36s-image.sh build|clean|buildroot`
  (`docs/BUILD-IMAGE.md`). The clean-room image also has `bsdtar`, which installs apps.
- **USB earphones play clean (on a unit):** while sound plays on USB, the USB controller's interrupts move off the busiest core and the
  processor's clock stops switching. `pockette/usb-audio-hold.txt` on the boot drive (`off`, `irq`, `clock` or a speed in MHz) turns
  either off, to compare. The core that serves USB also stays out of deep sleep then (`sleep` in that file allows it again).
- **A playing app can hold the CPU clock up** (`docs/APPS.md`), so a decoder is not left at a low clock; it goes back when the app stops.
- **NTTFiles 1.4** (in images built with it): MIDI plays through the General MIDI SoundFont, with seeking and retro pictures.
- **nttplay 0.2.0** (starts faster; tracker music mixes 19 to 42 % faster), taken from ansiapps' shared packages' own build.
- **Wi-Fi comes back after a USB-C device that did not start is unplugged:** the USB port restarts quietly every 4 s while nothing is
  on it, for 3 minutes.
- **The audio clock's divider no longer runs at twice its rating** (its source was at 1200 MHz; now 600 MHz on a unit). The sound check's
  timing of the pitch no longer counts each play's start-up as slowness.
- **USB headphones on a board with built-in Wi-Fi:** plugging them in now restarts the USB port by itself, as the USB port check did when
  they first played on such a unit. With the USB-C port now a host only (it is never used as a USB device), the
  headset came up and played on such a unit, though only sometimes at the first tries: the port is now restarted every 4 s, for up to
  3 minutes, until the device comes.
- **Restart is in the Power menu,** beside Sleep and Power off.
- **Hydrolik, ansiapps' music player, is in the menu** (in images built with it): your music from its folder on the data card or the
  games card, played by the image's own decoder.
- **Restart comes back instead of hanging on a black screen (on a unit):** the kernel now restarts and powers off through the power chip,
  which power-cycles the board as a cold start does (the cause found by another R36S firmware's author).
- **The sound check times the sound clock first:** 12 s of silence at three rates show whether sound plays at the right pitch (another
  firmware found mainline playing 48 kHz as slow as 20 kHz on R36S boards).
- **Heat is held by power, not by steps:** the processor's thermal zone uses the `power_allocator` governor, which another R36S
  firmware found holds four busy cores near 82 C where the kernel's default let them reach the 115 C power-off. The device report lists it.
- **The second card slot works.** Enabled at boot it stopped the unit before the screen came up, every way it was tried; added by the kernel
  after boot, a card in it opened at `/roms2` on a unit (2026-12-13). The boot scripts now ask for it, so a data card opens a few seconds after
  the menu. It runs at high speed (about 18 MB/s read), not the faster UHS modes yet.
- **An app's data moves to the data card,** as on r3i6nos: before NTTFiles, PlayFont or an added app starts, the menu offers to move or merge it,
  checking every file before the old one is deleted.
- **Saved settings are kept on the data card** (date and time, volume, sound choices, battery history) and come back on a fresh card.
- The device report is also copied to the data card.
- **The games list is in the menu,** by runtime, and reports open in a window of it instead of the console. Power off asks first.
- **Development tools are hidden** unless the file `pockette/developer` is on the boot drive. The pad test shows only where the image has it.
- The sound check's volume-key step plays its tone for the whole time it waits.
- Ren'Py games should start much sooner: the engine's scripts are compiled in the image.
- The console screens use ANSIapps Mono, 64x24 cells, as the menu does.
- The date and time, the Format questions and Eject are in the menu.
- The MIDI check also tries a device plugged in while a DOS program runs.
- A Benchmark item (with the development tools) runs every measurement in one go.
- **DOS programs play MIDI music with nothing plugged in:** mididos 0.3.0 with its built-in General MIDI synthesizer and the Fluid (R3) GM
  sound bank (148 MB, MIT). The graphics image grows from 245 to 397 MB. A USB MIDI device still takes over when plugged in.
- **LAUNCHER 0.8.0:** its DOS engine setting is gone (mididos is the only engine), and every program's About page shows the machine.
- **NTTFiles and PlayFont show the plug-in toasts** (headphones, USB, the data card, power) over their own screen, as on r3i6nos.
- **The big screens stay in place:** stray console lines (a boot message, a kernel error) no longer push the bar out of place; kernel
  messages stay in the logs instead of on the screen. The DOS start screen is centred.
- **Wi-Fi radio toasts in plain words:** "Wi-Fi radio off: a USB-C device has the USB bus", instead of the chip's name.
- **DOS no longer starts on a black screen:** a big screen says which program is starting, with a moving bar, the time and the ping,
  until DOS draws. How long DOS took is kept in the unit's folder.
- **The first start is easy to follow:** each phase (opening the cards, the unit check, making room for games, turning it on again,
  the data space) has a big screen in colour and block letters: where it is among the first start's steps, a bar and the time, and a band
  saying to leave the unit on, to press POWER, or that something went wrong. The console's colours are Nord.
- **The USB port check finds the Wi-Fi radio again after a failed USB device:** once headphones there have failed, the system stops watching
  the port, even for the radio, and the check said the board had no Wi-Fi. It now offers to restart the USB controller and looks again.
- **The USB port check can restart the USB controller,** as a Wi-Fi R36S's own firmware does when Wi-Fi is turned off: if the headphones still
  have not come, it offers to restart it with the older way of introducing USB devices, then watches for them. Only step by step; every USB
  device drops off for a moment.
- **The USB port check can power the USB-C port:** when the Wi-Fi radio lets go of the bus but the headphones do not come, it offers to switch
  the power chip's OTG switch on (the port's 5 V), which was off on the Wi-Fi unit.
- **The USB port check no longer says a Wi-Fi board has no Wi-Fi** when something is in the USB-C port: a device there takes the bus from the
  radio (seen on a unit), so it asks for the port to be emptied first, watches what plugging in does, and keeps the kernel's USB lines.
- **A USB port check** (with the development tools), for boards with built-in Wi-Fi: there the radio takes the only USB port, so USB headphones
  were never seen. The check switches the radio's likely power supply off for a moment and looks whether the USB-C port works then.

## 0.0.16

(After 0.0.15. Built as the graphics image with NTTFiles 1.3, PlayFont 0.3.6, nttplay, nttview and LAUNCHER; Pong's fix is not in it (the graphics image has no Pong); not run on a unit unless an entry says so.)

- **A card's first start no longer makes a data partition just to remove it** while growing EASYROMS (about 8 s once): `/data` appears at the next
  start. Tested on a loop device; not run on a unit.
- **Pong's vblank probe lines up with a vblank first and takes the median of nine frames** (it read 81 and 95 Hz for the 77.4 Hz panel, so it counted
  false late frames). Compiles and the Pong tests pass; the probe itself needs the panel, so it is not tested.
- **The boot log's first line has its start time** (`/proc` is now mounted before the first script is timed). Not run on a unit.
- **Growing EASYROMS keeps room for `/data`:** up to 2 GB (an eighth of a small card). A card made from the whole-card image ended with 64 MB.
- **Growing EASYROMS now turns the unit off** instead of restarting it, which hung on a black screen. On a unit (2026-12-13, fresh
  whole card): `/data` 2048 MB, EASYROMS 116 GB, the unit turned off and stayed off (LED off). A card already grown keeps its 64 MB until it is flashed again.
- **The bootloader is TreeOS's** (maintainer, 2026-12-13): the Rockchip vendor chain (DDR v2.12, U-Boot 2017.09 `gdd9a5b9`, BL31 v1.34) with `boot.ini`,
  which every run on the unit has booted through (59 boots counted on `u-a1a10604`). `image/make-card.sh` now writes it into the whole-card image by default,
  pinned by SHA-256 and never committed (`--own-loader` for our U-Boot 2026.01, which has not booted a unit). **Not for a release:** its source is not
  published, and `image/release.sh` refuses such an image. **Booted on a second unit** (2026-12-13, 2 GB, built-in Wi-Fi): first start, the automatic report, EASYROMS grown, button check 26 of 26, pings and tones heard; the restart after growing EASYROMS hung on a black screen (power off and on).
  Known with this loader: a restart hangs on a black screen.
- **Probing other R36S units** (all tested with fakes; in the graphics image built 2026-12-13, 244.1 MB of 245; not run on a unit):
  - A 2 GB unit is no longer taken for a possible clone.
  - The full report runs by itself at each unit's first boot, with a step count and the ping; no `report-on-boot` file needed.
  - It names the USB devices inside (vendor and product IDs, driver) and saves the running device tree, serial numbers and addresses zeroed.
  - New **Button check**: each button and stick direction in turn, with the code it sends.
  - The tester sheet asks for the original card's `.dtb` and screen files; `tools/keep-reports.sh` keeps them.
- **Reports are kept by unit**: `tools/keep-reports.sh` collects a card's results by unit ID; `docs/UNITS-TESTED.md` lists the units Pockette has run on.
- **No Restart in the menu**: a restart still hangs on a black screen on the unit. Power off and turn it on again.
- **Fixed: the new menu never appeared.** Reading the console's size replaced the menu script's own arguments, so its startup step ran the whole text
  menu instead of returning. Found on the unit, where the fixed build shows the new menu.
- **Fixed: a black screen until the first button press.** The menu now draws each change three times. Seen on the unit; this fix is not yet run there.
- **The session says why the text menu came up** (`session.log` and `menu.log` in the unit's folder on BOOT).
- **A new menu**: large rows with icons, groups in pop-over windows, the Nord theme. The old text menu stays as the fallback. It appears on the unit.
- **Add apps from a card**: put a `.deb` in `pockette/install` on EASYROMS; the menu installs the newest version and lists it. Tested with fake
  cards; not run on a unit.
- **The device report says what the wired network adapter is doing** (link, address, traffic, the address request's log). Tested with fakes; not run on a unit.
- **SSH (the development switch) works with an adapter plugged in at any time**, not only one already there at boot. Tested with fakes; not run on a unit.
- **mididos pinned at `16e0f6f`**, which adds a cell screen a DOS program can ask for (text drawn with ANSIapps Mono). No program uses it yet.
  The graphics image is built with it (244.4 MB of 245) and the host tests pass; not run on a unit.
- **The kernel is cut to this board** (41 MB to 21 MB), now the default; it ran on the unit, SSH included. `image/build.sh --full-kernel` builds the
  untrimmed one.
- **The graphics image's source archive**: `image/build.sh --config dos --legal` makes `legal-info.tgz` (target sources, with Pyxel's Rust crates), and a
  release needs it, Buildroot's tarball and, with a card image, the boot loader's. No release has been made.
- **mididos is built from a pinned commit** of its public repository (no local checkout needed), its `LICENCES.txt` is in the image, and its source and
  DOSBox Pure's are in the release's `legal-info`. `--mididos DIR` still builds a checkout, which the release script refuses. Not run on a unit.
- **The LED check first asks which colours are lit (a baseline), switches the other LEDs off while one is tested, and asks "is any LED lit now?"**, so it can say which LED is which and whether one is active low. Before it: **the LED check goes step by step too**: each LED stays OFF, then ON, then BLINKING until you have looked at the board and answered (A yes, B no, X not sure); B skips a LED, B at the start cancels.
- **The MIDI check goes step by step** (maintainer, 2026-12-12): in the menu it stops before and after every check, says in capitals what is needed (LISTEN, WATCH ITS SCREEN, PLAY THE DEVICE), and asks what you heard and saw (A yes, B no, X not sure); B skips a check, B at the start cancels. Not run on a unit.
- **A LED probe**: the device report lists every LED the kernel knows, and *Checks and reports > LED check* takes each off, on and blinking (3 s a step) so you can say which one on the board it is. Not run on a unit.
- **DOSBox Staging is gone; everything DOS is mididos** (maintainer, 2026-12-12). The image no longer builds or carries it (nor iir1, opusfile or speexdsp); `pockette-engine.txt` and
  `POCKETTE_DOS_ENGINE` are gone; the DOS IO Check runs mididos alone (its figures for tuning first); the graphics image needs `--mididos`. The image is 18 MB smaller (243.9 MB with every input). Not run on a unit yet.
- **USB sound cards with a MIDI port (a synth such as the FM-1) are no longer taken for headphones.** On the unit the FM-1's USB audio played PlayFont with heavy distortion and noise.
  `POCKETTE_USB_AUDIO=any` takes such a card anyway.
- **MIDI check, first unit run** (the FM-1: MIDI works both ways through Linux and mididos): `mididos-found` read the wrong key and the FM-1 part's write failed; both fixed.
  PlayFont's own report is now opt-in (`--playfont`).

## 0.0.15

(After 0.0.14, built and tested on a computer, with mididos f5dde1c; not run on a unit unless an entry says so.)

- **A MIDI check** (*Checks and reports > MIDI check*): with a USB MIDI device plugged in, it plays a chord and a drum from Linux and again from a DOS program
  through mididos, and listens to the device each time, in the kernel, in Linux and at the MPU-401 (reset, UART mode, IRQ 9). Not run on a unit yet.

## 0.0.14

(After 0.0.13, built and tested on a computer; not run on a unit unless an entry says so.)

- **Figures for tuning DOS sound and MIDI** (`docs/DOS-TUNING.md`): every start with mididos leaves `run.txt` (with what to try),
  `timeline.tsv`, `underruns.tsv`, `launcher.txt` and `engine.log` in the unit's `dos-runs/` folder (newest 30 kept; the DOS IO Check
  keeps them with its run and lists the key lines). `POCKETTE_DOS_SOUND_QUEUE` and `POCKETTE_DOS_SOUND_BUFFER` change the sound delay for
  one start. Tested with a fake engine; **not run on a unit**, and it needs mididos with `--stats` (a new image).
- **The DOS IO Check's underrun count for mididos is the real one**, not the first 200.
- **The Solarus sample works with the pad**: Start quits, the D-pad moves.
- ANSIapps Mono is credited as MIT, with its `LICENSE-MIT`.
- **Every longer wait now shows a count and pings**: making the data partition on the first boot, a card that is slow to open at boot, the
  Device report and switching the graphics driver.
- The image builds in r3i6nos's shared build image when it is there.
- **A report writes itself on the first boot**: `first-boot.txt` in the unit's folder on BOOT, to send back.
- **First start asks whether you can see the screen** and notes your answer (A, B, X or Y) on the card, with sounds in case you cannot.
- **The installer says when a card holds a console's original firmware** and can back it up to a file, checked, before anything is erased.
  Tested on files; not yet tried with a real card.
- **A short press of the power key puts the unit to sleep**, and the next wakes it; hold it 2 seconds to turn it off. Also in *Settings > Sleep*.
  Not yet tried on a unit.
- **Date and time**: asked once, with your time zone, and kept across restarts. *Settings > Date and time*.
- **Battery history** in *Settings > Battery*: status and health, how fast each game drains it, and a log.
- Releases will include PlayFont.
- Two things to try, each switched on by a file on BOOT: a restart through the clock chip's alarm (the plain restart hangs on the unit), and
  the GPU held at its top clock in games. And a third: the DOS emulator pinned to three cores.
- **Solarus games see the D-pad.**
- Arm's GPU driver no longer unbalances the board's power rail (the kernel warning at every idle).
- A crash now leaves its log in RAM, copied to the card at the next start.
- **Fixed: Ren'Py games did not start** (the new Ren'Py had no screen driver for the console). Rebuilt; not yet run on a unit.
- **Sleep writes a note** (`sleep.txt` in your unit's folder) saying whether the unit really suspended.
- **Battery calibration**: running on the battery now measures its real capacity from the current drawn against the charge used, shown in *Settings >
  Battery* beside the gauge's figure, with the time left at your recent draw.
- **A slow-blinking red dot at the top left of the menu when the battery is under 20 %.** Programs that own the screen do not show it yet.
- **Seen on the unit:** sleep really suspends the board (about 12 s asleep, woken by the power key); Ren'Py runs, with OpenGL ES, five times faster
  with 200 pictures than before.
- **The Runtime check is shorter** (about five minutes): Panfrost only and each runtime's own benchmark. The Arm-driver comparison and AGS's long
  test game run only when asked for.
- **A toast names USB devices** (a keyboard, an adapter, a stick) as they are plugged in and out.

(0.0.13 is the checkpoint of what follows, built and tested on a computer; not run on a unit.)

- **Every DOS program has `D:`** (`DOS/DOSDATA`, as the DOS prompt does), also when started from the Games list or LAUNCHER, unless its own
  folder mounts a `D:` (a CD game's batch file). Tested with a fake DOS engine, not on a unit.
- **Settings > Boot card > Grow EASYROMS to fill card** (`docs/BOOT-CARD.md`): EASYROMS takes all the boot card's free space. Files are
  copied to the new partition and compared before the old one is given up. The first boot does it by itself when EASYROMS holds
  256 MB or less. Tested on a loop-device card in a container, not on a unit.
- **NTTFiles replaces Commander** (`docs/NTTFILES.md`): the file manager was renamed. The menu item is now *NTTFiles*, in an image built with
  `image/build.sh --nttfiles DIR`; its data folder is `NTTFiles/`, and settings saved as Commander are still read. Built into the graphics image,
  with a fix for stuttering video on its Play tab; not run on a unit.
- **LAUNCHER: the menu's DOS item opens a program launcher** (`docs/DOS-LAUNCHER.md`), when the image is built with `image/build.sh --launcher
  DIR`: a list of your programs in groups of your own, a file browser to add them, and per-program speed, memory, video card, engine and pad
  buttons. The DOS prompt is inside it. The whole loop ran under mididos in a container, by pad script; no image built with it, not run on a unit.
- **Fixed: a DOS program that is a batch file** (`.BAT`) left DOSBox at a prompt when it ended; it is now `CALL`ed and the session ends.
- **mididos (DOSBox Pure) is the default DOS engine**, with the on-screen keyboard, menu and per-program keymaps DOSBox Staging has here (they
  read the same keymap files). A `pockette-engine.txt` saying `staging` in a program's folder runs it under DOSBox Staging, which also remains the
  engine of an image built without mididos. It has long file names too. Its keyboard, keymaps and long file names have not run on a unit.
- **The menu has one IO check.** *IO Checker (manual)* and *Clock check* are gone; *DOS IO Check* always compares DOSBox Staging with mididos
  and says so when the image has no mididos. `pockette-dos-check --mhz` still tests clocks from a shell.
- **The DOS IO Check compares two engines** (`docs/DOS-RUNTIME.md`): DOSBox Staging and mididos (DOSBox Pure), same emulated machine, one after the
  other, with a side-by-side table. mididos is in the graphics image only with `image/build.sh --mididos DIR`. The package cross-builds and both engines
  ran through the check in a container; no image built with it, nothing run on a unit.
- **Fixed: 1416 MHz did not take effect** on the first request after a boot: the CPU stayed at 1296 MHz while the logs said 1416. `clock.sh` now
  caps at 1296 first so the kernel sees the limit change. Existing tests pass; the fix has not run on a unit.
- **Fixed: the DOS check's CPU figures counted system time only, and its peak memory was never read.**

(0.0.11 is the checkpoint of what follows, built and tested on a computer; not run on a unit.)

- **PlayFont** (`docs/PLAYFONT.md`): ansiapps' SoundFont and synth host is a menu item (graphics image). It is a sold app and comes in only as the `PlayFont.deb` its own build makes, with `image/build.sh --playfont DIR`; without it the item says it is not in this image. Its files go on the data card, else the games card. The launcher is tested against a fake program; the image has not been rebuilt with it and it has not run on a unit.

- **DOSBox runs flat out, and IO Checker can be opened by hand.** Every DOSBox start (the menu's DOS item, games from the DOS list, the manual IO Checker) now switches to Panfrost, holds the CPU on the performance governor at the top clock the kernel offers (1416 MHz; 1512 only with the over-volt opt-in, which the kernel does not offer), and raises the DDR's floor to the top of its table (528 MHz; 666 stays behind the driver's cap), then puts the driver, governor, cap, boost and DDR floor back when it ends. The *Settings > CPU speed for games* choice no longer applies to DOS (`POCKETTE_DOS_MHZ` names another clock). The DOS IO Check and Clock check set their own clock and driver as before. New menu item *Checks and reports > IO Checker (manual)* opens IO Checker for DOS with nothing running: no self-run, every test starts only when the person starts it. Tests pass with a fake DOSBox, cpufreq, devfreq and driver; not run on a unit.

- **The graphics image has no LLVM.** Mesa's Panfrost shader compilers are built on the build machine only; the image's Mesa is built without LLVM, so about 240 MB less (the root tree is 231 MB, was 479 MB). Built and checked for leftovers; Panfrost with this Mesa has not run on a unit.

- **The installer takes a release's `.img.xz`.** It downloads the compressed image, checks it against the signed list, unpacks it to the download folder (one bar for both) and writes it. Unit tests pass on a computer; not tried against a real release or card.

- **Housekeeping and card speeds.** At every boot `pockette-cards tidy` runs beside the menu at `nice 19` and removes what a computer left on the cards (checked by content). The device report
  writes 16 MB to each open card and reads it back (`speed /roms ...`). strace is out of the graphics image. Tests pass on a computer; not run on a unit.

- **USB headphones.** Plug a USB headset or sound card into the OTG port and sound plays there (stereo), the volume keys move its own volume (capped at 75 percent of its
  range, a first level of about half of that, kept separately from the speaker's), and unplugging puts sound back on the speaker; a toast says "USB audio connected" or "removed". `pockette-sound usb off`
  keeps sound on the board. A game already running keeps the speaker until it is started again. Tests with a fake USB card pass; not yet run on a unit.

- **A menu and per-program keymaps for DOS.** L1 + R1 opens a menu over the picture (Keymap, Send F10, On-screen keyboard, Resume; L1 + R1 no longer sends F10). The
  Keymap page changes what the pad's ten one-touch buttons send for the program that is running, choosing each key on the on-screen keyboard (or a mouse button, or nothing),
  and keeps it on the card in `DOS/DOSDATA/KEYMAPS/`, one file for each program, read by itself when that program starts. A file names its program by the
  path of its executable, not DOS's 8-character name, so two programs called `START.EXE` never share or overwrite a keymap. The built-in map is r3i6nos's input mapping; a game folder's
  `r3i6nos-pad.txt` still counts under yours. Format makes the folder. Tests pass; not yet seen on the screen or run on a unit.

- **The DOS prompt and DOS programs can be typed into with the pad alone.** R3 (the right stick's press) opens an on-screen keyboard drawn over the
  picture: letters, digits and the path characters, capitals, symbols, F1 to F12, the arrows, and Esc, Tab, Ctrl, Alt, Shift, Space, Backspace and Enter;
  D-pad or right stick to move, A to type, Start for Enter. No USB keyboard needed (one still works). Tests pass for its logic; it is compiled but has not
  been seen on the screen: not yet run on a unit.

- **The pad numbers its buttons as the stock firmware does.** On the unit, r3i6nos's LÖVE sample took D-pad up for Start: the device tree we
  started from gave Select, Start, L3, R3 and Fn different codes from the stock firmware's, which moved every button number after R2. They now
  have the stock codes, so r3i6nos's apps and games built for the stock numbers work unchanged, and Pockette's own translation for them is gone.
  The menu, the Select+Start quit, Pong and the gamepad mapping games get follow. Not yet run on a unit.
- **A USB keyboard now reaches games and the DOS prompt.** The kernel saw the keyboard, but SDL, as built for the image, never looked for
  keyboards or mice. A small SDL patch finds them when a program starts and when they are plugged in later. Not yet run on a unit.
- **The second card slot is off again for now.** With it on, the kernel stopped before the menu on the unit (a dark screen); with it off the
  same kernel boots. A fix is being tested; until then a card in the second slot is not seen.
- **Seen on the unit (2026-12-09):** the memory clock runs at 528 MHz on TreeOS's loader and the Memory check passes; the data partition is
  made on the first boot and used on every boot since; Commander starts and opens pictures, music, video and archives. **Restart hangs on a
  black screen** (TreeOS's loader, a known issue there): use Power off, then on.
- A test corpus for Commander: `tools/make-commander-corpus.sh` makes 23 small original files, one of each kind it opens.
- The device report says when the second slot is described but off.
- **The second card slot works** (`docs/DATA-CARD.md`): the kernel we build from TreeOS's device tree never turned on the R36S's second microSD
  slot, so a card there was never seen. Our kernel now has it, wired as ROCKNIX's tree describes it. A card in the second slot is the
  **data card**, opened at `/roms2` at boot or as soon as it is put in; taking it out while it is open shows an error, and **Settings > Data card**
  shows both cards and their free space, ejects the data card safely, and formats it as exFAT or ext4 after saying what it erases (the boot card
  is never touched). Games on either card are in the Games list (a `D` marks the data card's), each game keeps its saves on its own card. A boot
  card without a games partition uses the data card in its place. As r3i6nos does it, except that no restart is needed for a card put in.
- **Commander** (`docs/COMMANDER.md`): r3i6nos's two-panel file manager is in the menu, built from r3i6nos's source, with the buttons of our
  kernel's pad translated. It plays music through nttplay, video through a small ffmpeg (r3i6nos's), and opens 7-Zip, RAR and other archives
  through bsdtar; its settings live on the data card when one is in.
- **DOS** in the menu: a DOS prompt with the same settings as the DOS IO Check (CPU speed, sound cards, graphics). C: is `DOS/DOSBOOT` and D: is
  `DOS/DOSDATA`, on the data card if one is in, else on the games card; `AUTOEXEC.BAT` on C: runs first; `EXIT` or Select and Start held come back.
  Typing needs a USB keyboard for now.
- None of the three has run on a unit yet.

- **Games can run at 1416 MHz** (`docs/CLOCK.md`): our kernel adds 1416 MHz at 1.35 V, the voltage the R36S's own stock kernel gave it on its
  slowest chips and the most the CPU's supply allows. It stays off unless asked: the menu, the boot and idle stay at 1296 MHz at most. A
  one-line `pockette/game-mhz.txt` on the boot drive (`1416`) sets the clock every game and the DOS IO Check run at; everything is put back
  when they end. The device report lists the clocks.
- **Clock check** in Checks and reports: the DOS check at 1296 MHz and each higher clock in turn, cooling down between them, with how many
  sound loads kept up, the lowest clock seen (throttling), the peak heat and the battery draw side by side. Each step is written to the boot
  drive as it happens, so a unit that freezes leaves where it stopped.
- **On the unit:** at 1416 MHz DOS kept up on **5 of 9** sound loads against 0 to 1 at 1296 (every UltraSound and FM load alone now keeps up),
  for 4 % more draw (2.22 W against 2.13), peaking at 67 C with no throttling, in two runs. **1512 MHz froze the unit at once, twice**, so
  it is not offered. No default above 1296 MHz yet: that waits on a longer run.
- **The memory clock, from Arch R** (`docs/MEMORY-CLOCK.md`): the DDR runs at the loader's 332 MHz for good, because mainline has no driver
  to change it. Arch R's PX30 memory controller driver now asks the firmware to move it to 528 MHz at boot, between two frames, with the
  stock DDR settings; Arch R measured copies about a third faster. The GPU's lowest voltage rises to 1.1 V with it (they share a supply).
  *Memory check* in Checks and reports says the memory clock, times a copy and tests 128 MB for errors (memtester). If the loader's firmware
  cannot switch, nothing changes. Not yet run on a unit.
- **1512 MHz is not offered:** tried at Arch R's 1.40 V as an over-volt opt-in, it froze the unit the moment it was set, as it did at 1.35 V.
  1416 MHz passed a third time. The opt-in (*Settings > CPU speed for games*, a warning and a second yes) stays for any future over-volted
  clock and shows nothing while there is none.
- **A DOS check that froze no longer has its folder reused** by the next one.
- **The Clock check tests only what has not passed yet:** a CPU speed that already finished a check on this unit, at the same memory clock,
  is not run again; the menu says which are proven and which are left, or that nothing is.
- **A data partition for what the unit keeps** (`docs/DATA-PARTITION.md`): on its first boot the graphics image makes a 2 GB ext4 partition
  in the boot card's unallocated space, never touching the other partitions and saving the partition table to the boot drive first; a file
  `pockette/no-data-partition` there stops it. Games keep Mesa's shader cache on it across restarts, and each boot's kernel log is saved
  there at shutdown. Tested against disk images with the real partitioning tool; not yet run on a unit.
- **Build fix:** a kernel patch added or changed since the last build is now applied (the build cleans the kernel); it used to be skipped.

## 0.0.10 (2026-12-08)

- **Long checks show they are alive:** the Runtime check, DOS IO Check, Graphics compare and Full report ping softly every 4 seconds and
  show a progress bar with the step, how long it has taken and about how long it takes. While a game has the sound the ping pauses (the
  image does not mix sound, so it would disturb the game) and comes back between games; AGS's 6-minute test game now runs silent so the
  ping continues through it. Heard and seen on the unit in the Runtime and DOS checks.

- **Games now run at full CPU speed:** while a game or the DOS check runs, the processor stays at its top clock (the performance governor),
  as r3i6nos's DOS figures were taken; the usual setting comes back after. On the third Runtime check DOS kept real time on none of its
  sound loads without it. **Measured on the unit (fourth Runtime check, third DOS check): no change**; schedutil already held 1296 MHz,
  and DOS still kept none of nine loads (69-96 %). Kept, as r3i6nos does; the CPU's top clock is what is left.
- **From the unit's fourth Runtime check:** AGS's OpenGL ES test game passes 2245 of 2245 under Arm's driver too; Godot's first frame
  1.9 s on Panfrost, 1.2 s on Arm's; Solarus's exit 139 happens only on Panfrost.
- **From the unit's third Runtime check:** every runtime ran on both graphics drivers, each on the driver it should. Arm's driver is no faster
  in real games and slower at the heaviest loads, so Panfrost stays the default. AGS stays on its software renderer, which is twice as fast
  as its OpenGL one with many sprites.
- **Fixes:** Godot's benchmark now reports its start time, memory and CPU (it could not read the system's process files); the launcher's
  memory and CPU figures count the whole game, not only its first process; AGS's software test runs once, not on each driver (6 minutes).
- **What Pockette takes from r3i6nos** is written down, part by part (`docs/R3I6NOS-CARRYOVER.md`): the DOS runtime is r3i6nos's,
  byte for byte, but for the pad's mainline numbers; sound is adapted to the mainline kernel.

## 0.0.9 (2026-12-08)

- **From the unit's second Runtime check:** six of seven runtimes ran their benchmark with sound on Panfrost. DOS could not save its
  results because a check for a writable folder always said yes; it now really tries. Ren'Py drew in software only (PortMaster's build
  has its graphics acceleration switched off), so it slows to a crawl with moving images: building Ren'Py ourselves is the fix, on the
  roadmap. Ren'Py's log now goes with the saves.

- **AGS has its benchmark game and its own test game:** the Runtime check now runs a benchmark game for AGS too, on its software renderer
  and on OpenGL ES, and AGS's own test game (over 2,000 checks of the engine), saying how many passed and how long it took. The benchmark
  game is built here without Windows, from text sources, the same file every time. Every runtime's benchmark file also gets the game's
  memory and CPU time from the launcher. Run on a real AGS engine in Docker (every test passes); not yet run on a unit.

- **Sound in games fixed:** every runtime stopped at its first sound in the unit's first Runtime check, because the default sound device
  could not be opened in stereo mode. It is simpler now and opens in every mode; a new test catches the old failure in Docker. Not yet heard
  on a unit.

- **The Runtime check runs on both graphics drivers:** every runtime's benchmark game on Panfrost, then on Arm's Mali driver when it is on
  the card, with the two side by side (frames a second per load, frame times, power, heat) and every figure also as a table for comparing
  and tuning. Each benchmark now says which driver really drew the game, so a game that quietly used the other driver is caught. Tested
  against stand-ins only; not yet run on a unit.

- **AGS games made with current AGS now start:** the AGS engine is built here from AGS 3.6.3.17's release source, for the R36S's processor
  and drawing with OpenGL ES. The engine taken before (the same one r3i6nos uses) refused every game made with AGS 3.6.3. Older games
  still run. Checked in Docker with AGS's own test game; not yet run on a unit.

## 0.0.8 (2026-12-08)

- **Every runtime r3i6nos ships** (`docs/RUNTIMES.md`), in the graphics image: LÖVE 11.5 and 12.0, Solarus, the AGS engine, the Godot 3
  player, Ren'Py, Pyxel and DOS, reading the same card folders as r3i6nos (`Love 11.5/`, `Love 12.0/`, `Pyxel/`, `Renpy/`, `Solarus/`, `AGS/`,
  `Godot/`, `DOS/`). LÖVE, Solarus and their LuaJIT and SDL3 are built here; AGS, Godot, Ren'Py and Pyxel are the PortMaster builds r3i6nos
  uses. The image grew past its old budget for them (now 480 MB), as decided. Not yet run on a unit.
- **Games in the menu**, and the menu is now grouped (Games, Sound, Checks and reports, Graphics). Hold Select and Start for 2 seconds to
  leave a game. The pad is mapped for games as r3i6nos maps it (A accepts, B goes back) on our kernel's button numbers.
- **Benchmark games and the Runtime check:** a small game for each runtime (AGS has none yet) that runs by itself and writes how fast it
  ran, how long it took to start, its memory and CPU, and with the launcher's help the battery draw, clocks and heat; *Runtime check* runs
  them all and sums up. r3i6nos's sample games are built in too. They ran on real engines on a computer; not yet on a unit.

- **DOS IO Check** in the menu: IO Checker for DOS tests itself (`IOCHECK /A`) through the DOS runtime on Panfrost, then on Arm's Mali
  driver, and the sound loads kept up, frames, CPU, memory, power and underruns of each go side by side in the unit's folder
  (`docs/DOS-RUNTIME.md`). IO Checker is not in the image: it goes in `DOS/IOCHECK` on the games card. Tested with a fake DOSBox.

## 0.0.7 (2026-12-07)

- **The GPU switch ran on the unit:** Arm's kernel driver binds the GPU on our kernel and the switch works both ways. **Panfrost's first
  figures:** 78.2 fps flipping to the panel, about 1,250 fps off screen, 1.3 to 2.8 W (`docs/GPU-SWITCH.md`). Arm's userspace driver does not
  start its buffer manager yet, so it has no figures.
- **Compare fixed:** kmscube stopped at once when started from the menu (its input was empty) and failed off screen (no size, no device); each
  compare now keeps every run's output and the kernel log beside its figures, names the renderer, reads the battery by type, and reports
  the image version (never written before).
- **Arm's driver draws on the unit, and the first comparison:** libmali reads its buffer heap setting as a path (found with strace, now in
  the graphics image); with `/dev/dma_heap/system` it runs. Arm's driver is about twice as fast on GPU-heavy work (a heavy shader, 4x
  multisampling), Panfrost is ahead on tiny frames, and both reach the panel's 78.2 fps (one run each; `docs/GPU-SWITCH.md`).
- **DMA-BUF heaps** (system, CMA) in our kernel, which Arm's userspace driver allocates from; on the unit they appear, but its buffer manager
  still does not start. kbase's power code was found to disable the shared logic rail without enabling it (refused by the kernel, so harmless
  so far; to fix). The build now rebuilds Arm's kernel driver whenever the kernel's config changes.

## 0.0.6 (2026-12-07)

- **GPU switch, Panfrost or Arm's Mali driver, for comparison tests** (`docs/GPU-SWITCH.md`): Panfrost is now a module, and the graphics
  image carries Arm's open-source kernel driver (`mali_kbase`, ROCKNIX's fork, pinned) and our own kernel. `pockette-gpu` switches without
  a reboot, checks Arm's driver on the card against the installer's pin first, and puts the old driver back when the new one does not
  start; the choice can be kept for every boot (`pockette/gpu.txt`), with Panfrost and an error toast when it cannot be honoured. The menu has
  *Graphics driver* and *Graphics compare* (the same five `kmscube` runs on both drivers: frames a second, watts, GPU clock, in the unit's
  folder); the DOS runtime runs on whichever is chosen; `reflash.sh --dos` puts the graphics image on a card. Tested against a fake root
  (`tests/test_gpu.sh`, dash and bash); **never run on a unit**.
- **`bash` in the graphics image:** the DOS launcher is a bash script and the image had none, so the DOS runtime could not start there.

## 0.0.5 (2026-12-07)

- **Pad test (Pong)** in the menu: a small Pong on the framebuffer whose pad diagram lights every control while held and keeps
  it lit once seen, and a performance log a second (frame time, late frames, press-to-framebuffer latency, CPU, clock, temperature,
  battery draw) in the unit's folder (`docs/PONG.md`). Tested in the build container with recorded input; not yet run on a unit.
- **Fingerprint and tester sheet:** the report records what tells R36S models apart (panel ID, PMIC, GPIO, pad, battery, a model
  hash) after checking the board is a genuine RK3326; the menu refuses the loud sound labs on a suspected clone; `docs/TESTERS.md`
  for anyone given a test card. Not yet run on a unit.
- **Units:** each R36S gets an ID from its SoC's factory OTP (hashed), and its own results folder on the card with an index, so one
  card can carry results from many units (`docs/UNITS.md`). On the unit: the OTP ID reads and the unit's folder is made.
- **Our own kernel booted on the unit** (stage 2a): panel, pad and speaker work, menu 2.69 s after the kernel starts, about 1.19 W idle.
- **Cues fixed:** they failed to play on the unit (mono files through the default device); now stereo and played straight to the card.
- **Cues** raised to 0.35 of full scale (error 0.40) and moved to 880 Hz and above, from what the R36S audio notes say is audible on
  the small speaker; `tests/test_cues.py` checks them offline. Not yet heard on a unit.
- **The separate sound session is retired:** the audio notes already answer it; four short checks moved into the stage 2a boot.
- `docs/R36S-AUDIO.md` refreshed: earphones play both channels on the HP route.

## 0.0.4 (2026-12-07)

- **Stage 2a, our own kernel:** Linux 6.12.121 from kernel.org (pinned by SHA-256) with TreeOS's R36S patches, device tree and
  panel driver, and our patch describing the speaker on the headphone output; built (41 MB `Image`, 11 MB root); booted by TreeOS's loader for now
  (`image/reflash.sh --stage2`, `--restore-kernel` to go back). Not yet run on a unit.
- **Stage 2b's loader, built only:** U-Boot 2026.01 (`odroid-go2`) with Rockchip's DDR v2.12 and BL31 v1.37, pinned; never written to a card.
- **Installer:** the screen and board name step; after the write, the board file (`docs/BOARD-FILE.md`), Arm's driver when chosen
  and a setup log are written to the card's BOOT drive and read back; Finish retries that step; quitting mid-write asks first.
  Never run on a real card.
- **Releases:** `image/release.sh` makes a signed release folder with the GPL source and `SOURCE-OFFER.txt`, and publishes a
  pre-release only when asked.
- **Bare bones, enforced:** a package allow-list and size budgets (`docs/PACKAGES.md`), checked by every build.
- **Docs:** the panel licence assessment (`docs/PANELS.md`), the public-readiness audit, the next unit session
  (`docs/UNIT-SESSION.md`), and the finding that no R36S tree has an amplifier switch.

## 0.0.3 (2026-12-07)

- The DOS runtime image (DOSBox Staging with r3i6nos's patches, Mesa Panfrost, SDL2 on KMS) builds; not run on a unit.
- The Pockette Installer scaffold (Tauri), the pinned download of Arm's Mali driver, the signed-release fetch and the macOS release
  script; the card flow (choose, check, confirm, write with read-back, eject). Never run on a real card.

## 0.0.2 (2026-12-07)

- The text menu with the hot-plug toast, the device report and the sound tools. **On the unit:** the speaker plays on the headphone
  route; it plays the left channel only; the jack cuts it in hardware.

## 0.0.1 (2026-12-06)

- The repository, the plan and the spike tools. **On the unit:** TreeOS and ROCKNIX measured; the stage 1 image boots to its
  first-run script in 2.9 s and idles about 30 percent below TreeOS.
