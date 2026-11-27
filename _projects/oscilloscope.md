---
title: Oscilloscope
summary: >-
  A scrolling single-channel voltage display on an STM32G474 Nucleo with a
  2.8" TFT shield, built on Zephyr and LVGL, with a sampling thread that
  keeps time even when it misses deadlines.
order: 4
updated: 2026-11
status: Prototype
hardware: [Nucleo-G474RE, Adafruit 2.8" TFT touch shield v2]
tags: [C, Zephyr, LVGL, STM32, ADC]
repo: https://github.com/blueridge-data/oscilloscope
---

## Overview

This turns an STM32 Nucleo-G474RE and an Adafruit 2.8" TFT shield
(ILI9341, 320 &times; 240) into a simple scrolling voltage display. One ADC
input is sampled at a nominal **500 samples/s** and drawn as a green trace
that scrolls right to left. A yellow readout shows the latest voltage.

| Parameter | Value |
|---|---|
| Input | One ADC channel (A0 / PA0), 12-bit, 0&ndash;3.3 V |
| Sample rate | 500 S/s (one sample every 2 ms), software-timed |
| Window | 501 points = 1000 ms across the screen, 100 ms/div |
| Vertical | 0&ndash;3300 mV, 1100 mV/div |
| Refresh | About every 50 ms, plus rendering time |
| Platform | Zephyr 3.7, LVGL 8 |

<figure>
<div class="diagram scope-frame">
<svg class="scope-screen" viewBox="0 0 320 240" role="img" aria-labelledby="scr-title">
  <title id="scr-title">Drawing of the 320 by 240 display: header O-SCOPE and 0-3.3 V, a black plot with a dark green grid of 10 by 3 divisions and a bright green scrolling trace, a footer reading 1000 ms, 100 ms/div, and a yellow voltage readout.</title>
  <rect width="320" height="240" fill="#000"/>
  <g font-family="IBM Plex Mono, monospace" font-size="8" fill="#fff">
    <text x="2" y="9">O-SCOPE</text>
    <text x="318" y="9" text-anchor="end">0-3.3 V</text>
    <text x="2" y="27">3.3</text>
    <text x="2" y="211">0 V</text>
    <text x="2" y="236">1000 ms&#160;&#160;100 ms/div</text>
    <text x="318" y="236" text-anchor="end" fill="#ffff00">1142 mV</text>
  </g>
  <g stroke="#004020" stroke-width="1"><line x1="60.60" y1="18" x2="60.60" y2="210"/><line x1="89.20" y1="18" x2="89.20" y2="210"/><line x1="117.80" y1="18" x2="117.80" y2="210"/><line x1="146.40" y1="18" x2="146.40" y2="210"/><line x1="175.00" y1="18" x2="175.00" y2="210"/><line x1="203.60" y1="18" x2="203.60" y2="210"/><line x1="232.20" y1="18" x2="232.20" y2="210"/><line x1="260.80" y1="18" x2="260.80" y2="210"/><line x1="289.40" y1="18" x2="289.40" y2="210"/><line x1="32" y1="82.00" x2="318" y2="82.00"/><line x1="32" y1="146.00" x2="318" y2="146.00"/></g>
  <rect x="32" y="18" width="286" height="192" fill="none" stroke="#008040" stroke-width="1"/>
  <polyline points="32.00,84.43 32.57,83.01 33.14,81.60 33.72,80.22 34.29,78.86 34.86,77.52 35.43,76.23 36.00,74.97 36.58,73.76 37.15,72.59 37.72,71.48 38.29,70.42 38.86,69.42 39.44,68.48 40.01,67.60 40.58,66.79 41.15,66.04 41.72,65.36 42.30,64.75 42.87,64.21 43.44,63.74 44.01,63.34 44.58,63.00 45.16,62.73 45.73,62.53 46.30,62.39 46.87,62.30 47.44,62.28 48.02,62.31 48.59,62.39 49.16,62.52 49.73,62.69 50.30,62.89 50.88,63.14 51.45,63.41 52.02,63.71 52.59,64.03 53.16,64.37 53.74,64.72 54.31,65.07 54.88,65.43 55.45,65.79 56.02,66.14 56.60,66.48 57.17,66.81 57.74,67.12 58.31,67.41 58.88,67.67 59.46,67.91 60.03,68.12 60.60,68.30 61.17,68.44 61.74,68.55 62.32,68.63 62.89,68.67 63.46,68.68 64.03,68.65 64.60,68.58 65.18,68.49 65.75,68.36 66.32,68.20 66.89,68.02 67.46,67.81 68.04,67.58 68.61,67.33 69.18,67.06 69.75,66.79 70.32,66.51 70.90,66.22 71.47,65.94 72.04,65.66 72.61,65.40 73.18,65.15 73.76,64.91 74.33,64.71 74.90,64.53 75.47,64.39 76.04,64.28 76.62,64.22 77.19,64.20 77.76,64.23 78.33,64.32 78.90,64.46 79.48,64.66 80.05,64.92 80.62,65.24 81.19,65.63 81.76,66.09 82.34,66.61 82.91,67.20 83.48,67.86 84.05,68.59 84.62,69.38 85.20,70.24 85.77,71.17 86.34,72.15 86.91,73.20 87.48,74.31 88.06,75.46 88.63,76.67 89.20,77.93 89.77,79.23 90.34,80.57 90.92,81.94 91.49,83.34 92.06,84.77 92.63,86.22 93.20,87.68 93.78,89.15 94.35,90.63 94.92,92.11 95.49,93.58 96.06,95.04 96.64,96.49 97.21,97.92 97.78,99.32 98.35,100.70 98.92,102.05 99.50,103.36 100.07,104.63 100.64,105.86 101.21,107.05 101.78,108.19 102.36,109.29 102.93,110.33 103.50,111.33 104.07,112.27 104.64,113.17 105.22,114.01 105.79,114.81 106.36,115.55 106.93,116.25 107.50,116.90 108.08,117.51 108.65,118.08 109.22,118.61 109.79,119.11 110.36,119.58 110.94,120.01 111.51,120.43 112.08,120.83 112.65,121.21 113.22,121.58 113.80,121.94 114.37,122.30 114.94,122.66 115.51,123.03 116.08,123.41 116.66,123.81 117.23,124.22 117.80,124.66 118.37,125.12 118.94,125.62 119.52,126.15 120.09,126.71 120.66,127.31 121.23,127.95 121.80,128.63 122.38,129.36 122.95,130.13 123.52,130.95 124.09,131.81 124.66,132.72 125.24,133.67 125.81,134.67 126.38,135.70 126.95,136.78 127.52,137.90 128.10,139.05 128.67,140.23 129.24,141.44 129.81,142.68 130.38,143.94 130.96,145.22 131.53,146.51 132.10,147.81 132.67,149.11 133.24,150.41 133.82,151.71 134.39,152.99 134.96,154.26 135.53,155.51 136.10,156.73 136.68,157.92 137.25,159.08 137.82,160.20 138.39,161.27 138.96,162.30 139.54,163.27 140.11,164.19 140.68,165.05 141.25,165.85 141.82,166.58 142.40,167.25 142.97,167.85 143.54,168.38 144.11,168.83 144.68,169.22 145.26,169.54 145.83,169.79 146.40,169.96 146.97,170.07 147.54,170.11 148.12,170.09 148.69,170.00 149.26,169.85 149.83,169.64 150.40,169.38 150.98,169.07 151.55,168.71 152.12,168.31 152.69,167.88 153.26,167.40 153.84,166.90 154.41,166.38 154.98,165.83 155.55,165.27 156.12,164.70 156.70,164.12 157.27,163.54 157.84,162.97 158.41,162.40 158.98,161.84 159.56,161.30 160.13,160.78 160.70,160.28 161.27,159.81 161.84,159.36 162.42,158.94 162.99,158.56 163.56,158.21 164.13,157.89 164.70,157.61 165.28,157.37 165.85,157.16 166.42,156.99 166.99,156.85 167.56,156.75 168.14,156.67 168.71,156.63 169.28,156.61 169.85,156.62 170.42,156.65 171.00,156.70 171.57,156.76 172.14,156.84 172.71,156.92 173.28,157.00 173.86,157.08 174.43,157.15 175.00,157.22 175.57,157.27 176.14,157.29 176.72,157.30 177.29,157.27 177.86,157.22 178.43,157.12 179.00,156.98 179.58,156.80 180.15,156.57 180.72,156.29 181.29,155.95 181.86,155.56 182.44,155.11 183.01,154.59 183.58,154.02 184.15,153.37 184.72,152.67 185.30,151.89 185.87,151.06 186.44,150.16 187.01,149.19 187.58,148.17 188.16,147.08 188.73,145.93 189.30,144.73 189.87,143.48 190.44,142.18 191.02,140.83 191.59,139.44 192.16,138.01 192.73,136.55 193.30,135.06 193.88,133.55 194.45,132.01 195.02,130.47 195.59,128.91 196.16,127.35 196.74,125.79 197.31,124.24 197.88,122.69 198.45,121.17 199.02,119.66 199.60,118.18 200.17,116.73 200.74,115.31 201.31,113.93 201.88,112.59 202.46,111.29 203.03,110.04 203.60,108.84 204.17,107.69 204.74,106.59 205.32,105.55 205.89,104.56 206.46,103.62 207.03,102.74 207.60,101.92 208.18,101.14 208.75,100.42 209.32,99.75 209.89,99.13 210.46,98.56 211.04,98.03 211.61,97.53 212.18,97.08 212.75,96.66 213.32,96.27 213.90,95.90 214.47,95.56 215.04,95.23 215.61,94.92 216.18,94.62 216.76,94.32 217.33,94.02 217.90,93.72 218.47,93.40 219.04,93.08 219.62,92.73 220.19,92.37 220.76,91.98 221.33,91.57 221.90,91.13 222.48,90.65 223.05,90.13 223.62,89.58 224.19,88.99 224.76,88.36 225.34,87.69 225.91,86.97 226.48,86.22 227.05,85.42 227.62,84.58 228.20,83.70 228.77,82.79 229.34,81.84 229.91,80.85 230.48,79.83 231.06,78.79 231.63,77.72 232.20,76.63 232.77,75.52 233.34,74.40 233.92,73.27 234.49,72.14 235.06,71.01 235.63,69.88 236.20,68.77 236.78,67.67 237.35,66.59 237.92,65.53 238.49,64.51 239.06,63.52 239.64,62.57 240.21,61.66 240.78,60.80 241.35,60.00 241.92,59.24 242.50,58.55 243.07,57.92 243.64,57.35 244.21,56.85 244.78,56.42 245.36,56.06 245.93,55.77 246.50,55.55 247.07,55.41 247.64,55.33 248.22,55.33 248.79,55.40 249.36,55.54 249.93,55.74 250.50,56.01 251.08,56.34 251.65,56.74 252.22,57.19 252.79,57.69 253.36,58.24 253.94,58.84 254.51,59.47 255.08,60.15 255.65,60.85 256.22,61.59 256.80,62.34 257.37,63.12 257.94,63.90 258.51,64.70 259.08,65.50 259.66,66.29 260.23,67.08 260.80,67.86 261.37,68.63 261.94,69.38 262.52,70.11 263.09,70.82 263.66,71.49 264.23,72.14 264.80,72.75 265.38,73.33 265.95,73.88 266.52,74.39 267.09,74.86 267.66,75.29 268.24,75.68 268.81,76.04 269.38,76.37 269.95,76.65 270.52,76.91 271.10,77.14 271.67,77.33 272.24,77.50 272.81,77.65 273.38,77.78 273.96,77.90 274.53,78.00 275.10,78.10 275.67,78.19 276.24,78.28 276.82,78.38 277.39,78.49 277.96,78.62 278.53,78.76 279.10,78.93 279.68,79.12 280.25,79.35 280.82,79.61 281.39,79.91 281.96,80.26 282.54,80.65 283.11,81.09 283.68,81.59 284.25,82.14 284.82,82.75 285.40,83.41 285.97,84.14 286.54,84.92 287.11,85.77 287.68,86.68 288.26,87.65 288.83,88.68 289.40,89.78 289.97,90.92 290.54,92.13 291.12,93.38 291.69,94.69 292.26,96.05 292.83,97.44 293.40,98.88 293.98,100.36 294.55,101.86 295.12,103.40 295.69,104.96 296.26,106.53 296.84,108.12 297.41,109.71 297.98,111.31 298.55,112.91 299.12,114.50 299.70,116.07 300.27,117.63 300.84,119.17 301.41,120.68 301.98,122.16 302.56,123.60 303.13,125.01 303.70,126.37 304.27,127.69 304.84,128.96 305.42,130.17 305.99,131.33 306.56,132.44 307.13,133.49 307.70,134.48 308.28,135.41 308.85,136.28 309.42,137.10 309.99,137.85 310.56,138.55 311.14,139.20 311.71,139.79 312.28,140.32 312.85,140.81 313.42,141.26 314.00,141.66 314.57,142.02 315.14,142.34 315.71,142.63 316.28,142.90 316.86,143.14 317.43,143.36 318.00,143.57" fill="none" stroke="#00e676" stroke-width="2" stroke-linejoin="round" stroke-linecap="round"/>
</svg>
</div>
<figcaption>Screen layout, drawn from the positions and colors in <code>scope_ui.c</code>. The waveform here is illustrative.</figcaption>
</figure>

It is meant for watching slowly changing signals, not as a replacement for
a bench scope. The interesting engineering is in getting the time axis
right when a microcontroller has to sample *and* drive a display.

## Two threads, one owner for the display

<figure>
<div class="diagram">
<svg viewBox="0 0 770 200" role="img" aria-labelledby="sc-title">
  <title id="sc-title">Data flow: a 2 ms kernel timer paces the sampling thread, which reads the ADC and pushes millivolt values into a message queue; every 50 ms the main thread drains the queue into the trace and renders with LVGL.</title>
  <defs>
    <marker id="sca" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto">
      <path d="M0 0 L10 5 L0 10 z" style="fill: var(--muted)"/>
    </marker>
  </defs>
  <style>
    .box { fill: var(--surface-2); stroke: var(--border); stroke-width: 1.5; }
    .acc { fill: var(--accent-soft); stroke: var(--accent); stroke-width: 1.5; }
    .wire { stroke: var(--muted); stroke-width: 1.5; fill: none; }
    .t { font-size: 12.5px; font-weight: 500; }
    .s { font-size: 10.5px; }
  </style>
  <rect class="box" x="10" y="70" width="110" height="56" rx="7"/>
  <text class="t" x="65" y="94" text-anchor="middle">k_timer</text>
  <text class="s muted" x="65" y="111" text-anchor="middle">every 2 ms</text>
  <path class="wire" d="M120 98 H148" marker-end="url(#sca)"/>

  <rect class="acc" x="150" y="62" width="190" height="72" rx="7"/>
  <text class="t" x="245" y="86" text-anchor="middle">sampling thread</text>
  <text class="s muted" x="245" y="103" text-anchor="middle">priority 5 · ADC read</text>
  <text class="s muted" x="245" y="119" text-anchor="middle">gap fill · overrun flag</text>
  <path class="wire" d="M340 98 H368" marker-end="url(#sca)"/>

  <rect class="box" x="370" y="70" width="130" height="56" rx="7"/>
  <text class="t" x="435" y="94" text-anchor="middle">k_msgq</text>
  <text class="s muted" x="435" y="111" text-anchor="middle">1002 &#215; int32 mV</text>
  <path class="wire" d="M500 98 H528" marker-end="url(#sca)"/>

  <rect class="acc" x="530" y="62" width="190" height="72" rx="7"/>
  <text class="t" x="625" y="86" text-anchor="middle">main thread</text>
  <text class="s muted" x="625" y="103" text-anchor="middle">priority 7 · every 50 ms</text>
  <text class="s muted" x="625" y="119" text-anchor="middle">trace + LVGL render</text>
  <path class="wire" d="M720 98 H738" marker-end="url(#sca)"/>
  <text class="t" x="741" y="102">TFT</text>

  <text class="s muted" x="245" y="40" text-anchor="middle">no LVGL calls</text>
  <path class="wire" d="M245 46 V60" style="stroke-dasharray: 3 3"/>
  <text class="s muted" x="625" y="40" text-anchor="middle">the only LVGL caller</text>
  <path class="wire" d="M625 46 V60" style="stroke-dasharray: 3 3"/>
  <text class="s muted" x="435" y="168" text-anchor="middle">full queue &#8594; purge + reset trace ("OVERRUN")</text>
</svg>
</div>
<figcaption>Samples cross from the timing-critical thread to the display thread through a message queue. LVGL is only ever touched by the main thread.</figcaption>
</figure>

The program has two threads with a strict split:

- **The sampling thread** (priority 5) is paced by a periodic kernel timer.
  It reads the ADC, converts to millivolts and pushes the value into a
  message queue. It never touches the display.
- **The main thread** (priority 7, lower) wakes every 50 ms. It drains the
  queue into the trace and calls LVGL to render. It is the *only* thread
  that calls LVGL, which isn't thread-safe.

Giving the sampler the higher priority means rendering a frame (the slow
part) can't delay a sample. The queue holds two full screens of samples
(1002 entries) to absorb a slow frame. The main thread drains at most one
queue's worth per frame, so a burst can't stall the display loop either.

The sampler module has no LVGL dependency at all. It marks a missing sample
with its own sentinel, `SCOPE_SAMPLE_MISSING` (`INT32_MAX`), and only the
trace module translates that into LVGL's representation.

## Keeping the time axis honest

A scrolling display shows one point per sample period. If a sample is
late or missing and the display simply skips it, everything after it
shifts left and the time axis quietly becomes wrong. The sampler avoids
this by asking the timer how many periods actually elapsed:

```c
while (1) {
	uint32_t elapsed = k_timer_status_sync(&sample_timer);
	/* Preserve missing time slots for interpolation by the display thread. */
	if (elapsed > POINT_COUNT) {
		atomic_set(&lost_samples, 1);
		elapsed = POINT_COUNT;
	}
	for (uint32_t i = 1; i < elapsed; i++) {
		enqueue_sample(SCOPE_SAMPLE_MISSING);
	}

	int err = adc_read(input.dev, &sequence);
	int32_t mv = raw;
	if (err == 0) {
		err = adc_raw_to_millivolts_dt(&input, &mv);
	}
	enqueue_sample(err == 0 ? mv : SCOPE_SAMPLE_MISSING);
}
```

`k_timer_status_sync` blocks until the next timer expiry and returns how
many expiries happened since the last call. Normally that is 1. If the
thread was held up for three periods, it returns 3, and the sampler queues
two "missing" placeholders before the real reading, so every slot keeps its
place in time. A failed ADC read also becomes a placeholder rather than
being dropped.

### Filling gaps

The trace module then decides how a gap looks:

1. While a gap is open, each missing slot repeats the last measured
   voltage, so the line holds steady instead of dropping to zero.
2. When the next real measurement arrives, it goes back and rewrites those
   slots as a straight line between the two measured endpoints.

```c
uint32_t visible = MIN(pending_gap, POINT_COUNT - 1);
uint16_t next = lv_chart_get_x_start_point(chart, trace);
for (uint32_t i = 0; i < visible; i++) {
	uint32_t step = pending_gap - visible + i + 1;
	int32_t value = last_voltage +
		(int64_t)(mv - last_voltage) * step / (pending_gap + 1);
	uint16_t index = (next + POINT_COUNT - visible + i) % POINT_COUNT;
	lv_chart_set_value_by_id(chart, trace, index, value);
}
```

The chart is a ring buffer in LVGL's shift mode, so the rewrite works out
where those slots now sit relative to the chart's start point. It only
rewrites slots that are still on screen. The math uses 64 bits so a large
voltage step over a long gap can't overflow. The yellow readout always
shows the latest *measured* value, never an interpolated one.

### When the queue overflows

If the display thread falls so far behind that the queue fills, the
samples that didn't fit are gone, and the time axis can't be repaired.
Rather than draw a trace with a hidden discontinuity, the sampler sets an
atomic overrun flag. The main thread sees it, purges the queue, clears the
trace and shows **OVERRUN** until new data arrives. A gap longer than the
whole window is treated the same way.

## Bring-up notes

These are from my working notes while bringing the board up.

### A toolchain in a container

To keep the host machine clean and the setup portable, I built with
Zephyr's official Docker images instead of installing the SDK locally.
The images have to match the Zephyr release: for 3.7 LTS that is the
`v0.26-branch` of
[zephyrproject-rtos/docker-image](https://github.com/zephyrproject-rtos/docker-image),
built as a chain of base, CI and devel images. I trimmed the VNC pieces out
of `Dockerfile.devel` and set its `ZEPHYR_BASE` path:

```sh
git checkout v0.26-branch
docker build -f Dockerfile.base  --build-arg UID=$(id -u) --build-arg GID=$(id -g) -t zephyr-ci-base:v0.26.0 .
docker build -f Dockerfile.ci    --build-arg BASE_IMAGE=zephyr-ci-base:v0.26.0 -t zephyr-ci:v0.26.0 .
docker build -f Dockerfile.devel --build-arg BASE_IMAGE=zephyr-ci:v0.26.0     -t zephyr-devel:v0.26.0 .
```

The Zephyr source tree itself lives on the host, next to the project, and
the whole workspace is mounted into the container at `/workdir`:

```sh
west init -m https://github.com/zephyrproject-rtos/zephyr --mr v3.7.0 zephyr_3.7
cd zephyr_3.7 && west update

docker run -it -v $HOME/workspace:/workdir zephyr-devel:v0.26.0 bash
west build -b nucleo_g474re --shield adafruit_2_8_tft_touch_v2
```

Later I also built natively with an installed toolchain, in a separate
`build-local` directory. The container's build directories contain
container paths, so the two can't share one.

### Flashing and logs

Flashing goes over SWD through the Nucleo's on-board ST-LINK, using
STM32CubeProgrammer's command-line tool:

```sh
STM32_Programmer_CLI -l                                   # list probes
STM32_Programmer_CLI -c port=SWD freq=4000 -w build/zephyr/zephyr.elf -v -rst
```

Logging works differently from the Nordic boards I usually use. There is
no J-Link here, so no RTT viewer. Instead, Zephyr's log output goes to the
UART console, which the ST-LINK exposes as a USB serial port:

```conf
CONFIG_LOG=y
CONFIG_LOG_BACKEND_UART=y
CONFIG_UART_CONSOLE=y
```

```sh
screen /dev/cu.usbmodem1103 115200
```

### The display that boots slower than the MCU

The ILI9341 display controller takes longer to come up after power-on
than the STM32 does. Without a delay, I believe the driver starts its
initialization sequence before the controller's power rails have settled,
so the display isn't ready to receive it. I had hit the same thing before
with this controller on an nRF52840, around 2023. That time I was using my
own driver, I think I confirmed the timing on a scope, and a delay fixed
it.

In Zephyr the fix is a busy-wait registered with the init system so it
runs *before* the display driver initializes:

```c
static int early_display_settle(void)
{
	k_busy_wait(150000);   /* 150 ms */
	return 0;
}

SYS_INIT(early_display_settle, POST_KERNEL, 0);
```

Both arguments to `SYS_INIT` matter:

- **Level `POST_KERNEL`.** With any `PRE_KERNEL` level, the board hung
  indefinitely, most likely because the clocks or timer that a busy-wait
  depends on aren't running that early.
- **Priority `0`.** The ILI9xxx driver registers at `POST_KERNEL` with
  `CONFIG_DISPLAY_INIT_PRIORITY`, which defaults to 85. Within a level,
  lower numbers run first, so 0 guarantees the delay finishes before the
  driver starts.

```c
DEVICE_DT_DEFINE(..., POST_KERNEL, CONFIG_DISPLAY_INIT_PRIORITY, &ili9xxx_api);
```

### Finding a free ADC pin

The display shield uses nearly the whole Arduino header, so the first job
was finding an analog input it leaves free. A0 (PA0) is unused. On the
STM32G474 it is **ADC1 channel 1**, not channel 0, and the devicetree
overlay has to say so:

```dts
/ {
	zephyr,user {
		io-channels = <&adc1 1>;   /* A0 / PA0 */
	};
};

&adc1 {
	channel@1 {
		reg = <1>;
		zephyr,gain = "ADC_GAIN_1";
		zephyr,reference = "ADC_REF_INTERNAL";
		zephyr,acquisition-time = <ADC_ACQ_TIME_DEFAULT>;
		zephyr,resolution = <12>;
	};
};
```

### Getting the chart to scale

The first attempt at the chart drew *something* like a line, but the
scaling was clearly off. The current version pins the vertical range to
exactly 0&ndash;3300 mV and sizes the grid to match the trace: 3 vertical
divisions of 1100 mV, and 10 horizontal divisions of 100 ms across 501
points.

## Code layout

| File | Responsibility |
|---|---|
| `scope_config.h` | Sample period, point count, refresh period, voltage range, thread settings |
| `scope_sampler.c` | ADC setup, timer-paced sampling thread, queue, overrun flag (no LVGL) |
| `scope_trace.c` | Chart history, hold-then-interpolate across missing slots |
| `scope_ui.c` | Display setup, chart styling, labels, rendering |
| `main.c` | Starts everything and runs the 50 ms display loop |
| `board_init.c` | Display power-rail settling delay |

Everything that shapes the display is in `scope_config.h`, and the time
span is derived from it: `(POINT_COUNT - 1) × SAMPLE_PERIOD_MS`.

## Limitations

- **Software-timed sampling.** Samples are paced by a kernel timer and a
  thread, so they have jitter. Hardware-timed capture (a timer triggering
  the ADC, with DMA into a buffer) would remove it and allow much higher
  rates.
- **Aliasing.** At 500 S/s, signals at or above 250 Hz (the Nyquist
  frequency) can alias.
- **No trigger.** The trace free-runs, so periodic signals don't hold
  still on screen.
- **0&ndash;3.3 V only.** Unity gain with no input divider or protection.
- **Verification.** The project's README lists the remaining hardware
  checks: a grounded input should show a flat trace near 0 V, a known
  voltage should match the readout, and timing should be confirmed on the
  board.

The shield also has a touchscreen, which makes on-screen timebase and
trigger controls a natural next step.

## References

1. [NUCLEO-G474RE user manual (UM2505)](https://www.st.com/resource/en/user_manual/dm00556337.pdf), STMicroelectronics
2. [STM32G4 series reference manual (RM0440)](https://www.st.com/resource/en/reference_manual/dm00355726.pdf), STMicroelectronics
