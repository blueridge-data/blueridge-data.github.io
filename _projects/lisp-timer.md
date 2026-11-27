---
title: Lisp timer
summary: >-
  A small stopwatch with a Tk GUI, written in Common Lisp with LTK.
  An experiment in Lisp GUI programming and in keeping time correctly.
order: 4
updated: 2024-01
status: Experiment
tags: [Common Lisp, LTK, Tk]
repo: https://github.com/blueridge-data/lisp-timer
---

## Overview

This is a stopwatch with **Start**, **Stop**, **Reset** and **Quit**
buttons and a large `HH:MM:SS.cc` display that updates every 10 ms. It is
written in Common Lisp using [LTK](http://www.peter-herth.de/ltk/), a
binding to the Tk GUI toolkit that drives Tk's `wish` interpreter over a
pipe.

The program is about 70 lines. It started as an experiment with LTK, but
the interesting part turned out to be how the timer keeps time.

## Time comes from the clock, not from counting

A tempting way to write a stopwatch is to add 10 ms to a counter every time
the display refreshes. That drifts. GUI callbacks run late, and every late
tick is lost for good.

Instead, the timer never counts anything itself. It stores two numbers: the
ticks accumulated over earlier runs, and the clock reading when the current
run started. The elapsed time is always computed from the clock:

```lisp
(defun update-ticks ()
  (if *timer-active-p*
      (+ *total-ticks* (- (get-internal-real-time) *start-time*))
      *total-ticks*))

(defun start-timer ()
  (when (eq *timer-active-p* nil)
    (setq *start-time* (get-internal-real-time))
    (setq *timer-active-p* 1)))

(defun stop-timer ()
  (when *timer-active-p*
    (setq *total-ticks* (+ *total-ticks* (- (get-internal-real-time) *start-time*)))
    (setq *timer-active-p* nil)))
```

Stopping folds the current run into the total, and starting records a new
start point. However late the display updates, the time it shows is
correct as of the moment it is drawn.

The same principle shows up in the
[WWVB test signal generator]({{ '/projects/wwvb-generator/' | relative_url }}),
which schedules every edge against an absolute deadline instead of sleeping
for relative intervals.

## Formatting the time

`get-internal-real-time` returns ticks in units of
`internal-time-units-per-second`, which depends on the Lisp
implementation. All of the unit constants are derived from it, so the code
doesn't assume a tick size. Breaking ticks into hours, minutes, seconds
and hundredths is repeated `floor`, which in Common Lisp returns both the
quotient and the remainder:

```lisp
(defun compute-time (ticks)
  (let* ((hours (multiple-value-list (floor ticks *ticks-per-hour*)))
         (minutes (multiple-value-list (floor (cadr hours) *ticks-per-minute*)))
         (seconds (multiple-value-list (floor (cadr minutes) *ticks-per-second*)))
         (subseconds (floor (cadr seconds) *ticks-per-subsecond*)))
    (list (car hours) (car minutes) (car seconds) subseconds)))
```

The result is printed with `format`'s zero-padding directive,
`~02,'0d`.

## The refresh loop

Tk owns the event loop, so the program can't simply loop and redraw.
Instead, `update-timer-value` sets the label's text and then uses LTK's
`after` to schedule itself again in 10 ms:

```lisp
(defun update-timer-value (t1)
  (let ((update (compute-time (update-ticks))))
    (setf (text t1) (format nil "~02,'0d:~02,'0d:~02,'0d.~02,'0d"
                            (nth 0 update) (nth 1 update)
                            (nth 2 update) (nth 3 update))))
  (after 10 #'(lambda () (update-timer-value t1))))
```

Because the displayed value comes from the clock, the refresh rate only
affects how smooth the display looks. It never affects the time shown.

## Running it

It needs a Common Lisp implementation with
[Quicklisp](https://www.quicklisp.org/) and Tk (`wish`) installed:

```lisp
(load "timer.lisp")   ; quickloads LTK
(timer-app:main)
```

## What I'd change

- The state lives in global special variables (`*total-ticks*`,
  `*start-time*`, `*timer-active-p*`). Closing over them in `main`, or
  using a small struct, would allow more than one timer at a time.
- `*timer-active-p*` is set to `1` rather than `t`. It works because any
  non-`nil` value is true, but `t` states the intent.
- The display label is configured with black text on a black background.
  Depending on the platform's Tk theme, that can make the digits
  invisible.
