---
title: WWVB time receiver for Raspberry Pi
summary: >-
  A Linux kernel driver that decodes the 60 kHz WWVB time signal from a GPIO,
  turns it into a trusted UTC reference and a PPS source, and feeds it to
  chrony to discipline the system clock.
order: 1
updated: 2026-11
status: Working against a synthetic test signal
hardware: [Raspberry Pi 3 Model B+, nRF7002 DK (test generator)]
tags: [C, Linux kernel, Device tree, PPS, chrony, Zephyr]
repo: https://github.com/blueridge-data/wwvb
---

## Overview

[WWVB](https://www.nist.gov/pml/time-and-frequency-division/time-distribution/radio-station-wwvb)
is NIST's 60 kHz time station near Fort Collins, Colorado. It is what keeps
"atomic" wall clocks in North America on time. Once per second it lowers its
carrier power, and the length of that dip encodes one symbol. Sixty symbols
make up a one-minute frame that carries the time and date.

This project makes a Raspberry Pi into a WWVB-disciplined clock:

- A **kernel module** (`wwvb.ko`) timestamps every edge of the receiver's
  digital output on a GPIO interrupt. It decodes symbols and frames and
  decides when the decoded time can be trusted.
- When the time is trusted, the module publishes a **PPS (pulse-per-second)
  source** at `/dev/pps0`, plus a set of **sysfs attributes** describing
  everything it knows.
- A small **userspace daemon** (`wwvbd`) reads the decoded time and hands
  it to **chrony**. chrony uses it to number the seconds and uses the PPS
  edges for precision.
- An **nRF7002 DK running Zephyr** generates a synthetic WWVB signal, so the
  whole chain can be tested on the bench without waiting for good radio
  reception. It is a separate project:
  [WWVB test signal generator]({{ '/projects/wwvb-generator/' | relative_url }}).

<figure>
<div class="diagram">
<svg viewBox="0 0 720 530" role="img" aria-labelledby="arch-title">
  <title id="arch-title">System architecture: signal source to GPIO, through the four stages of the kernel module, out to sysfs and PPS, then wwvbd and chrony.</title>
  <defs>
    <marker id="arr" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse">
      <path d="M0 0 L10 5 L0 10 z" style="fill: var(--muted)"/>
    </marker>
  </defs>
  <style>
    .box { fill: var(--surface-2); stroke: var(--border); stroke-width: 1.5; }
    .box-accent { fill: var(--accent-soft); stroke: var(--accent); stroke-width: 1.5; }
    .wire { stroke: var(--muted); stroke-width: 1.5; fill: none; }
    .t { font-size: 13px; font-weight: 500; }
    .s { font-size: 11px; }
  </style>

  <!-- sources -->
  <rect class="box" x="40" y="20" width="280" height="56" rx="8"/>
  <text class="t" x="180" y="44" text-anchor="middle">WWVB receiver module</text>
  <text class="s muted" x="180" y="62" text-anchor="middle">60 kHz radio &rarr; digital pulses</text>
  <rect class="box" x="400" y="20" width="280" height="56" rx="8"/>
  <text class="t" x="540" y="44" text-anchor="middle">nRF7002 DK generator</text>
  <text class="s muted" x="540" y="62" text-anchor="middle">synthetic test signal (Zephyr)</text>
  <path class="wire" d="M180 76 L340 110"/>
  <path class="wire" d="M540 76 L380 110"/>
  <text class="t" x="360" y="128" text-anchor="middle">GPIO17 &middot; edge interrupt</text>
  <path class="wire" d="M360 136 V160 H111 V183" marker-end="url(#arr)"/>

  <!-- kernel container -->
  <rect x="20" y="146" width="680" height="200" rx="10" style="fill: none; stroke: var(--border); stroke-width: 1.5; stroke-dasharray: 5 4"/>
  <text class="s muted" x="366" y="336" text-anchor="middle">wwvb.ko &mdash; kernel space</text>

  <rect class="box" x="36" y="185" width="150" height="70" rx="8"/>
  <text class="t" x="111" y="214" text-anchor="middle">wwvb_signal</text>
  <text class="s muted" x="111" y="234" text-anchor="middle">edges &rarr; widths</text>
  <rect class="box" x="206" y="185" width="150" height="70" rx="8"/>
  <text class="t" x="281" y="214" text-anchor="middle">wwvb_symbol</text>
  <text class="s muted" x="281" y="234" text-anchor="middle">width &rarr; 0 / 1 / M</text>
  <rect class="box" x="376" y="185" width="150" height="70" rx="8"/>
  <text class="t" x="451" y="214" text-anchor="middle">wwvb_frame</text>
  <text class="s muted" x="451" y="234" text-anchor="middle">60-symbol sync</text>
  <rect class="box" x="546" y="185" width="150" height="70" rx="8"/>
  <text class="t" x="621" y="214" text-anchor="middle">wwvb_time</text>
  <text class="s muted" x="621" y="234" text-anchor="middle">UTC + trust</text>
  <path class="wire" d="M186 220 H204" marker-end="url(#arr)"/>
  <path class="wire" d="M356 220 H374" marker-end="url(#arr)"/>
  <path class="wire" d="M526 220 H544" marker-end="url(#arr)"/>

  <rect class="box-accent" x="36" y="275" width="150" height="46" rx="8"/>
  <text class="t" x="111" y="303" text-anchor="middle">/dev/pps0</text>
  <rect class="box-accent" x="546" y="275" width="150" height="46" rx="8"/>
  <text class="t" x="621" y="303" text-anchor="middle">sysfs attributes</text>
  <path class="wire" d="M111 255 V273" marker-end="url(#arr)"/>
  <path class="wire" d="M621 255 V273" marker-end="url(#arr)"/>

  <!-- userspace -->
  <rect class="box" x="546" y="382" width="150" height="50" rx="8"/>
  <text class="t" x="621" y="403" text-anchor="middle">wwvbd</text>
  <text class="s muted" x="621" y="421" text-anchor="middle">reads estimated_time</text>
  <path class="wire" d="M621 321 V380" marker-end="url(#arr)"/>

  <rect class="box-accent" x="200" y="456" width="320" height="56" rx="8"/>
  <text class="t" x="360" y="480" text-anchor="middle">chronyd &rarr; system clock</text>
  <text class="s muted" x="360" y="498" text-anchor="middle">PPS refclock locked to SOCK refclock</text>
  <path class="wire" d="M111 321 V484 H198" marker-end="url(#arr)"/>
  <text class="s muted" x="120" y="446">PPS edge (WPPS)</text>
  <path class="wire" d="M621 432 V484 H522" marker-end="url(#arr)"/>
  <text class="s muted" x="612" y="446" text-anchor="end">time sample (WWVB)</text>
</svg>
</div>
<figcaption>The signal path. Each stage in the kernel module lives in its own source file and only talks to its neighbors.</figcaption>
</figure>

## How WWVB encodes time

At the start of every second, WWVB drops its carrier power by 17 dB. How
long it stays low determines the symbol:

| Symbol | Reduced power | Full power |
|---|---|---|
| `0` | 200 ms | 800 ms |
| `1` | 500 ms | 500 ms |
| Marker | 800 ms | 200 ms |

In this project the receiver's output goes **high** during the
reduced-power part, so each second is a rising edge, a high pulse of 200,
500 or 800 ms, then low until the next second:

<figure>
<div class="diagram">
<svg viewBox="0 0 664 290" role="img" aria-labelledby="sym-title">
  <title id="sym-title">GPIO waveforms for the three WWVB symbols over one second.</title>
  <style>
    .w { stroke: var(--sig); stroke-width: 2.5; fill: none; stroke-linejoin: round; }
    .wm { stroke: var(--marker); }
    .grid { stroke: var(--border); stroke-width: 1; stroke-dasharray: 3 4; }
    .lbl { font-size: 13px; font-weight: 500; }
    .sm { font-size: 11px; }
  </style>
  <line class="grid" x1="120" y1="12" x2="120" y2="250"/>
  <line class="grid" x1="220" y1="12" x2="220" y2="250"/>
  <line class="grid" x1="370" y1="12" x2="370" y2="250"/>
  <line class="grid" x1="520" y1="12" x2="520" y2="250"/>
  <line class="grid" x1="620" y1="12" x2="620" y2="250"/>

  <text class="lbl" x="0" y="50">0</text>
  <text class="sm muted" x="0" y="66">200 ms</text>
  <path class="w" d="M100 66 H120 V30 H220 V66 H620 V30 H630"/>

  <text class="lbl" x="0" y="130">1</text>
  <text class="sm muted" x="0" y="146">500 ms</text>
  <path class="w" d="M100 146 H120 V110 H370 V146 H620 V110 H630"/>

  <text class="lbl" x="0" y="210">Marker</text>
  <text class="sm muted" x="0" y="226">800 ms</text>
  <path class="w wm" d="M100 226 H120 V190 H520 V226 H620 V190 H630"/>

  <text class="sm muted" x="120" y="272" text-anchor="middle">0</text>
  <text class="sm muted" x="220" y="272" text-anchor="middle">200</text>
  <text class="sm muted" x="370" y="272" text-anchor="middle">500</text>
  <text class="sm muted" x="520" y="272" text-anchor="middle">800</text>
  <text class="sm muted" x="620" y="272" text-anchor="middle">1000 ms</text>
</svg>
</div>
<figcaption>The rising edge marks the start of the second, the moment PPS is taken from. The pulse width carries the data.</figcaption>
</figure>

### The one-minute frame

Sixty symbols form a frame that starts at the top of each minute. Markers
appear at seconds 0, 9, 19, 29, 39, 49 and 59. Second 59 and second 0
are both markers, so two markers in a row can only happen at a minute
boundary. That is the sync pattern. Between the markers, binary-coded decimal
fields carry the minute, hour, day of year and two-digit year, plus a UT1
correction and flags for leap year, leap second and daylight saving time.

<figure>
<div class="diagram">
<div class="frame-grid" role="img" aria-label="WWVB frame: 60 one-second symbols grouped by field">
  <div class="m"><b>0</b>FR</div>
  <div class="min"><b>1</b>40</div>
  <div class="min"><b>2</b>20</div>
  <div class="min"><b>3</b>10</div>
  <div><b>4</b>&middot;</div>
  <div class="min"><b>5</b>8</div>
  <div class="min"><b>6</b>4</div>
  <div class="min"><b>7</b>2</div>
  <div class="min"><b>8</b>1</div>
  <div class="m"><b>9</b>P1</div>
  <div><b>10</b>&middot;</div>
  <div><b>11</b>&middot;</div>
  <div class="hr"><b>12</b>20</div>
  <div class="hr"><b>13</b>10</div>
  <div><b>14</b>&middot;</div>
  <div class="hr"><b>15</b>8</div>
  <div class="hr"><b>16</b>4</div>
  <div class="hr"><b>17</b>2</div>
  <div class="hr"><b>18</b>1</div>
  <div class="m"><b>19</b>P2</div>
  <div><b>20</b>&middot;</div>
  <div><b>21</b>&middot;</div>
  <div class="day"><b>22</b>200</div>
  <div class="day"><b>23</b>100</div>
  <div><b>24</b>&middot;</div>
  <div class="day"><b>25</b>80</div>
  <div class="day"><b>26</b>40</div>
  <div class="day"><b>27</b>20</div>
  <div class="day"><b>28</b>10</div>
  <div class="m"><b>29</b>P3</div>
  <div class="day"><b>30</b>8</div>
  <div class="day"><b>31</b>4</div>
  <div class="day"><b>32</b>2</div>
  <div class="day"><b>33</b>1</div>
  <div><b>34</b>&middot;</div>
  <div><b>35</b>&middot;</div>
  <div class="dut"><b>36</b>+</div>
  <div class="dut"><b>37</b>&minus;</div>
  <div class="dut"><b>38</b>+</div>
  <div class="m"><b>39</b>P4</div>
  <div class="dut"><b>40</b>0.8</div>
  <div class="dut"><b>41</b>0.4</div>
  <div class="dut"><b>42</b>0.2</div>
  <div class="dut"><b>43</b>0.1</div>
  <div><b>44</b>&middot;</div>
  <div class="yr"><b>45</b>80</div>
  <div class="yr"><b>46</b>40</div>
  <div class="yr"><b>47</b>20</div>
  <div class="yr"><b>48</b>10</div>
  <div class="m"><b>49</b>P5</div>
  <div class="yr"><b>50</b>8</div>
  <div class="yr"><b>51</b>4</div>
  <div class="yr"><b>52</b>2</div>
  <div class="yr"><b>53</b>1</div>
  <div><b>54</b>&middot;</div>
  <div class="flg"><b>55</b>LY</div>
  <div class="flg"><b>56</b>LS</div>
  <div class="flg"><b>57</b>DST</div>
  <div class="flg"><b>58</b>DST</div>
  <div class="m"><b>59</b>P0</div>
</div>
<div class="legend">
  <span style="--sw: var(--marker)">Marker</span>
  <span style="--sw: var(--f-minute)">Minute</span>
  <span style="--sw: var(--f-hour)">Hour</span>
  <span style="--sw: var(--f-day)">Day of year</span>
  <span style="--sw: var(--f-dut1)">UT1 correction</span>
  <span style="--sw: var(--f-year)">Year</span>
  <span style="--sw: var(--f-flags)">Flags</span>
  <span style="--sw: var(--surface-2)">Unused (always 0)</span>
</div>
</div>
<figcaption>Each cell is one second. The number below the second is the BCD weight of that bit, for example minute = 40&middot;b1 + 20&middot;b2 + 10&middot;b3 + 8&middot;b5 + 4&middot;b6 + 2&middot;b7 + 1&middot;b8.</figcaption>
</figure>

## Kernel driver design

The driver is a platform driver bound through a device tree overlay. Its
job is to turn GPIO edges into a time reference the rest of the system can
rely on. Each stage of the signal path is in its own file:

| File | Responsibility |
|---|---|
| `wwvb_signal.c` | GPIO interrupt handler: timestamps edges, measures pulse widths and the 1 s period, emits PPS, detects signal loss |
| `wwvb_symbol.c` | Classifies a pulse width as `0`, `1`, marker or invalid |
| `wwvb_frame.c` | Frame sync state machine: finds the double marker, collects 60 symbols, checks marker positions |
| `wwvb_time.c` | Decodes BCD fields to UTC, checks consecutive frames for consistency, maintains the trusted reference |
| `wwvb_sysfs.c` | Read-only sysfs attributes for every counter and state |
| `wwvb_main.c` | Probe/remove, GPIO/IRQ setup, PPS registration |
| `wwvb.h` | Shared state struct, timing thresholds, cross-file interfaces |

All state lives in one `struct wwvb_device` and is protected by a single
spinlock. Almost all of the work happens in the interrupt handler, and
sysfs readers take the lock with interrupts disabled.

### From edges to symbols

The handler records `ktime_get_ns()` and a PPS timestamp first thing on
every edge, then reads the pin level. Duplicate levels, from noise or a
missed edge, are counted and ignored. On a **rising edge** it measures the
period since the previous rising edge and accepts it only within
900&ndash;1100 ms. On a **falling edge** the high pulse has just ended, so
its width goes to the classifier. The classifier uses generous windows
around each nominal width:

```c
static enum wwvb_symbol wwvb_classify(u64 width_ns)
{
	if (width_ns >= WWVB_ZERO_MIN_MS * NSEC_PER_MSEC &&      /* 100 ms */
	    width_ns <= WWVB_ZERO_MAX_MS * NSEC_PER_MSEC) {      /* 300 ms */
		return WWVB_ZERO;
	}

	if (width_ns >= WWVB_ONE_MIN_MS * NSEC_PER_MSEC &&       /* 400 ms */
	    width_ns <= WWVB_ONE_MAX_MS * NSEC_PER_MSEC) {       /* 600 ms */
		return WWVB_ONE;
	}

	if (width_ns >= WWVB_MARKER_MIN_MS * NSEC_PER_MSEC &&    /* 700 ms */
	    width_ns <= WWVB_MARKER_MAX_MS * NSEC_PER_MSEC) {    /* 900 ms */
		return WWVB_MARKER;
	}

	return WWVB_INVALID;
}
```

A kernel timer is re-armed on every edge. If 1.5 s pass with no edge, the
signal is declared lost and all edge and frame state is reset.

### Frame synchronization

Frame sync is a three-state machine:

- **Searching**: wait for any marker.
- **Marker found**: if the very next symbol is also a marker, that pair is
  seconds 59 and 0, so the frame starts here. Anything else goes back to
  searching.
- **Synchronized**: store each symbol and check it against the expected
  marker positions. A marker where data should be (or the reverse), an
  invalid symbol, or a bad period counts as a frame error and drops back to
  searching. An unexpected marker drops back to *marker found*, because it
  may be the first half of the next sync pair.

When 60 symbols have been collected, the frame is handed to the time layer.

### Deciding when to trust the time

Decoding a frame is not enough. One corrupted bit can still produce a valid
but wrong time. So `wwvb_time.c` validates each frame in three layers:

1. **Per-digit and per-field range checks.** Every BCD digit must be at
   most 9, the minute at most 59, the hour at most 23, and the day of year
   within that year's length.
2. **Consistency between frames.** A new frame must decode to exactly
   60 s after the previous one, and its start must be 59&ndash;61 s later
   by the kernel's monotonic clock.
3. **A streak.** The time becomes *trusted* only after **3 consecutive**
   consistent frames. Any frame error, decode error or signal loss resets
   the streak.

A trusted frame becomes the **reference**: the decoded UTC time paired with
the monotonic timestamp of the rising edge that started the frame. From
there the driver can estimate the current UTC time at any moment:
reference time plus monotonic time elapsed since that edge. The reference
has three states:

| State | Meaning |
|---|---|
| `tracking` | Trusted, signal present, synchronized, and refreshed in the last 90 s |
| `holdover` | Have a reference, but not currently tracking (for example, brief signal loss) |
| `expired` | No refresh for an hour; the estimate is no longer offered |

### PPS output

PPS is emitted on the rising edge, the start of the second, but only
while the reference is `tracking` and the measured period is valid. Taking
the timestamp with `pps_get_ts()` as the very first step of the interrupt
handler keeps the remaining handler work out of the measured edge time.
Gating PPS on the trust state means chrony never sees pulses from a signal
the driver has not verified.

## Userspace and chrony

PPS gives chrony a precise edge, but no way to know *which* second it marks.
The second number comes from `wwvbd`, a small C program. Once per second
it does the following:

1. Check that `reference_state` is `tracking`.
2. Read `CLOCK_REALTIME`, read the driver's `estimated_time`, then read
   `CLOCK_REALTIME` again.
3. Reject the sample if the read took more than 10 ms, and compare the
   WWVB estimate against the midpoint of the two clock reads.
4. Send the offset to chrony's `SOCK` refclock interface.

```c
	/* Reject excessively slow reads or backward clock steps. */
	if (after_ns < before_ns || after_ns - before_ns > 10000000LL)
		return false;

	midpoint_ns = before_ns + (after_ns - before_ns) / 2;
	sample->system = ns_to_timespec(midpoint_ns);
	sample->offset =
		(double)(timespec_to_ns(sample->reference) - midpoint_ns) / 1e9;
```

chrony combines the two sources. The socket source numbers the seconds but
is never selected on its own (`noselect`). The PPS source is locked to it
and is the preferred source:

```conf
refclock SOCK /run/chrony.wwvb.sock refid WWVB poll 2 precision 1e-3 noselect
refclock PPS  /dev/pps0             refid WPPS lock WWVB poll 2 precision 1e-3 prefer
```

## Hardware and device tree

The receiver output (or the generator) connects to **GPIO17** on the Pi's
40-pin header. A device tree overlay creates the device node that the
driver binds to and names the GPIO:

```dts
/ {
	compatible = "brcm,bcm2837";

	fragment@0 {
		target-path = "/";
		__overlay__ {
			wwvb_receiver: wwvb-receiver {
				compatible = "custom,wwvb-receiver";
				signal-gpios = <&gpio 17 0>;
				status = "okay";
			};
		};
	};
};
```

The overlay is compiled with `dtc` and loaded at boot with
`dtoverlay=wwvb` in `config.txt`. Because the GPIO comes from the device
tree, moving the signal to another pin is a one-line overlay change and
needs no driver code.

## Testing with a synthetic signal

Real WWVB reception depends on distance, time of day and local noise, which
makes it a poor signal to debug a decoder against. So the test source is an
**nRF7002 DK running Zephyr**, which generates the signal on a GPIO. It has
[its own write-up]({{ '/projects/wwvb-generator/' | relative_url }}) and
[repository](https://github.com/blueridge-data/wwvb-generator). In short:

- It builds a correct 60-symbol frame (markers, BCD minute/hour/day/year,
  UT1 sign bits) and plays it with **absolute deadlines**
  (`K_TIMEOUT_ABS_MS`), so timing does not drift over long runs.
- The start time is taken from the **build machine's UTC clock** at each
  build, so the decoded time is close to real time after a fresh flash.
- It sends **five consecutive minutes** and then repeats. Consecutive frames
  exercise the driver's consistency check and trust streak. The jump back at
  the end of the cycle is a deliberate inconsistency that the driver should
  reject every five minutes.

Because the generator replays a fixed window of time, chrony sees a source
that is locked and stable but hours away from every NTP server. It
correctly marks the WWVB PPS source as a *falseticker* and keeps using NTP.
That is the result you want from a reference that is precise but wrong.

## Observability

Every stage exposes its state under `/sys/bus/platform/devices/wwvb-receiver/`,
which made the driver much easier to debug:

```console
$ cd /sys/bus/platform/devices/wwvb-receiver
$ cat status last_frame decoded_time
synchronized
M00100011M000100110M001100011M000100101M000000010M011000000M
2026-11-27T16:13:00Z
$ cat time_trusted consistent_frame_count reference_state estimated_time
1
3
tracking
2026-11-27T16:14:39.310631324Z
```

That `last_frame` decodes by hand to minute 13 (10 + 2 + 1), hour 16
(10 + 4 + 2) and day 331 (200 + 100 + 20 + 10 + 1), which matches
`decoded_time`.

| Group | Attributes |
|---|---|
| Edges | `signal`, `edge_count`, `irq_count`, `duplicate_count`, `high_width_ms`, `low_width_ms`, `symbol_period_ms`, `period_valid`, `period_error_count` |
| Signal | `signal_present`, `signal_loss_count` |
| Symbols | `last_symbol`, `zero_count`, `one_count`, `marker_count`, `invalid_count` |
| Frames | `status`, `frame_index`, `frame_count`, `frame_error_count`, `last_frame` |
| Time | `decoded_time`, `time_valid`, `decode_error_count`, `time_trusted`, `consistent_frame_count`, `consistency_error_count` |
| Reference | `reference_state`, `reference_age_sec`, `estimated_time`, `pps_count` |

## Design decisions

**Why a kernel module?** The quality of the time reference is set by how
accurately each rising edge is timestamped. In the kernel, the timestamp is
taken in the interrupt handler and published through the standard PPS
subsystem, which chrony already understands. A userspace GPIO poller would
add scheduling latency and jitter to every edge.

**Why so much validation?** WWVB is a weak, noisy signal, and a clock that
is confidently wrong is worse than one that admits it does not know. The
driver requires three consistent frames before it trusts anything. It also
separates *decoded* time from the *trusted reference*, so a bad frame can
never move the reference.

**Leap seconds are not handled.** During a leap second, WWVB sends a
61-second minute with markers at seconds 59, 60 and 0. Leap seconds are
being discontinued (the last was in 2016, and UTC runs without them from
2027), so the driver does not special-case them. One would cause a frame
error and a normal resync, never a wrong time.

## What's next

<!-- TODO: edit this list to match your plans. -->

- Validate against off-air WWVB reception with a real receiver module and
  compare against NTP and GPS.
- Measure PPS jitter with `chronyc sourcestats` and document the results.
- Decode the daylight saving time and leap-year flags and expose them in
  sysfs.
