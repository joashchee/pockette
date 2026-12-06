# Pockette

ansiapps' own optimised CFW for the **R36S** handheld (RK3326): pocket computing on a handheld console. Built from the
ground up for the original R36S hardware, tuned for speed, and installed **without the original stock card** by its own
installer. Private repository. **Nothing is built yet**; the plan and the blockers are in `docs/PLAN.md`, the order of
work in `ROADMAP.md`.

It is separate from **r3i6nos** (`../r3i6nos`), which is installed from an original card by `../r3i6nos-installer`.

## Performance

Required before any release (the R36S performance rule): a section saying, for each of real-time priority, more cores,
the CPU's own instructions (`-mcpu=cortex-a35`, never `-march=native`), the GPU, the video decoder and 2D engine, the
runtime, memory, storage and power: *used*, *not used* (why) or *to try*, with the figures that decided it. Not written
yet: nothing has been measured. The programme is in `docs/PLAN.md`.

## Status of what has run

Nothing has run on a real R36S.
