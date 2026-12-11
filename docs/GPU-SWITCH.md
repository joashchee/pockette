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
- **The DOS runtime** (`pockette-run-dos`) takes the driver that runs and says which in its log. (The launcher is a bash script; the
  graphics image has carried `bash` since 2026-12-07.)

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

What it does not measure: real programs. Those are measured on both drivers by the *DOS IO Check* (the IO Checker under each driver,
`docs/DOS-RUNTIME.md`) and the *Runtime check* (every runtime's benchmark game under Panfrost, then Arm's driver, side by side, each run saying
which driver really drew: `gpu_used`, `docs/RUNTIMES.md`). Ports follow when they come over.

## First unit runs (2026-12-07, unit `u-a1a10604`, graphics image 0.0.6, on battery, backlight 105)

**Works:** Arm's driver on BOOT passes its checks; `mali_kbase` binds the GPU on our 6.12.121 kernel (`GPU identified as 0x3 arch 7.0.9 r0p0`,
`Probed as mali0`), at boot from `gpu.txt` and live from the menu, and Panfrost comes back after it (the round trip works).

**Panfrost, `pockette-gpu compare`** (two runs; renderer `Mali-G31 MC1 (Panfrost)`, OpenGL ES 3.1 Mesa 26.0.1):

| Run | fps | Battery draw | GPU clock (mean) | CPU busy |
|---|---|---|---|---|
| `screen` (page flips) | 78.2 (the panel's rate) | 1.29 to 1.42 W | 200 MHz | 14 % |
| `smooth` | 1242 to 1293 | 1.45 to 1.63 W | 387 MHz | 33 % |
| `textured` | 564 to 582 | 1.45 to 1.94 W | 410 to 435 MHz | 32 % |
| `msaa4` | 141 to 142 | 2.50 to 2.81 W | 470 MHz | 35 % |
| `shader` (24-round plasma) | 7.3 | 1.88 W | 470 MHz | 4 % |

The panel flips at 78.2 Hz (77.378 Hz is the stated figure). The idle draw on this unit is about 1.26 W.

**Arm's driver: no figures yet.** Every run stops with kmscube's `failed to initialize GBM` and no other output: libmali's `gbm_create_device`
returns nothing. Leading cause: libmali g29p1 allocates its buffers from the kernel's DMA-BUF heaps (`/dev/dma_heap/...`; its strings name
`system-uncached` and `MALI_WSIALLOC_MEMORY_HEAP_NAME`), and our config had `CONFIG_DMABUF_HEAPS` off. ROCKNIX's RK3326 config has the system and
CMA heaps on, and ROCKNIX links Rockchip's `libmali-hook` into every Mali library (it wraps surface and buffer creation, not device creation).

**Third run, with DMA-BUF heaps** (compare 5, kernel with `DMABUF_HEAPS`, system and CMA): `/dev/dma_heap/` has `system` and `reserved`
(no `system-uncached`, Rockchip's own heap), libmali was pointed at `system` (`MALI_WSIALLOC_MEMORY_HEAP_NAME`), and **GBM still fails** the
same way, with nothing in the kernel log at that moment: libmali gives up before it asks kbase for anything kbase would complain about.
The heaps stay (libmali names them, ROCKNIX has them, no cost). Panfrost's figures repeat (msaa4 153 fps this time). Next: see where libmali
stops (strace or `LD_DEBUG`), then Rockchip's `libmali-hook` as ROCKNIX links it.

**Fourth run: Arm's driver draws** (compare 7, 2026-12-07). strace of a failing start showed libmali opening `system` in the current folder:
`MALI_WSIALLOC_MEMORY_HEAP_NAME` is a **path**. With `/dev/dma_heap/system` every run finishes. libmali also tries `/dev/dma_heap/protected`
(absent on mainline) and goes on without it. Renderer `Mali-G31`, OpenGL ES 3.2 (`g29p1-12eac0`), against Panfrost's 3.1.

| Run | Panfrost fps | Arm's driver fps | Arm against Panfrost | Draw (P / A) | GPU clock (P / A) |
|---|---|---|---|---|---|
| `screen` | 78.2 | 78.2 | the same (both held to the panel) | 1.29 / 1.67 W | 200 / 200 MHz |
| `smooth` | 1245 | 348 | -72 % | 1.45 / 1.42 W | 387 / 200 MHz |
| `textured` | 537 | 269 | -50 % | 1.45 / 1.56 W | 410 / 445 MHz |
| `msaa4` | 153 | 341 | +123 % | 2.88 / 2.02 W | 480 / 270 MHz |
| `shader` | 7.3 | 14.7 | +101 % | 1.96 / 1.91 W | 470 / 460 MHz |

**How to read it (one run each; not a verdict):** where the GPU does the work, Arm's driver is about twice as fast: its shader compiler
(the plasma) and its multisampling (msaa4, at a lower clock and 0.9 W less). Where each frame is tiny and the CPU waits for it
(`smooth`, `textured`: thousands of frames with `glFinish` after each), Panfrost is ahead, and kbase left the GPU at 200 MHz for `smooth`
(its devfreq has no power model, so it ramps differently). On the panel both reach 78.2 fps, with Arm's driver drawing about 0.4 W more.
Real programs (the DOS runtime, LÖVE, ports) decide which is the default; these say where each one wins.

**kbase's power warning, read in full:** `unbalanced disables for vdd_logic` from kbase's `disable_gpu_power_control` at runtime suspend, and
a `_regulator_put` warning at unload. The GPU's supply on this board is `vdd_logic`, which also feeds the SoC's logic: kbase disables it
without a matching enable (its unchecked `regulator_enable`), and the regulator core refuses the extra disable, so nothing is switched
off. A bug in kbase's devicetree power code to fix before Arm's driver is offered to anyone.

**Fixed in our package (2026-12-11, `package/mali-kbase-pockette/0001-devicetree-balance-gpu-power.patch`, GPL-2.0), not yet run on a unit:**
runtime PM starts the GPU as "active" without having called the resume code, so the first suspend disabled a supply nothing had enabled, and
unloading while resumed left an enable behind. The driver now enables at init, disables at unload, and never does either twice. To check:
neither warning in `dmesg` after a game, a minute idle, and a switch back to Panfrost.

**Also seen:** a kernel warning with a trace through kbase's `disable_gpu_power_control` when the GPU suspends and again at unload (its first
line was not kept; `kernel.txt` now keeps the whole log), likely the unchecked `regulator_enable` the build warned about; kbase finds no
`power_model` node and uses its defaults; and one Panfrost `JOB_BUS_FAULT` page fault (AS0, VA `0x0A001200`) during a compare that still
finished all its runs. Earlier compares (1 and 2) failed for causes now fixed: kmscube quit on a readable standard input, and off screen it
needs `-v` and a device.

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
