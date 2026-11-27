---
title: Exception handling in C
summary: >-
  A tiny exception mechanism for C, built on setjmp/longjmp and modeled on
  the Inferno OS kernel's waserror/error/nexterror/poperror pattern.
order: 8
updated: 2024-01
status: Experiment
tags: [C, setjmp/longjmp, Inferno OS]
repo: https://github.com/blueridge-data/exceptions
---

## Overview

C has no exceptions. Errors are passed back as return codes, and every
layer between the code that fails and the code that can handle the failure
has to check and forward them. In firmware, where a failure deep in a
driver often just means "abandon this operation and clean up", that
plumbing dominates the code.

The [Inferno OS](https://www.vitanuova.com/inferno/man/10/error.html)
kernel solves this with four primitives built on saved stack contexts:
`waserror()`, `error()`, `nexterror()` and `poperror()`. This project is
that idea in a single header of about 50 lines, plus a demo.

## The API

| Call | Meaning |
|---|---|
| `on_error() { ... }` | Push a handler. The block runs only if an error is raised later. This is Inferno's `waserror()`. |
| `error(msg)` | Raise an error: jump to the innermost handler. |
| `nexterror()` | From inside a handler: give up and pass the error to the next handler out. |
| `poperror()` | Normal path: remove the handler pushed by `on_error()`. |

A function that wants to handle errors looks like this:

```c
void run_process(void)
{
	on_error() {
		/* An error was raised below. The handler is already popped. */
		if (!recovered())
			nexterror();    /* pass it to the caller's handler */
		goto done;
	}

	do_work();              /* may call error() at any depth */

	poperror();             /* success: remove our handler */
done:
	...
}
```

## How it works

The header keeps a stack of `jmp_buf` contexts, and `on_error()` is a
macro around `setjmp`:

```c
#define MAX_ERROR_HANDLERS   8

static jmp_buf error_handler_context[MAX_ERROR_HANDLERS];
static int error_handler_count = 0;

#define on_error()  if (setjmp(error_handler_context[error_handler_count++]))
```

`setjmp` returns twice. The first time it saves the context, returns 0 and
the handler block is skipped, so `on_error()` pushes a handler and carries
on. If an error is raised later, `longjmp` returns into that same `setjmp`
a second time with the value 1, and the handler block runs.

Raising and propagating are the same operation: pop the innermost
handler and jump to it.

```c
void nexterror(void)
{
	if (error_handler_count > 0) {
		error_handler_count--;
		longjmp(error_handler_context[error_handler_count], 1);
	}
}
```

`error()` prints the message and calls `nexterror()`. The handler is popped
*before* the jump, which is why the handler block above skips
`poperror()`: by the time it runs, its entry is already gone. Calling
`nexterror()` from inside the handler then reaches the next handler out.

<figure>
<div class="diagram">
<svg viewBox="0 0 680 230" role="img" aria-labelledby="stk-title">
  <title id="stk-title">The handler stack over four steps: main pushes a handler, run_process pushes a second, error() pops it and jumps to run_process's handler, nexterror() pops main's handler and jumps there.</title>
  <style>
    .slot { fill: var(--surface-2); stroke: var(--border); stroke-width: 1.5; }
    .live { fill: var(--accent-soft); stroke: var(--accent); }
    .hit  { fill: none; stroke: var(--marker); stroke-width: 2; stroke-dasharray: 4 3; }
    .t { font-size: 12px; }
    .h { font-size: 12px; font-weight: 600; }
    .s { font-size: 11px; }
  </style>
  <!-- column 1 -->
  <text class="h" x="85" y="22" text-anchor="middle">1. main</text>
  <text class="s muted" x="85" y="40" text-anchor="middle">on_error()</text>
  <rect class="slot" x="25" y="110" width="120" height="34" rx="5"/>
  <rect class="slot live" x="25" y="150" width="120" height="34" rx="5"/>
  <text class="t" x="85" y="172" text-anchor="middle">main</text>
  <text class="s muted" x="85" y="212" text-anchor="middle">count = 1</text>

  <!-- column 2 -->
  <text class="h" x="255" y="22" text-anchor="middle">2. run_process</text>
  <text class="s muted" x="255" y="40" text-anchor="middle">on_error()</text>
  <rect class="slot live" x="195" y="110" width="120" height="34" rx="5"/>
  <text class="t" x="255" y="132" text-anchor="middle">run_process</text>
  <rect class="slot live" x="195" y="150" width="120" height="34" rx="5"/>
  <text class="t" x="255" y="172" text-anchor="middle">main</text>
  <text class="s muted" x="255" y="212" text-anchor="middle">count = 2</text>

  <!-- column 3 -->
  <text class="h" x="425" y="22" text-anchor="middle">3. error()</text>
  <text class="s muted" x="425" y="40" text-anchor="middle">pop, jump to run_process</text>
  <rect class="hit" x="365" y="110" width="120" height="34" rx="5"/>
  <text class="t muted" x="425" y="132" text-anchor="middle">run_process</text>
  <rect class="slot live" x="365" y="150" width="120" height="34" rx="5"/>
  <text class="t" x="425" y="172" text-anchor="middle">main</text>
  <text class="s muted" x="425" y="212" text-anchor="middle">count = 1</text>

  <!-- column 4 -->
  <text class="h" x="595" y="22" text-anchor="middle">4. nexterror()</text>
  <text class="s muted" x="595" y="40" text-anchor="middle">pop, jump to main</text>
  <rect class="slot" x="535" y="110" width="120" height="34" rx="5"/>
  <rect class="hit" x="535" y="150" width="120" height="34" rx="5"/>
  <text class="t muted" x="595" y="172" text-anchor="middle">main</text>
  <text class="s muted" x="595" y="212" text-anchor="middle">count = 0</text>
</svg>
</div>
<figcaption>The handler stack while an error propagates all the way out. A dashed outline is the handler that was just popped and jumped to.</figcaption>
</figure>

## Running the demo

`demo.c` installs a handler in `main` and another in `run_process`, then
uses `clock() % 2` as a coin flip to decide whether to raise an error and
whether the inner handler can recover. Running it repeatedly produces all
three possible paths.

**No error.** Both handlers are pushed and popped normally:

```text
Begin 'run_process' function
End 'run_process' function

Complete
```

**Error handled locally.** `error()` jumps into `run_process`'s handler,
which recovers and finishes the function:

```text
Begin 'run_process' function
Error: Error detected in process

Error in 'process'
Handling
End 'run_process' function

Complete
```

**Error propagated.** The inner handler can't recover and calls
`nexterror()`, which jumps straight to `main`'s handler. The rest of
`run_process` never runs, and the program exits with status 1:

```text
Begin 'run_process' function
Error: Error detected in process

Error in 'process'
Handling
Unable to handle error, unwinding stack

Error: ending 'main' module
Complete with error 1
```

## Compared with Inferno

The control flow matches Inferno's: push a label, raise by jumping to the
innermost label, propagate from inside a handler, pop on the normal path.
The differences are in where the state lives and what happens at the edges:

- **Scope of the stack.** Inferno keeps an error-label stack for *each
  kernel process*. This version has one global stack, which is enough for
  a single-threaded program or a bare-metal main loop.
- **No handler.** In this version, `error()` with no handler installed
  prints a message and returns, so execution continues after the error.
  The code marks this spot for an assert.
- **The error message.** Inferno saves the error string so a handler can
  inspect it. Here, the message is only printed.

## What I'd change

The experiment does what it set out to do. Using it for real would need a
few fixes:

- **Check for overflow when pushing, not when raising.** `on_error()`
  increments the count with no bounds check, so a ninth nested handler
  writes past the end of the array. `error()` checks the depth, but only
  after the out-of-bounds write has already happened.
- **Move the definitions out of the header.** The `jmp_buf` array, the
  counter and the non-`static` functions `error()` and `nexterror()` are
  all defined in `exception.h`. Including it from two `.c` files gives
  duplicate-symbol link errors, or separate handler stacks per file if
  everything is made `static`. A small `exception.c` fixes both.
- **One stack per thread or task.** A `_Thread_local` stack, or one
  stored in the RTOS task control block, would match Inferno's per-process
  design.
- **Fail loudly with no handler.** `error()` with nothing to catch it
  should `abort()` or assert rather than return.
- **Document the `setjmp` rules.** Local variables changed between
  `on_error()` and the jump must be `volatile` to have reliable values
  inside the handler. `longjmp` also skips any cleanup in the frames it
  unwinds, so a function that owns a resource needs its own handler that
  releases it and then calls `nexterror()`. That is the same discipline
  Inferno's kernel code follows.
