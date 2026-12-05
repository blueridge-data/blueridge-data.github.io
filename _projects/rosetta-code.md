---
title: Rosetta Code solutions in Common Lisp
summary: >-
  Two small number-theory programs contributed to Rosetta Code: the first
  factorial primes, and Blum integers with the distribution of their last
  digits.
order: 9
updated: 2024-05
status: Published on Rosetta Code
tags: [Common Lisp, Number theory]
links:
  - name: Factorial primes
    url: https://rosettacode.org/wiki/Factorial_primes#Common_Lisp
  - name: Blum integer
    url: https://rosettacode.org/wiki/Blum_integer#Common_Lisp
---

## Overview

[Rosetta Code](https://rosettacode.org/) is a wiki of programming tasks,
each solved in as many languages as people care to contribute. I wrote the
Common Lisp solutions for two of its number-theory tasks. Both are short,
plain programs: trial division, `loop`, and `format`, with no libraries and
no performance tuning. The code is reproduced in full below.

- [Factorial primes](https://rosettacode.org/wiki/Factorial_primes#Common_Lisp)
- [Blum integer](https://rosettacode.org/wiki/Blum_integer#Common_Lisp)

## Factorial primes

A *factorial prime* is a prime of the form *n*! &minus; 1 or *n*! + 1. The
task is to list the first ten, showing *n* and whether 1 was added or
subtracted.

```lisp
(defun factorial (x)
  (if (= x 1)
      x
      (* x (factorial (- x 1)))))

(defun is-factor (x y)
  (zerop (mod x y)))

(defun is-prime (n)
  (cond ((< n 4) (or (= n 2) (= n 3)))
        ((or (zerop (mod n 2)) (zerop (mod n 3))) nil)
        (t (loop for i from 5 to (floor (sqrt n)) by 6
                 never (or (is-factor n i)
                           (is-factor n (+ i 2)))))))

(defun main (&optional (limit 10))
  (let ((n 0)
        (f 0))
    (loop while (< n limit)
          for i from 1
          do (setf f (factorial i))
             (when (is-prime (+ f 1))
               (incf n)
               (format t "~2d: ~2d! + 1 = ~12d~%" n i (+ f 1)))
             (when (is-prime (- f 1))
               (incf n)
               (format t "~2d: ~2d! - 1 = ~12d~%" n i (- f 1))))))
```

`is-prime` handles 2 and 3, rejects multiples of 2 and 3, and then only
tries divisors of the form 6*k* &plusmn; 1, since every prime above 3 has
that form. Common Lisp integers are arbitrary precision, so the factorials
need no special handling as they grow.

Output of `(main)`:

```
 1:  1! + 1 =            2
 2:  2! + 1 =            3
 3:  3! + 1 =            7
 4:  3! - 1 =            5
 5:  4! - 1 =           23
 6:  6! - 1 =          719
 7:  7! - 1 =         5039
 8: 11! + 1 =     39916801
 9: 12! - 1 =    479001599
10: 14! - 1 = 87178291199
```

For each *n* the program tests *n*! + 1 before *n*! &minus; 1, which is
why 7 is listed before 5.

## Blum integers

A *Blum integer* is a product of two distinct primes *p* and *q* that are
both congruent to 3 mod 4. The task is to list the first 50, find the
26,828th, and, as a stretch goal, the 100,000th through 400,000th along
with how often each final digit (1, 3, 7, 9) occurs among the first
400,000.

```lisp
(defun is-factor (x y)
  (zerop (mod x y)))

(defun is-congruent (num a n)
  (= (mod num n) a))

(defun is-prime (n)
  (cond ((< n 4) (or (= n 2) (= n 3)))
        ((or (zerop (mod n 2)) (zerop (mod n 3))) nil)
        (t (loop for i from 5 to (floor (sqrt n)) by 6
                 never (or (is-factor n i)
                           (is-factor n (+ i 2)))))))

(defun first-factor (n)
  (loop for i from 2 to (floor (sqrt n))
        thereis (if (is-factor n i) i nil)))

(defun is-blum (n)
  (let ((factor (first-factor n)))
    (and factor
         (is-congruent factor 3 4)
         (/= factor (/ n factor))
         (is-congruent (/ n factor) 3 4)
         (is-prime factor)
         (is-prime (/ n factor)))))

(defun main ()
  (let ((n 0)
        (i 1)
        (blums '())
        (counts '()))
    (dotimes (i 10) (push (cons i 0) counts))
    (loop while (<= n 400000)
          do (setf i (+ i 2))
             (when (is-blum i)
               (incf n)
               (incf (cdr (assoc (mod i 10) counts)))
               (when (<= n 50)
                 (push i blums)
                 (when (= n 50)
                   (format t "First 50 Blum integers:~%")
                   (format t "~{~5d~5d~5d~5d~5d~5d~5d~5d~5d~5d~%~}~%" (reverse blums))))
               (if (find n '(26828 100000 200000 300000 400000))
                   (format t "The ~7:dth Blum integer is: ~9:d~%" n i))))
    (format t "~%% distribution of the first 400,000 Blum integers:~%")
    (dolist (x '(1 3 7 9))
      (format t "~3$% end in ~a~%" (/ (cdr (assoc x counts)) 4000) x))))
```

The test hinges on the smallest factor. If *n* = *p* &times; *q* with
*p* &lt; *q*, the first divisor found is *p*, so `is-blum` only has to
check that *p* and *n*/*p* are distinct, both 3 mod 4, and both prime.
Because both factors are odd, Blum integers are odd, and `main` only
tests odd numbers.

`format` does most of the presentation work: `~{...~}` iterates over the
list ten numbers per row, `~:d` adds thousands separators, and `~3$`
prints the percentage to three decimal places.

Output of `(main)`:

```
First 50 Blum integers:
   21   33   57   69   77   93  129  133  141  161
  177  201  209  213  217  237  249  253  301  309
  321  329  341  381  393  413  417  437  453  469
  473  489  497  501  517  537  553  573  581  589
  597  633  649  669  681  713  717  721  737  749

The  26,828th Blum integer is:   524,273
The 100,000th Blum integer is: 2,075,217
The 200,000th Blum integer is: 4,275,533
The 300,000th Blum integer is: 6,521,629
The 400,000th Blum integer is: 8,802,377

% distribution of the first 400,000 Blum integers:
25.001% end in 1
25.017% end in 3
24.997% end in 7
24.985% end in 9
```

The last digits are close to evenly split, as expected for odd numbers
not divisible by 5.
