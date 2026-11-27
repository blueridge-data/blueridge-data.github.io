---
title: Lazy evaluation with C++20 ranges
summary: >-
  Two small experiments with C++20 ranges: is a lazy view pipeline really as
  fast as a hand-written loop, and what does it take to write your own
  infinite, cached view?
order: 5
updated: 2026-11
status: Experiment
tags: [C++20, ranges, CMake]
repo: https://github.com/blueridge-data/lazy_cpp
---

## Overview

C++20 ranges let you write a data pipeline as a chain of *views*:

```cpp
auto r = std::views::iota(0, 100)
       | std::views::filter(even_num)
       | std::views::transform(square)
       | std::views::take(5);
```

A view doesn't compute anything when it is created. It only describes the
work, and values are produced one at a time as something iterates over
the pipeline. That is *lazy evaluation*. This project has two programs
that each ask one question about it:

1. **`compare`**: does that abstraction cost anything compared with a
   plain `for` loop?
2. **`fibonacci`**: what does it take to write your own lazy view, here an
   infinite Fibonacci sequence that remembers what it has already computed?

## Laziness in one line

The pipeline above asks for the squares of the even numbers in
`[0, 100)`, but only the first five:

```text
0 4 16 36 64
```

Because every stage is lazy, the program never builds a 100-element range,
never filters all of it, and never squares 50 numbers. The stages run
interleaved, one value at a time, not one stage after another. Counting
the lambda calls shows exactly how much work happens:

| Stage | Calls |
|---|---|
| `iota` values generated | 0 through 10 (11 values, not 100) |
| `filter(even_num)` | 11 |
| `transform(square)` | 5, one per result |

The squaring runs exactly five times. The filter runs 11 times, not 9:
after handing out the fifth result (from 8), `take` advances the
pipeline one more step, which makes `filter` pull 9 and 10 looking for the
next even number. That extra step turns out to matter in the Fibonacci
view below.

## Does it cost anything?

`compare.cpp` sums `sqrt(i)` for 50 million values of `i`, once with a
classic loop and once with a view pipeline:

```cpp
// Condensed from compare.cpp

// Classic loop
double sum_loop = 0.0;
for (std::size_t i = 0; i < N; ++i)
	sum_loop += std::sqrt(static_cast<double>(i));

// Ranges: a lazy range of indices, lazily transformed, then summed
std::ranges::iota_view<std::size_t, std::size_t> nums(0, N);
auto sqrt_view = std::ranges::transform_view(
	nums, [](std::size_t i) { return std::sqrt(static_cast<double>(i)); });
double sum_range = std::accumulate(std::ranges::begin(sqrt_view),
				   std::ranges::end(sqrt_view), 0.0);
```

Both produce the same sum (2.35702 &times; 10<sup>11</sup>). The timing
depends almost entirely on whether the compiler is allowed to optimize:

| Build | Classic loop | Ranges pipeline |
|---|---|---|
| Release (`-O3`) | ~22 ms | ~23 ms |
| Debug (`-O0`) | ~29 ms | ~290 ms |

<p class="small-note">Apple M5 Pro, Apple clang 21, N = 50,000,000. Typical of several runs.</p>

With optimization on, the two are the same speed. Each view is a thin
layer of small functions: an iterator that holds an index, a dereference
that calls the lambda, an increment, a comparison. The optimizer inlines
all of it, and what's left is essentially the same machine code as the
loop. That is what "zero-cost abstraction" means in practice.

With optimization off, nothing is inlined. Every element now goes through
real function calls for each layer of the pipeline, and the ranges version
runs about **10&times; slower**. The abstraction is free only when the
optimizer is there to remove it. Debug-build performance of heavily
templated code can be very different from release, which matters if you
ever have to ship or profile a debug build. It is also why this project's
CMake build defaults to Release.

## Writing an infinite view

`fibonacci.cpp` defines a custom view that produces the Fibonacci sequence
forever:

```cpp
FibonacciView fib;

for (long long x : fib | std::views::take(92))
	std::cout << x << " ";
```

### The pieces

A range is anything with a `begin()` and an `end()`. To be a *view* that
works with `|` and the standard adaptors, the type derives from
`std::ranges::view_interface` and must be cheap to copy. The interesting
parts are:

- **The sequence never ends.** `end()` returns a `std::default_sentinel_t`,
  and the iterator's comparison with it always returns `false`. The range
  is infinite. It only becomes finite when something like `take` is applied
  on top of it.
- **Values are cached.** The iterator holds an index and a pointer to a
  shared `std::vector` of the numbers computed so far. Asking for F(n)
  extends the cache up to n if needed, so each number is computed once.
- **The cache is shared between copies.** Views are copied into
  pipelines: `fib | take(20)` copies `fib`. The cache lives behind a
  `std::shared_ptr`, so every copy and iterator shares it, and a second
  loop over `fib` reuses everything the first one computed.

```cpp
// Condensed from fibonacci.cpp
struct iterator {
	using value_type = long long;
	using difference_type = std::ptrdiff_t;
	using iterator_concept = std::input_iterator_tag;

	std::size_t index = 0;
	std::shared_ptr<cache_t> cache;

	value_type operator*() const { ensure(index); return (*cache)[index]; }
	iterator &operator++() { ++index; ensure(index); return *this; }
	void operator++(int) { ++(*this); }

	bool operator==(std::default_sentinel_t) const { return false; }  // infinite
};
```

Checked at compile time, it is a `std::ranges::view` and an
`std::ranges::input_range`. It is not a `forward_range` (it only
promises single-pass iteration) and not a `sized_range` (it has no size).

### An overflow, and an off-by-one inside it

The first version printed `take(100)`. A `long long` tops out at
9.2 &times; 10<sup>18</sup>, and the largest Fibonacci number below that is
F(92). Past it, the addition overflows: F(93) printed as
`-6246583658587674878` and everything after it was garbage. Signed
overflow is undefined behavior in C++, and the undefined-behavior
sanitizer points straight at it:

```text
fibonacci.cpp:37:44: runtime error: signed integer overflow:
7540113804746346429 + 4660046610375530309 cannot be represented in type 'long long'
```

The obvious fix would be `take(93)`, which hands out F(0) through F(92).
That still overflows, and the reason says something about laziness. This
iterator computes the next value **eagerly in `operator++`**, and, just as
in the filter example above, `take` advances the underlying iterator once
more after returning its last element. So `take(93)` *computes* F(93) even though it never *returns*
it. The safe limit for this design is `take(92)`, which the sanitizer
confirms is clean.

A lazier iterator, one that only computes a value in `operator*` when it
is actually read, would allow all 93 values that fit. Where the work
happens inside an iterator matters, not just whether the range as a whole
is lazy.

## Build

Each `.cpp` file is its own program. CMake builds them as separate
executables, as C++20 with warnings on, in Release by default:

```cmake
foreach(prog compare fibonacci)
  add_executable(${prog} ${prog}.cpp)
  target_compile_options(${prog} PRIVATE -Wall -Wextra -Wpedantic)
endforeach()
```

```sh
make                # configure and build both into build/
make run-compare
make run-fibonacci
```

## What I'd change

- **Compute in `operator*`, not `operator++`**, as described above. Then
  incrementing is just moving the index, and nothing is computed until it
  is needed.
- **Detect overflow instead of capping the count.** Checking the addition
  (for example with `__builtin_add_overflow`) and ending the range there
  would make the view finite at the right point by itself, so callers
  couldn't misuse it.
- **Use `std::chrono::steady_clock` for timing.** `high_resolution_clock`
  may be an alias for the system clock, which can jump. `steady_clock` is
  guaranteed monotonic.
- **Benchmark more carefully.** One run of each loop measures a lot of
  noise. Repeating runs, warming up first, or using a benchmarking library
  would give tighter numbers.
