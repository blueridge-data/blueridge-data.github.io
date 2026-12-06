---
title: Device-memory alignment on AArch64
summary: >-
  Why an aligned 24-byte struct crashes memcpy with SIGBUS when it lives in
  Device memory on a Cortex-A53, and two copy routines that can't fault: a
  volatile C loop and a hand-written AArch64 routine with paired loads.
order: 10
updated: 2026-12
status: Experiment
hardware: [Raspberry Pi 3 Model B+]
tags: [C, AArch64 assembly, Device tree, /dev/mem]
repo: https://github.com/blueridge-data/alignment
---

## Overview

This experiment asks when a logically valid data structure becomes
incompatible with the processor or memory system reading it. The structure
here is an ordinary 24-byte C struct at an aligned address, copied with a
plain `memcpy`, and the program dies with `SIGBUS`.

It started with a `SIGBUS` on an RFSoM with a Cortex-A53 reading shared
memory. The same crash reproduces on a Raspberry Pi 3 Model B+, which has the
same CPU core. A device-tree overlay reserves 1 MiB of RAM at `0x30000000`
and hides it from the kernel; the test programs map it through `/dev/mem`,
fill it, and copy a packet out of it three ways: the `memcpy` that crashes,
and two copy routines that can't.

## Normal and Device memory

ARMv8 gives every mapping a memory type, and the type sets the rules for
alignment:

- **Normal memory** is ordinary cached RAM. Unaligned loads are allowed; the
  hardware splits and merges them as needed.
- **Device memory** is for registers and other memory where the CPU must not
  cache, merge or speculate. Every access must be aligned to the size of the
  element it reads. Anything else is an alignment fault, which Linux delivers
  to the program as `SIGBUS`.

The reserved region is marked `no-map`, so the kernel has no normal mapping
for it, and `/dev/mem` maps it as Device memory. The same is true of many
shared buffers between a CPU and an FPGA or another processor, which is
where this tends to show up.

## Why memcpy crashes

The packet is 24 bytes with 8-byte alignment:

```c
struct packet {
    uint32_t header;      /* offset  0 */
    uint16_t type;        /* offset  4 */
    uint16_t length;      /* offset  6 */
    uint64_t timestamp;   /* offset  8 */
    uint32_t payload;     /* offset 16 */
    uint32_t checksum;    /* offset 20 */
};                        /* size 24, alignment 8 */
```

It sits at the start of the region, so every field is aligned. Under gdb,
the fault is inside glibc's `memcpy`:

```text
Program received signal SIGBUS, Bus error.
=> ldur  q1, [x4, #-16]
```

For copies of 16 to 32 bytes, glibc's AArch64 `memcpy` uses two overlapping
16-byte SIMD loads: one at the start of the source and one ending at its last
byte. For 24 bytes the second one starts at `base + 8`. It is a single
16-byte element at an address that is only 8-byte aligned, which normal
memory accepts and Device memory does not.

<figure>
<div class="diagram">
<svg viewBox="0 0 660 250" role="img" aria-labelledby="al-title">
  <title id="al-title">A 24-byte packet at the start of the region. glibc memcpy reads it with a 16-byte load at offset 0, which is fine, and a 16-byte load at offset 8, which is not 16-byte aligned and faults. dev_copy reads it with a paired load of two 8-byte halves at offset 0 and an 8-byte load at offset 16, all aligned.</title>
  <style>
    .fld  { fill: var(--surface-2); stroke: var(--border); stroke-width: 1.5; }
    .ok   { fill: var(--accent-soft); stroke: var(--accent); stroke-width: 1.5; }
    .bad  { fill: var(--f-flags); stroke: var(--marker); stroke-width: 2; }
    .half { stroke: var(--accent); stroke-width: 1; stroke-dasharray: 3 3; }
    .grid { stroke: var(--faint); stroke-width: 1; stroke-dasharray: 4 4; }
    .t { font-size: 12px; }
    .h { font-size: 12px; font-weight: 600; }
    .s { font-size: 11px; }
    .warn { fill: var(--marker); }
  </style>

  <!-- 16-byte boundaries (x = 40 + 18 * byte) -->
  <line class="grid" x1="40"  y1="24" x2="40"  y2="236"/>
  <line class="grid" x1="328" y1="24" x2="328" y2="236"/>
  <line class="grid" x1="616" y1="24" x2="616" y2="236"/>

  <!-- packet fields -->
  <text class="h" x="40" y="18">struct packet at 0x30000000</text>
  <rect class="fld" x="40"  y="28" width="72"  height="30"/>
  <text class="s" x="76"  y="47" text-anchor="middle">header</text>
  <rect class="fld" x="112" y="28" width="36"  height="30"/>
  <text class="s" x="130" y="47" text-anchor="middle">type</text>
  <rect class="fld" x="148" y="28" width="36"  height="30"/>
  <text class="s" x="166" y="47" text-anchor="middle">len</text>
  <rect class="fld" x="184" y="28" width="144" height="30"/>
  <text class="s" x="256" y="47" text-anchor="middle">timestamp</text>
  <rect class="fld" x="328" y="28" width="72"  height="30"/>
  <text class="s" x="364" y="47" text-anchor="middle">payload</text>
  <rect class="fld" x="400" y="28" width="72"  height="30"/>
  <text class="s" x="436" y="47" text-anchor="middle">checksum</text>

  <!-- byte offsets -->
  <text class="s muted" x="40"  y="74" text-anchor="middle">0</text>
  <text class="s muted" x="184" y="74" text-anchor="middle">8</text>
  <text class="s muted" x="328" y="74" text-anchor="middle">16</text>
  <text class="s muted" x="472" y="74" text-anchor="middle">24</text>
  <text class="s muted" x="616" y="74" text-anchor="middle">32</text>

  <!-- glibc memcpy -->
  <text class="h" x="40" y="100">glibc memcpy</text>
  <rect class="ok" x="40" y="108" width="288" height="26" rx="4"/>
  <text class="s" x="184" y="125" text-anchor="middle">LDR Q   16 bytes at +0</text>
  <rect class="bad" x="184" y="140" width="288" height="26" rx="4"/>
  <text class="s" x="328" y="157" text-anchor="middle">LDUR Q   16 bytes at +8</text>
  <text class="s warn" x="482" y="157">not 16-aligned: SIGBUS</text>

  <!-- dev_copy -->
  <text class="h" x="40" y="194">dev_copy</text>
  <rect class="ok" x="40" y="202" width="288" height="26" rx="4"/>
  <line class="half" x1="184" y1="202" x2="184" y2="228"/>
  <text class="s" x="112" y="219" text-anchor="middle">LDP X  8 at +0</text>
  <text class="s" x="256" y="219" text-anchor="middle">8 at +8</text>
  <rect class="ok" x="328" y="202" width="144" height="26" rx="4"/>
  <text class="s" x="400" y="219" text-anchor="middle">LDR X  8 at +16</text>
</svg>
</div>
<figcaption>The same 24 bytes read two ways. Dashed vertical lines are 16-byte boundaries. A paired load is two separate 8-byte elements, so each half only needs 8-byte alignment.</figcaption>
</figure>

Two things make this crash hard to pin down:

- **It depends on the build.** From `-O1` up, GCC replaces a small
  fixed-size `memcpy` with its own aligned 8-byte loads, and the program
  works. Only a call into glibc crashes, so a debug build fails where a
  release build doesn't. The base case in the repository is built with
  `-fno-builtin-memcpy` so that it crashes at every level.
- **It depends on the C library.** Which loads `memcpy` uses is an
  implementation detail and can change with the glibc version.

## Fix 1: a volatile loop

The first fix reads the source one `volatile uint32_t` at a time:

```c
static int copy_from_device(void *dst, const volatile void *src, size_t n)
{
    if (((uintptr_t)src & 3) || (n & 3))
        return -1;

    const volatile uint32_t *s = (const volatile uint32_t *)src;
    uint8_t *d = (uint8_t *)dst;

    for (size_t i = 0; i < n / 4; i++) {
        uint32_t w = s[i];               /* one aligned 32-bit device load */
        memcpy(d + i * 4, &w, 4);        /* store to normal memory */
    }
    return 0;
}
```

The compiler may not merge, widen or vectorize `volatile` accesses, or turn
the loop back into a `memcpy` call, so each read stays one aligned 32-bit
load at every optimization level. The `-O3` disassembly confirms it. The
`memcpy` inside the loop is safe because both sides of it are normal memory.

It is simple and portable, but needs a 4-byte-aligned source, and it makes
six reads for a 24-byte packet.

## Fix 2: an assembly copy

The second fix is a copy routine written in AArch64 assembly, so neither the
compiler nor the C library chooses the instructions. Every load is aligned to
its own element size, and it works for any source alignment and length:

1. **Head:** a 1-, 2- and 4-byte load, as needed, to reach 8-byte alignment.
2. **Bulk:** for long copies, `ldp q0, q1` reads 32 bytes as two 16-byte
   elements once the source is 16-byte aligned.
3. **Body:** `ldp x3, x4` reads 16 bytes as two 8-byte elements, then one
   8-byte load if 8 to 15 bytes remain.
4. **Tail:** a 4-, 2- and 1-byte load, as needed.

The paired loads are what make it fast. The core of the routine:

```text
.Lq:                            // src is 16-aligned
    cmp     x2, #32
    b.lo    .Lx
    ldp     q0, q1, [x1], #32   // two 16-byte elements
    stp     q0, q1, [x0], #32
    sub     x2, x2, #32
    b       .Lq

.Lx:                            // src is 8-aligned
    cmp     x2, #16
    b.lo    3f
    ldp     x3, x4, [x1], #16   // two 8-byte elements
    stp     x3, x4, [x0], #16
    sub     x2, x2, #16
    b       .Lx
```

Getting from 8-byte to 16-byte alignment costs one 8-byte load. The routine
only does that when at least 40 bytes are left, so the extra load is always
followed by a full 32-byte read and the 32-byte path never makes a copy
slower than the 16-byte path would.

Paired loads assume the source doesn't change during the copy. The two halves
of an `ldp` are not one atomic access, and the order they are read in is not
fixed. That holds for a shared data buffer, but not for hardware registers
where reading has side effects, such as FIFOs or clear-on-read status bits.

## Results

On the Pi, each read from this region costs roughly 110 ns no matter how wide
it is, so speed is mostly the number of reads:

| Version | 24-byte packet | 1 MiB copy |
|---|---|---|
| `memcpy` | `SIGBUS` | `SIGBUS` |
| Fix 1: 32-bit loop | 652 ns (6 reads) | 37 MB/s |
| Fix 2: `dev_copy` | 226 ns (2 reads) | 245 MB/s |

The paired loads appear to cost about the same as a single read. An earlier
version that used only 8-byte loads copied 1 MiB at 73 MB/s; 16-byte paired
loads raised that to 137 MB/s, and adding the 32-byte path to 245 MB/s.

One more effect showed up while measuring. A 32-byte read that crosses a
32-byte boundary takes about 169 ns instead of 117 ns, so large copies that
don't start on a 32-byte boundary take about a third longer: 328 µs instead
of 245 µs for 64 KiB.

Each program also checks its routine against the expected bytes. `dev_copy`
is tested at every source offset from 0 to 15 with every length from 0 to
160, including that nothing is written past the end of the destination. Both
fixes pass at `-O0`, `-O1`, `-O2`, `-O3` and `-Os`, and the `memcpy` version
crashes at all of them.

## Running it

The repository has the overlay source, the three programs and a Makefile.
On an AArch64 board with the overlay installed:

```sh
make                # build all three programs
make run-memcpy     # base case: ends in "Bus error"
make run-loop       # fix 1
make run-asm        # fix 2
```

The README covers installing the overlay and the `/dev/mem` requirements.
Each program fills every 32-bit word of the region with its own byte offset,
so a correct copy of the first packet prints:

```text
pkt: header=0x00000000 type=0x0004 length=0x0000 timestamp=0x0000000c00000008 payload=0x00000010 checksum=0x00000014
```

## What I'd change

- **Measure on the RFSoM.** The timings above are the Pi's memory bus. The
  real target has a different interconnect, and the relative cost of 8-, 16-
  and 32-byte reads there may not match.
- **Align the 32-byte path to 32 bytes.** One extra 16-byte read before the
  loop would avoid the boundary-crossing penalty on the Pi. Whether it helps
  elsewhere depends on the bus.
- **Add a write routine.** Both fixes only read from Device memory. Writing a
  packet back has the same alignment rule and needs a matching `dev_write`.
- **Keep the benchmark.** The timing programs were scratch code and aren't in
  the repository, so the numbers above can't be reproduced from it yet.
