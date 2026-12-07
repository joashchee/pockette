# The GPU switch: Panfrost or Arm's Mali driver (written 2026-12-07)

**Status: built in the graphics image (2026-12-07: `mali_kbase` builds against 6.12.121, vermagic `6.12.121-pockette`; Panfrost a module) and
tested against a fake root (`tests/test_gpu.sh`, dash and bash). `mali_kbase` and libmali have never run on an R36S
under Pockette's kernel; Panfrost as a module has not either.** It exists so both drivers can be measured on the same unit, the same image
and the same programs before either is called the default (`ROADMAP.md`, section 5).

## What switches

| | Panfrost (default) | Arm's Mali driver |
|---|---|---|
| Kernel | `panfrost.ko` (mainline 6.12, built as a module since 2026-12-07) | `mali_kbase.ko`: ROCKNIX's fork of Arm's r54p2-02eac0, commit `39da994b` (`docs/PINS.md`), our package `mali-kbase-pockette`, in `lib/modules/<kernel>/updates/` |
| Device | `/dev/dri/renderD128` (the display stays `card0`) | `/dev/mali0` |
| Userspace | Mesa (in the image) | `libmali-bifrost-g31-g29p1.so` on the card's BOOT drive, `pockette/libmali/`, written there by the installer's Faster graphics step with Arm's licence; **never in the image** |
| How a program finds it | Mesa's `libEGL`, `libGLESv2`, `libgbm` in `/usr/lib` | `LD_LIBRARY_PATH=/run/pockette/gpu/lib`, a folder of links to the driver on BOOT under every GL name (`libEGL.so.1`, `libGLESv2.so.2`, `libGLESv1_CM.so.1`, `libgbm.so.1`, `libmali.so.1`) |

Both kernel drivers bind the same GPU node (`arm,mali-bifrost` in the PX30 device tree), so exactly one is loaded. Neither loads at boot in an
image with no GL library (stage 1 and 2): the menu and the console draw through the display driver, not the GPU. The graphics image
(`--config dos`) loads one at boot, in the background (`S07gpu`), so the menu is not held up by the driver check.

Read from the files, not seen on a unit: the driver needs only `libdrm`, `libstdc++`, `libgcc_s` and glibc (no X11 or Wayland library), and
the image's C library is glibc, so it can load; kbase accepts the lower-case interrupt names (`job`, `mmu`, `gpu`) of the mainline node; its
Kbuild needs `PM_DEVFREQ`, `DEVFREQ_THERMAL`, `DEVFREQ_GOV_SIMPLE_ONDEMAND`, `DMA_SHARED_BUFFER` and `FW_LOADER`, all already on in our config.

## Using it

- **Menu:** *Graphics driver* shows what runs, what the card asks for at boot and whether Arm's driver is on the card and checked; A switches
  to the other one, now and at every boot. *Graphics compare* runs the comparison below.
- **Shell** (SSH switch): `pockette-gpu status`, `pockette-gpu use mali|panfrost [--save]`, `pockette-gpu run PROGRAM`, `eval "$(pockette-gpu env)"`.
- **At boot:** `pockette/gpu.txt` on BOOT (`format: 1`, `driver: mali` or `panfrost`, `written`, `by`; written through a `.tmp` that is read back and
  renamed). No file means Panfrost.
- **The DOS runtime** (`pockette-run-dos`) takes the driver that runs and says which in its log. **But** the graphics image has no `bash`,
  which the launcher needs, so it cannot start there yet (`ROADMAP.md`, section 5).

A switch happens without a reboot, as long as no program has the GPU open: the old module is unloaded (refused while in use, and then
nothing changes), the new one is loaded, and its device must appear within three seconds, or it is unloaded and the old one comes back.

## The checks on Arm's driver

The image carries the installer's pin (size 59,818,232 bytes, SHA-256 `9a931238...3b83`, `installer/fetch/src/libmali.rs`; the test fails
when the two differ). Before Arm's driver is used, `pockette/libmali/SOURCE.txt` must exist (the installer writes it last), the size must match
and the hash is read once a boot (60 MB: about a second on the A35, untested). Anything else is refused with a sentence that says what to do.
If the card asks for Arm's driver at boot and it cannot run, Panfrost runs instead and the menu shows an error toast that stays until a key
is pressed (through the hot-plug daemon's queue); the reason is also in `pockette-gpu status` and the device report's `gpu` section.

## The comparison

`pockette-gpu compare` (the menu's *Graphics compare*) runs the same five `kmscube` runs on Panfrost, then on Arm's driver when it is on the
card and checked, then puts back the driver that ran before. Figures go to `gpu-compare-N.txt` in the unit's folder on BOOT:

| Run | `kmscube` | What it shows |
|---|---|---|
| `screen` | 300 frames, page flips to the panel | the picture works; held to the panel's rate (77.378 Hz stated) |
| `smooth` | `-O`, 3000 frames | off screen, as fast as the GPU goes: per-frame driver overhead |
| `textured` | `-O -M rgba`, 2000 frames | texturing |
| `msaa4` | `-O -s 4`, 1000 frames | 4x multisampling |
| `shader` | `-O -S plasma.glsl`, 200 frames | a fragment-heavy shader (ours, `/usr/share/pockette/gpu/plasma.glsl`): the shader core |

Each line has frames a second, the battery's mean draw in watts (meaningful only with the charger out), the mean GPU clock from devfreq and
the CPU's busy share; the summary puts Arm's driver against Panfrost in percent. `--quick` runs a tenth of the frames. Each run is stopped
after two minutes. kmscube is the load because glmark2 needs udev, which the image does not have.

What it does not measure: real programs. Run the same DOS program under each driver (`pockette-run-dos`) and compare the IO Checker's figures
and the battery draw (`docs/DOS-RUNTIME.md`); LÖVE and the ports follow when they come over.

## On the unit: what to look at first

1. `reflash.sh /dev/diskN --dos` (the graphics image with its own kernel), the installer's Faster graphics step (or the driver and its licence
   copied by hand to `pockette/libmali/` with a `SOURCE.txt`), boot, *Device report*: is Panfrost bound (`gpu device`)?
2. *Graphics driver*, switch to mali: does `/dev/mali0` appear? The kernel log has kbase's probe lines (`mali ff400000.gpu: ...`): GPU ID
   `0x7093` (G31), the clock and regulator found, any devfreq or power-domain error.
3. *Graphics compare*: do all ten runs finish, and do both screen runs show a cube? A run with `FAIL` and `exit 127` or a missing symbol means
   kmscube could not use libmali's GBM (`gbm_bo_get_modifier` and friends): try the driver's `-gbm` build or Rockchip's `hook/` (GPL-2.0+,
   `docs/PINS.md`) as the next step.
4. Switch back to Panfrost and run the compare again: a switch that does not survive a round trip is a bug to report with the kernel log.

## Licences

`mali_kbase`: GPL-2.0 WITH Linux-syscall-note, downloaded at build time, its licence in `legal-info`. Arm's userspace driver: Arm's EULA
LES-PRE-20769, on the user's card only, written by the installer with the licence beside it. kmscube: MIT, Buildroot's package. The script,
the shader and the tests are Pockette's (MIT).
