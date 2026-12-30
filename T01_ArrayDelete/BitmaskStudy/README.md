# Bitmask feasibility study (Nine's suggestion)

This folder preserves the experiments behind the follow-up section of
`Article_01_ArrayDelete.md`. The production result lives one level up in
`../ArrayDeleteEx.au3` (hybrid flag/bitmask implementation);
`Verify_BitmaskPath.au3` and `Bench_Hybrid.au3` in the parent folder test and
benchmark that production code directly.

Environment: AutoIt 3.3.18.0, Windows 10 build 19045, x86 and x64. All scripts
are ASCII with English comments/output, use `Opt('MustDeclareVars', 1)` and
standard includes, and pass `Au3Check.exe -d` with 0 errors and 0 warnings.

## Files

| File | Purpose |
|---|---|
| `ArrayDeleteExMask.au3` | Standalone bitmask prototype (`_ArrayDeleteExMask`) used during the study. Historical; the production hybrid is `../ArrayDeleteEx.au3`. |
| `Test_ArrayDeleteExMask.au3` | Original 16,345 exhaustive range-mask checks + 701 differential cases against the flag reference; `PASS` x86 + x64. |
| `Probe_BitSemantics.au3` | AutoIt bit/integer/`DllStruct`/`ReDim` semantics used to prove the bit handling safe. |
| `Probe_Memory_1M.au3` | Clean per-structure `PrivateUsage` at 1,000,000 rows. |
| `Probe_Memory_10M.au3` | Direct `PrivateUsage` at 10,000,000 rows. |
| `Bench_Marking.au3` | Marking-phase micro-benchmarks: flags, naive/cached/bulk DllStruct, array of uint32, byte struct. |
| `Bench_Compact.au3` | Compaction micro-benchmarks: flags, naive, word-cached, array of uint32, byte struct. |
| `Bench_One.au3` | 1,000,000-row fresh-process benchmark: `Bench_One.au3 <flag|struct> <1|2|3> [uint|int]`. |
| `Bench_Scale.au3` | Larger-N benchmark: `Bench_Scale.au3 <flag|struct> <1|2> <N>` (used at N = 5,000,000). |
| `Bench_2D_One.au3` | 2D benchmark, 300,000 rows x 4 columns: `Bench_2D_One.au3 <flag|struct> <1|2>`. |

The production checks in the parent folder are:

- `../Verify_BitmaskPath.au3` - the same 16,345 + 701 test suite, run against
  the actual `__ArrayDeleteEx_Flag` and `__ArrayDeleteEx_Bitmask` functions.
- `../Bench_Hybrid.au3` - whole-function timing of the production helpers
  (`<flag|mask|public> <1|2|3> [N]`).
- `../ArrayDeleteEx.au3` - direct execution runs all 25 self-test cases
  (12 flag/public cases, 13 bitmask cases including threshold dispatch on
  2,000,001 rows).

## Quick commands

Run these commands from the repository root (the folder containing
`T01_ArrayDelete\`):

```powershell
$p = (Resolve-Path '.\T01_ArrayDelete').Path
$d = Join-Path $p 'BitmaskStudy'
& 'C:\Program Files (x86)\AutoIt3\Au3Check.exe' -d "$d\Test_ArrayDeleteExMask.au3"
& 'C:\Program Files (x86)\AutoIt3\AutoIt3.exe' /ErrorStdOut "$d\Test_ArrayDeleteExMask.au3"
& 'C:\Program Files (x86)\AutoIt3\AutoIt3_x64.exe' /ErrorStdOut "$d\Test_ArrayDeleteExMask.au3"

& 'C:\Program Files (x86)\AutoIt3\AutoIt3.exe' /ErrorStdOut "$p\Verify_BitmaskPath.au3"
& 'C:\Program Files (x86)\AutoIt3\AutoIt3_x64.exe' /ErrorStdOut "$p\Verify_BitmaskPath.au3"
& 'C:\Program Files (x86)\AutoIt3\AutoIt3.exe' /ErrorStdOut "$p\ArrayDeleteEx.au3"
& 'C:\Program Files (x86)\AutoIt3\AutoIt3_x64.exe' /ErrorStdOut "$p\ArrayDeleteEx.au3"
```

For a single fresh-process benchmark run:

```powershell
$exe = 'C:\Program Files (x86)\AutoIt3\AutoIt3.exe'
& $exe /ErrorStdOut "$d\Bench_One.au3" flag 2 | Out-Host
& $exe /ErrorStdOut "$d\Bench_One.au3" struct 2 | Out-Host
& $exe /ErrorStdOut "$p\Bench_Hybrid.au3" flag 2 | Out-Host
& $exe /ErrorStdOut "$p\Bench_Hybrid.au3" mask 2 | Out-Host
```

## Result summary

- Memory at 10,000,000 rows: flags cost 38.2-402.5 MB depending on architecture
  and fill level; the `DllStruct` uint32 bitmask costs 1.2 MB (1,250,000 bytes).
- Correctness: 16,345 exhaustive range-mask checks + 701 differential cases,
  0 failures on x86 and x64; production hybrid self-test `PASS`.
- Speed at 1,000,000 rows (medians of 3 fresh processes): optimized bitmask is
  2.81x faster on x86 and 3.50x faster on x64 for a contiguous 500,000-row
  deletion; it is 1.28-1.42x slower for sparse index lists. At 5,000,000 rows
  the same split holds (ranges 3.22-3.48x faster; index lists slower).
- Decision: hybrid threshold at 2,000,000 rows (flags below/equal, bitmask
  above). Full details and tables are in `../Article_01_ArrayDelete.md`.
