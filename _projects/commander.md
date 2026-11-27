---
title: Commander
summary: >-
  A Go web console for an embedded Linux host: live journald logs,
  allowlisted physical-memory inspection, a read-only register catalog, and
  guarded reboot/shutdown through a separate privileged helper.
order: 3
updated: 2026-11
status: Working prototype
hardware: [Embedded Linux host]
tags: [Go, net/http, Server-Sent Events, systemd, journald, /dev/mem]
repo: https://github.com/blueridge-data/commander
---

## Overview

Embedded Linux targets usually run one or more *mission applications*: the
software the device exists for, managed by systemd. While developing and
testing, you constantly need the same few things: watch the application's
logs, peek at a block of physical memory, and check what a set of hardware
registers currently reads. Occasionally you also need to reboot the box.
Usually that means several SSH sessions, `journalctl -f`, `devmem` and a
register map in a PDF.

Commander (the Go module is `host-control`) puts those into one page in
the browser, with three tabs:

- **Logs**: live journald output from configured systemd units, streamed to
  the browser.
- **Memory**: a hex dump of any address range on an allowlist.
- **Registers**: a catalog of named peripheral registers with their
  current values, read-only.

Optional **Reboot** and **Shut Down** buttons go through a separate,
minimal root helper.

<figure>
<img src="{{ '/assets/images/commander-registers.png' | relative_url }}" alt="Commander's Registers tab: a peripheral tree on the left (Receiver, Channel 0, Transmitter) and, on the right, tables of the Receiver's control and data registers with offset, address, width, current hex value and a per-register refresh button." loading="lazy">
<figcaption>The Registers tab, running against the fake memory backend. Each register's address is resolved on the server from its region base plus offset.</figcaption>
</figure>

The interesting part of the project is less what it shows than what it is
careful *not* to do. It can read hardware and reboot the host, so most of
the design is about keeping that power narrow.

## Architecture

<figure>
<div class="diagram">
<svg viewBox="0 0 720 480" role="img" aria-labelledby="hc-title">
  <title id="hc-title">Commander architecture: the browser talks HTTP to the unprivileged host-control service, whose packages read journald through journalctl followers, map /dev/mem, resolve a read-only register catalog, and send power requests over a Unix socket to a root helper that runs systemctl.</title>
  <defs>
    <marker id="hca" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse">
      <path d="M0 0 L10 5 L0 10 z" style="fill: var(--muted)"/>
    </marker>
  </defs>
  <style>
    .box { fill: var(--surface-2); stroke: var(--border); stroke-width: 1.5; }
    .acc { fill: var(--accent-soft); stroke: var(--accent); stroke-width: 1.5; }
    .root { fill: var(--surface-2); stroke: var(--marker); stroke-width: 1.5; }
    .wire { stroke: var(--muted); stroke-width: 1.5; fill: none; }
    .t { font-size: 12.5px; font-weight: 500; }
    .s { font-size: 10.5px; }
  </style>

  <rect class="acc" x="260" y="14" width="200" height="48" rx="7"/>
  <text class="t" x="360" y="35" text-anchor="middle">Browser</text>
  <text class="s muted" x="360" y="52" text-anchor="middle">Logs · Memory · Registers</text>
  <path class="wire" d="M360 62 V114" marker-start="url(#hca)" marker-end="url(#hca)"/>
  <text class="s muted" x="370" y="90">HTTP · JSON · SSE</text>

  <rect x="20" y="100" width="680" height="200" rx="10" style="fill: none; stroke: var(--border); stroke-width: 1.5; stroke-dasharray: 5 4"/>
  <text class="s muted" x="300" y="292">host-control &mdash; unprivileged user</text>

  <rect class="box" x="260" y="116" width="200" height="46" rx="7"/>
  <text class="t" x="360" y="136" text-anchor="middle">internal/web</text>
  <text class="s muted" x="360" y="152" text-anchor="middle">handlers · middleware · SSE</text>
  <path class="wire" d="M360 162 V180 M111 180 H609 M111 180 V198 M277 180 V198 M443 180 V198 M609 180 V198"/>

  <rect class="box" x="36" y="200" width="150" height="56" rx="7"/>
  <text class="t" x="111" y="223" text-anchor="middle">internal/logs</text>
  <text class="s muted" x="111" y="241" text-anchor="middle">followers + buffer</text>
  <rect class="box" x="202" y="200" width="150" height="56" rx="7"/>
  <text class="t" x="277" y="223" text-anchor="middle">internal/memory</text>
  <text class="s muted" x="277" y="241" text-anchor="middle">allowlist · fake/devmem</text>
  <rect class="box" x="368" y="200" width="150" height="56" rx="7"/>
  <text class="t" x="443" y="223" text-anchor="middle">internal/registers</text>
  <text class="s muted" x="443" y="241" text-anchor="middle">read-only catalog</text>
  <rect class="box" x="534" y="200" width="150" height="56" rx="7"/>
  <text class="t" x="609" y="223" text-anchor="middle">internal/power</text>
  <text class="s muted" x="609" y="241" text-anchor="middle">Unix-socket client</text>
  <path class="wire" d="M368 228 H354" marker-end="url(#hca)"/>

  <rect class="box" x="36" y="336" width="150" height="50" rx="7"/>
  <text class="t" x="111" y="357" text-anchor="middle">journalctl &times; N</text>
  <text class="s muted" x="111" y="374" text-anchor="middle">one follower per source</text>
  <path class="wire" d="M111 336 V258" marker-end="url(#hca)"/>
  <rect class="box" x="36" y="414" width="150" height="50" rx="7"/>
  <text class="t" x="111" y="435" text-anchor="middle">journald</text>
  <text class="s muted" x="111" y="452" text-anchor="middle">mission apps' stdout/err</text>
  <path class="wire" d="M111 414 V388" marker-end="url(#hca)"/>

  <rect class="box" x="202" y="336" width="150" height="50" rx="7"/>
  <text class="t" x="277" y="357" text-anchor="middle">/dev/mem</text>
  <text class="s muted" x="277" y="374" text-anchor="middle">page-aligned mmap</text>
  <path class="wire" d="M277 258 V334" marker-start="url(#hca)" marker-end="url(#hca)"/>

  <rect class="root" x="534" y="336" width="150" height="50" rx="7"/>
  <text class="t" x="609" y="357" text-anchor="middle">host-control-power</text>
  <text class="s muted" x="609" y="374" text-anchor="middle">root · no network</text>
  <path class="wire" d="M609 258 V334" marker-end="url(#hca)"/>
  <text class="s muted" x="618" y="306">Unix socket</text>
  <rect class="root" x="534" y="414" width="150" height="50" rx="7"/>
  <text class="t" x="609" y="435" text-anchor="middle">systemctl</text>
  <text class="s muted" x="609" y="452" text-anchor="middle">reboot | poweroff</text>
  <path class="wire" d="M609 386 V412" marker-end="url(#hca)"/>
</svg>
</div>
<figcaption>Everything inside the dashed box runs as an unprivileged user. The only root process (orange outline) is the power helper, which has no network listener.</figcaption>
</figure>

It is deliberately small and uses only the Go standard library: `net/http`
with the standard `ServeMux`, `html/template`, `go:embed` for the UI,
`log/slog`, and **zero external Go dependencies**. The UI is one page of
plain JavaScript and vendored Bootstrap, with no SPA framework and no
database.

## Responsibility boundaries

The design rule written into the README is a list of things Commander
must never do:

- **Never supervise mission applications.** It doesn't start, stop,
  restart, signal or parent them, and it never captures their stdout.
  systemd owns their lifecycle. Commander only reads what they already
  wrote to journald, so restarting or crashing Commander has no effect on
  them. Its systemd unit intentionally has no `Requires=`, `PartOf=` or
  `BindsTo=` on mission units.
- **Never write registers.** The register catalog has no write endpoints,
  no bit editing and no read-modify-write. `PUT`, `POST`, `PATCH` and
  `DELETE` simply don't exist for registers.
- **Never accept arbitrary addresses or unit names from the browser.**
  The browser asks for log *source IDs* and register *paths* that come from
  the config. The manual memory dump accepts addresses, but only inside
  allowlisted regions.
- **Never run as root, and never build a shell command.** External
  commands are built as argument slices with `exec.CommandContext`, never
  with `sh -c`.

## Streaming logs

Production log reading runs one follower per configured source:

```text
journalctl --unit=<unit> --lines=<n> --follow --output=json --no-pager
```

Each JSON line is parsed and published into a shared buffer. The buffer
keeps a ring of recent lines for `/api/v1/logs/recent`, and fans live lines
out to browsers over **Server-Sent Events**. Ten open browser tabs still
mean one `journalctl` per source, not ten.

The important property is that **a slow browser can never slow anything
else down**. Each subscriber has a short bounded queue. When it overflows,
that browser loses its *oldest* lines, and the follower and other browsers
carry on:

```go
for _, sub := range b.subs {
	if sub.sourceID != "" && sub.sourceID != entry.SourceID {
		continue
	}
	sub.pending = append(sub.pending, entry)
	if extra := len(sub.pending) - b.queueSize; extra > 0 {
		// Copy into a new slice. Reslicing the tail would keep the dropped
		// lines alive and let the backing array grow without bound.
		kept := make([]Entry, b.queueSize)
		copy(kept, sub.pending[extra:])
		sub.pending = kept
	}
	select {
	case sub.ready <- struct{}{}:  // coalesced wake-up
	default:
	}
}
```

Two details keep this simple and race-free:

- **Queues are slices, not channels.** Wake-ups go through a one-slot
  `ready` channel, so many lines can share one wake-up and publishing never
  blocks.
- **Shutdown never closes a queue.** It closes a single `done` channel that
  every subscriber watches, so a publish can never race with a channel
  being closed.

If a `journalctl` process dies, its follower restarts it after a 2-second
delay. That is recovery for Commander's own log reader, not a restart of the
mission application.

<figure>
<img src="{{ '/assets/images/commander-logs.png' | relative_url }}" alt="Commander's Logs tab: a source selector with Pause and Clear buttons above a dark panel of streaming journal lines showing time, source, priority and message." loading="lazy">
<figcaption>The Logs tab streaming from the fake journal reader used for development.</figcaption>
</figure>

## Memory and the register catalog

### Allowlisted memory access

Memory access goes through one interface with two backends. The `fake`
backend fills the configured regions with deterministic bytes, so
everything runs on a laptop. The Linux-only `devmem` backend (behind a
build tag) maps `/dev/mem` directly: it rounds the address down to a page
boundary, `mmap`s just enough pages, and copies out the requested bytes.
Every read is checked against the configured allowlist first, and
multi-byte values must be naturally aligned.

### Registers by name, not by address

The register catalog is a versioned JSON description of peripherals,
regions and registers:

```json
{
  "id": "receiver",
  "regions": [{
    "id": "control",
    "base_address": "0x80000000",
    "size": "0x00001000",
    "registers": [
      {"name": "STATUS",       "offset": "0x0000"},
      {"name": "SAMPLE_COUNT", "offset": "0x0008", "width_bits": 64}
    ]
  }]
}
```

At startup every register is resolved once to a canonical path and a
physical address:

```text
receiver.control.status  ->  0x80000000 + 0x0000  =  0x80000000
```

Resolution rejects anything ambiguous or unsafe: duplicate IDs, offsets
not aligned to the register width, address overflow, registers that don't
fit inside their region, and path collisions. Addresses and values are
strings like `"0x80000000"` in JSON, so 64-bit values survive JavaScript
number handling. The browser only ever requests paths such as
`GET /api/v1/registers/receiver.control.status`.

## Rebooting safely

Rebooting the host needs root, and the web service must not have it. So
power control is split across a privilege boundary:

1. The browser sends `POST /api/v1/system/reboot` with body
   `{"confirm": true}`, after a confirmation dialog.
2. The **unprivileged** web service checks the request and forwards a tiny
   JSON message over a Unix socket that only its group can open:
   `{"version":1,"action":"reboot"}`.
3. The **root** helper, `host-control-power`, accepts only protocol
   version 1 and only the actions `reboot` and `poweroff`. It runs one of
   two fixed commands, `/usr/bin/systemctl reboot` or `poweroff`. It opens
   no network ports, and an atomic flag lets only one power action be
   pending at a time.

The helper never accepts a command, an argument, a unit name, an address
or a delay. The worst a compromised web service can do is ask for a reboot.

Because these POSTs are destructive, the HTTP handler adds practical
cross-site request protections. It requires `Content-Type:
application/json` and a custom `X-Host-Control-Request: power-action`
header (which a plain HTML form can't send). It checks `Origin` against the
host when present, emits no CORS headers, caps the body at 1 KiB, and
rejects unknown JSON fields. The whole feature is **off by default**.
Authentication itself is intentionally out of scope: Commander is meant to
sit behind infrastructure that already authenticates users.

## Graceful shutdown

An early version hung on Ctrl-C with `http shutdown: context deadline
exceeded`. Open SSE streams are long-lived requests, so
`http.Server.Shutdown` waited for them until its timeout ran out. The fix
was to make every part of the program share one cancellation path:

1. SIGINT/SIGTERM cancels the app's root context.
2. Request contexts derive from that root (`http.Server.BaseContext`), so
   open SSE handlers see the cancellation.
3. Closing the log buffer closes its `done` channel, which wakes every
   subscriber.
4. Journal followers stop, and cancellation is not treated as a failure to
   restart from.
5. `Shutdown` runs with a fresh timeout, falling back to `Close()`.
6. The process waits for background goroutines, then exits 0.

## Testing

Every external dependency has a fake: fake journal reader, fake memory,
fake power controller, and `httptest` for the HTTP layer. The full suite
needs no root, no `/dev/mem`, no journald, no network and no real
`systemctl`. Power tests check the exact command that *would* run. The
suite passes with `go test ./...` and `go vet ./...`, and the same fakes
let the whole UI run on a laptop with:

```sh
go run ./cmd/host-control -config config/config.dev.json -journal-reader fake
```

## Limitations

These are documented as deliberate, with extension points left open:

- No authentication, by design. Use a reverse proxy or network controls.
- No audit log yet. HTTP middleware is the natural place to add one.
- `/dev/mem` is a blunt tool. A UIO or VFIO backend would only need to
  implement the existing `memory.Accessor` interface.
- No persistent log store. journald's own retention handles history.
