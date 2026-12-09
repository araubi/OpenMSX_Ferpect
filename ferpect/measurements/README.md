# Measurements on real hardware

Photos, screenshots and raw data of the tests behind the changes proposed to
openMSX. The test sources and the tables with the results are in
`doc/internal/<topic>/` of each pull request; the images are kept here so
that the openMSX repository does not have to carry them.

| Directory | Topic |
|-----------|-------|
| `r800-timing` | R800: DRAM mode, external slots, refresh, interrupt entry (FS-A1ST, FS-A1GT) |
| `v9990-overscan-hirq` | V9990: line interrupt in overscan (GFX9000) |
| `v9990-vram-wait` | V9990: wait on VRAM data port accesses (GFX9000) |
| `vdp-status-race-msx1` | MSX1 VDPs: lost F flag (HX-21, HX-10D, HB-20P) |
| `tms99x8-too-fast-writes` | TMS9928A: too fast VRAM writes (HX-21) |
| `t6950-vram-timing` | T6950: VRAM access slots, raw data of VRAMMD6B (HB-20P) |
