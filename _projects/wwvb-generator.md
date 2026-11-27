---
title: WWVB test signal generator
summary: >-
  Zephyr firmware for the nRF7002 DK that outputs a synthetic WWVB time code
  on a GPIO, so WWVB decoders can be tested on the bench without radio
  reception.
order: 2
updated: 2026-11
status: In use as the test source for the WWVB receiver
hardware: [nRF7002 DK (nRF5340)]
tags: [C, Zephyr, CMake, nRF5340]
repo: https://github.com/blueridge-data/wwvb-generator
---

## Overview

Debugging a WWVB decoder against the real signal is slow and unpredictable.
Reception depends on distance from Colorado, the time of day and local
noise, and every test cycle takes at least a minute per frame. This
firmware replaces the radio with a GPIO: it generates a clean, correctly
formatted WWVB time code that can be wired straight into the decoder's
input.

It is the test source for the
[WWVB time receiver for Raspberry Pi]({{ '/projects/wwvb/' | relative_url }}).
Its design follows from what that driver needs to be tested against:

- **Correct frames**: markers, BCD time fields and flags in the right
  positions, following the NIST format.
- **Accurate timing over long runs**: the driver checks every 1 s period
  and wants frames exactly 60 s apart.
- **A realistic time**: close to the actual UTC time, so the decoded output
  is easy to check by eye.
- **Consecutive minutes**: the driver only trusts time after three
  consecutive, consistent frames.

## Signal format

Each second starts with the GPIO going high, which stands for WWVB's
reduced-carrier period. The length of the high pulse is the symbol:

| Symbol | High | Low |
|---|---|---|
| `0` | 200 ms | 800 ms |
| `1` | 500 ms | 500 ms |
| Marker | 800 ms | 200 ms |

The [WWVB receiver write-up]({{ '/projects/wwvb/#how-wwvb-encodes-time' | relative_url }})
has waveform and frame diagrams.

## Building a frame

A frame is an array of 60 symbols. It starts as all zeros. Markers go in at
seconds 0, 9, 19, 29, 39, 49 and 59, and then each time field is encoded.
WWVB's fields are BCD with explicit weights per bit. For example, minutes
use bits weighted 40, 20, 10, 8, 4, 2, 1. Listing the weights from high to
low means a single greedy pass encodes any valid value:

```c
struct field_bit {
	uint8_t second;
	uint8_t weight;
};

/* Set the BCD-weighted bits of one field. Weights are listed high to low. */
static void encode(int value, const struct field_bit *bits, size_t n)
{
	for (size_t i = 0; i < n; i++) {
		if (value >= bits[i].weight) {
			frame[bits[i].second] = SYM_1;
			value -= bits[i].weight;
		}
	}
}

static const struct field_bit minute_bits[] = {
	{1, 40}, {2, 20}, {3, 10}, {5, 8}, {6, 4}, {7, 2}, {8, 1},
};
```

The same function handles the hour, the day of year (weights 200 down to 1)
and the year. The UT1 correction is fixed at +0.0 s: sign bits 36 and 38
set, magnitude zero. The leap-year flag comes from the build-time date, and
the leap-second and DST bits are compile-time constants.

## Timing without drift

The obvious loop is to set the pin, sleep for the pulse width, clear it, and
sleep for the rest of the second. That drifts: every wake-up is a little
late, and the errors add up over minutes and hours. Instead, every edge is
scheduled against an **absolute** deadline derived from one start time:

```c
int64_t t = k_uptime_get();

for (int s = 0; s < 60; s++) {
	gpio_pin_set_dt(&out_pin, 1);
	k_sleep(K_TIMEOUT_ABS_MS(t + high_ms[frame[s]]));
	gpio_pin_set_dt(&out_pin, 0);
	t += 1000;
	k_sleep(K_TIMEOUT_ABS_MS(t));
}
```

A late wake-up only affects that one edge. The next deadline is still
exactly 1000 ms after the previous second, so second *n* always starts at
`start + n × 1000 ms` on the kernel's clock.

## Start time from the build

The generator has no network connection or RTC, so it cannot know the
current time. Instead, a small CMake script runs **on every build**. It
reads the build machine's UTC clock and writes a header that the firmware
includes:

```c
/* Generated at build time by cmake/wwvb_time.cmake - do not edit. */
#define WWVB_YEAR      26
#define WWVB_DAY       331
#define WWVB_HOUR      16
#define WWVB_MINUTE    10
#define WWVB_LEAP_YEAR 0
```

Two details matter:

- **It must run on every build, not only at configure time.** It is a
  custom target that the application depends on, so `make flash` always
  embeds a fresh timestamp.
- **Leading zeros have to be stripped.** `%j` gives a day like `027` and
  `%M` gives a minute like `08`, and C reads those as octal (`08` doesn't
  even compile). The script strips them before writing the header.

## Five minutes, repeating

The firmware sends `WWVB_NUM_MINUTES` (default 5) consecutive frames,
advancing the minute and carrying into the hour, and then starts the cycle
over. Each frame is printed to the console before it is sent:

```text
16:10 M00100000M000100110M001100011M000100101M000000010M011000000M
16:11 M00100001M000100110M001100011M000100101M000000010M011000000M
...
```

This tests both paths of the receiver's consistency check:

- **Within a cycle**, frames are exactly one minute apart, so the driver
  builds up its trust streak and reaches `tracking`.
- **At the wrap**, time jumps back four minutes. The driver should reject
  that frame, log a consistency error and rebuild its streak.

That is what happens. After 143 frames on the bench, the driver reported
`consistency_error_count` = 28, one per five-minute cycle, and
`decode_error_count` = 0.

## Wiring and configuration

The output pin is set in a devicetree overlay. The default is **P1.06**,
which drives LED1 on the DK, so the symbols are visible as blinks. To drive
a receiver input, change one line and wire that pin and GND to the Pi's
**GPIO17**. Both boards use 3.3 V logic.

```dts
/ {
	zephyr,user {
		toggle-gpios = <&gpio1 6 GPIO_ACTIVE_HIGH>;
	};
};
```

## Limitations

These are deliberate trade-offs for a test tool:

- The day of year does not roll over at midnight UTC.
- The time comes from the build, so a board reset replays the old time.
  Rebuild before flashing.
- DST is not detected. Set `WWVB_DST` by hand.
- Leap seconds (61-second minutes) are not generated. Leap seconds are
  being discontinued, and the receiver does not special-case them either.
