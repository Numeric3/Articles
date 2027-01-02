# Articles by Numeric1

Long-form articles about AutoIt programming, official include audits, Windows ABI,
and verified code. Every article ships with self-checking AutoIt scripts, real
console output on x86 and x64, and an explicit list of limits. Nothing is
published without being executed first.

## Series

### Audit of Official Includes

| # | Article | Companion folder | Status |
|---|---|---|---|
| 01 | [The Ghost of U+FAB1: Four Real Bugs in AutoIt's `_ArrayDelete`](T01_ArrayDelete/Article_01_ArrayDelete.md) | [`T01_ArrayDelete/`](T01_ArrayDelete/) | Published; autonomous v2 follow-up |
| 02 | Keyboard Blocked Until Reboot: An Audit of `WinAPISys.au3` | - | Planned |
| 03 | An Allocation Failure That Kills Your App: An Audit of `WinAPIMem.au3` | - | Planned |

## Conventions

- **English, ASCII** source, comments, and console output.
- **AutoIt 3.3.18**, verified with `Au3Check -d`, `AutoIt3.exe` (x86), and `AutoIt3_x64.exe` (x64).
- Every number quoted in an article comes from a script in the same folder.
- Article 01 has a published hybrid flag/bitmask replacement and an autonomous
  v2 follow-up (`ArrayDeleteEx_v2.au3`) with its own model, differential, and
  self-test suites. The v2 follow-up is separate from the published hybrid.
- Official includes are **never modified** in place; bugs are reproduced, documented, and proposed as separate patches.
- All scripts start with `Opt('MustDeclareVars', 1)`, release their resources, and report results through exit codes.

## Related repositories

- [Theorems](https://github.com/Numeric3/Theorems) - 80 computer-science theorems verified in AutoIt
- [AutoIt-Graphics](https://github.com/Numeric3/AutoIt-Graphics) - IWICImaging, D2DEx, DWriteEx, GfxEx
- [MediaFoundation](https://github.com/Numeric3/MediaFoundation) - read, write, and render media in pure AutoIt

## License

MIT - Copyright (c) 2026 Numeric1. See `LICENSE`.
