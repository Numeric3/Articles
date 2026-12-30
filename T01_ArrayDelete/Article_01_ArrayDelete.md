# The Ghost of U+FAB1: Four Real Bugs in AutoIt's `_ArrayDelete`

*Article 1 of the "Audit of Official Includes" series*

| | |
|---|---|
| **Author** | Numeric1 (Kalilou Sagnon) |
| **Audited build** | AutoIt 3.3.18.0 (latest stable, released 7 September 2025), x86 and x64, Windows 10.0.19045 |
| **Reference files** | `Array.au3` (lines 398-480), `SQLite.au3` (lines 5, 31-32, 764, 783, 1024-1031), `AutoIt.chm` -> `_ArrayDelete.htm` |
| **Companion scripts** | `Report_ArrayDelete.au3`, `Verify_ExtraCases.au3`, `Probe_OfficialBugs.au3`, `ArrayDeleteEx.au3`, `Measure_SQLiteImpact.au3` |
| **Result** | 4 confirmed bugs, 1 misleading help example, 0 measured impact on `SQLite.au3` |

*Notation: `<U+FAB1>` in console output denotes the single character `ChrW(0xFAB1)`. It is written in ASCII here because some forums and editors replace the Private Use Area glyph with an unrelated character.*

---

## Your script did not crash. It lost data.

`@error` is `0`. `Au3Check` is clean. Nothing is printed, no dialog appears - and yet two elements have vanished from your array. The culprit is a function that thousands of AutoIt scripts call without a second thought: `_ArrayDelete`, from the official `Array.au3` include.

Before accusing anything, let us read the contract. From the official AutoIt 3.3.18 help (`AutoIt.chm`, `_ArrayDelete.htm`):

> **"In either case, the rows need not be in ascending order and can be duplicated."**

"Either case" means both accepted forms of `$vRange`: a range string such as `"0;11-15;24"`, and a 1D array of indices with the count in element `[0]`. **Duplicates are explicitly allowed by the documentation.**

Contract in hand, let us ask a simple question: does the function keep its promise?

---

## The crime scene

Thirty lines. No GUI, no DLL, no third-party dependency - only `<Array.au3>`:

```autoit
; Report_ArrayDelete.au3 (excerpt)
#include <Array.au3>

Local $iBugs = 0

; Bug 1: a repeated index must remove ONE element, as documented.
Local $aValues[6] = [10, 11, 12, 13, 14, 15]
Local $iSize = _ArrayDelete($aValues, '1;1')
If $iSize = 4 Then
    $iBugs += 1
    ConsoleWrite('BUG 1: _ArrayDelete($aValues, "1;1") returns ' & $iSize & _
        ' instead of 5 -> ' & _ArrayToString($aValues, ',') & @CRLF)
EndIf

; Bug 2: ChrW(0xFAB1) is the internal sentinel used by _ArrayDelete.
Local $aData[4] = [1, ChrW(0xFAB1), 3, 4]
$iSize = _ArrayDelete($aData, 2) ; remove value 3 only
If $aData[1] <> ChrW(0xFAB1) Then
    $iBugs += 1
    ConsoleWrite('BUG 2: data value ChrW(0xFAB1) at index 1 was removed too -> ' & _
        _ArrayToString($aData, ',') & @CRLF)
EndIf

ConsoleWrite(@CRLF & 'bugs confirmed: ' & $iBugs & ' (/2)' & @CRLF)
Exit $iBugs
```

Real output, identical on x86 and x64 (`Au3Check -d`: 0 error, 0 warning; exit code `2`):

```text
BUG 1: _ArrayDelete($aValues, "1;1") returns 4 instead of 5 -> 10,12,13,14
BUG 2: data value ChrW(0xFAB1) at index 1 was removed too -> 1,4,<U+FAB1>

bugs confirmed: 2 (/2)
```

In the first case we asked to delete **index 1 once** (`11`). The value `12` survived - but **`15` was lost**, because the array was cut one element too short. In the second case we asked to remove the value `3`: `3` was removed, our real data `<U+FAB1>` at index 1 was removed too, and the `<U+FAB1>` still visible at the end is the **sentinel left in slot 2** by the overly short `ReDim`.

---

## Autopsy

Everything happens between lines **398 and 480** of `Array.au3`. The design itself is clever:

1. Expand the requested range into a list of indices.
2. To avoid shifting the array on every deletion, **mark** the rows to remove by writing a sentinel character into them: `ChrW(0xFAB1)` (line **440** for 1D, line **458** for 2D).
3. Compact in a single pass, skipping entries equal to the sentinel (line **444**, or **462** for 2D), copying the rest to the left.
4. Truncate with `ReDim $aArray[$iDim_1 - $vRange[0] + 1]` (line **453**, or **473** for 2D).

Two independent flaws hide in this mechanism.

### Bug 1 - Counting labels instead of boxes

`$vRange` is a **list**, not a **set**. The string `"1;1"` expands to `[1, 1]` (lines 408-427). The marking loop writes the sentinel twice **into the same cell** - a no-op, since the cell is already marked. Compaction therefore skips **one** cell, exactly as promised.

But the `ReDim` subtracts `$vRange[0]`, which is **2**.

> It is like sticking two "discard" labels on the same box, then throwing away two boxes because you counted the labels.

The returned size (`4`) is even consistent with the damage. That is the worst part: nothing looks wrong from the outside.

This is not specific to the range-string form. Verified in `Verify_ExtraCases.au3`:

| Case | Call | Expected | Actual (`@error=0`) |
|---|---|---|---|
| Array form, `[0]` = count | `_ArrayDelete($aValues, [2,1,1])` | 5: `10,12,13,14,15` | **4: `10,12,13,14`** |
| Unsorted string with duplicate | `_ArrayDelete($b, "3;1;1")` | 4: `10,11,13,14,15` | **3: `10,12,14`** |

**Both documented input forms are affected.**

### Bug 2 - The password appears inside the text

`U+FAB1` lies in the Unicode *Private Use Area*. It is a perfectly legal character: a form field, an imported file, or arbitrary user text can contain it. Yet the function does not distinguish **"I put the marker here"** from **"this value happens to be U+FAB1"**: it tests equality with `==` (lines 444 and 462).

On `[1, <U+FAB1>, 3, 4]`, deleting index 2 (`3`):
- index 2 is marked by writing `ChrW(0xFAB1)` into slot 2,
- compaction skips index 1 (real data `<U+FAB1>`) **and** index 2 (the marker),
- it keeps `1` and `4` at slots 0 and 1, then `ReDim` to `4 - 1 = 3` -> `[1, 4, <U+FAB1>]`.

The `3` is gone, our real `<U+FAB1>` is gone, and the `<U+FAB1>` visible at index 2 is the **sentinel left over** from the marked slot. The size is right. **No error, no warning.**

Nor is 1D the only victim: in 2D, the marker is written to **column 0** (line 458, tested at line 462). Verified on `[["a",1], [<U+FAB1>,2], ["c",3], ["d",4]]` while deleting index 2:

```text
ret=3 @error=0 -> a,1	d,4	<U+FAB1>,3
```

Row `["c",3]` vanished; the `<U+FAB1>` sentinel was left in the trailing row. Any 2D table whose first column holds arbitrary strings is exposed.

The general lesson outlives AutoIt: **a sentinel drawn from the space of possible values is never a sentinel.** It is the same reflex that forbids `0xFFFFFFFF` as an "impossible" 32-bit register value, or `""` as an "absent" text field.

---

## Bugs 3 and 4 - range expansion and bounds check

Two more flaws follow directly from reading lines **414-433**, and both were confirmed by execution (`Probe_OfficialBugs.au3`).

### Bug 3 - A reversed range silently deletes index 0

At line **418**, `If Number($aSplit_2[2]) >= Number($aSplit_2[1])` skips a reversed range such as `'5-3'`. `$vRange` stays `''`; line **427** turns it into `[""]`; line **431** converts `Number('')` to `0`. The bounds check at line **433** passes, and **index 0 is deleted with `@error = 0`**:

```text
reversed 5-3: ret=5 @error=0 -> 11,12,13,14,15
```

A simple typo in the order of two bounds erases the first row without any warning.

### Bug 4 - Unsorted indices bypass the bounds check and crash

Line **433** checks only `$vRange[1]` (first entry) and `$vRange[$vRange[0]]` (last entry). On a 5-element array, `'7;2'` passes: `7 < 0` is false, `2 > 4` is false. Line **440** then writes `$aArray[7] = ChrW(0xFAB1)` out of bounds and AutoIt shows a **blocking runtime error** instead of `@error = 5`:

```text
"Array.au3" (440) : ==> Array variable has incorrect number of subscripts
or subscript dimension range exceeded.:
$aArray[$vRange[$i]] = ChrW(0xFAB1)
```

Run `Probe_OfficialBugs.au3 4` only under a watchdog: it blocks on the AutoIt error dialog.

---

## A misleading help example

The help states that the 1D-array form uses "a count in the [0] element", and the implementation follows that rule (lines 402-432). The example on the very same help page is therefore **correct but easy to misread**:

```autoit
Local $aDel[4] = [3, 5, 11, 13]
_ArrayDelete($aArray, $aDel)
```

`[0] = 3` means **"3 deletions"**, not a row index: the rows actually removed are `5`, `11`, and `13`. Measured on `[0..24]`:

```text
ret=22 @error=0 -> 0,1,2,3,4,6,7,8,9,10,12,14,15,16,17,18,19,20,21,22,23,24
```

Row `3` is still there.

---

## Scope: who is actually affected? A measurement on `SQLite.au3`

A credible audit states not only what breaks, but also what does **not**. I searched the official includes: `SQLite.au3` includes `Array.au3` (line 5) and calls `_ArrayDelete` **exactly once**, at line **1030**:

```autoit
Func __SQLite_hDel(ByRef $ahLists, $hGeneric)      ; line 1028
    Local $iElement = _ArraySearch($ahLists, $hGeneric)
    If $iElement > 0 Then _ArrayDelete($ahLists, $iElement)   ; line 1030
EndFunc
```

It is called from `_SQLite_Close` (line 764) for `$__g_ahDBs_SQLite`, and at line 783 for `$__g_ahQuerys_SQLite`. Both lists are initialized with a reserved `[0] = ''` slot (lines 31-32) and filled by `_ArrayAdd` (lines 283, 674) with **numeric `ptr` handles**.

| Flaw in `_ArrayDelete` | Why `SQLite.au3` is immune |
|---|---|
| Duplicate indices | `$vRange` is a **single scalar integer** returned by `_ArraySearch`, never a string or array. `$vRange[0]` is always `1`. |
| `U+FAB1` sentinel collision | The function writes the **string** `<U+FAB1>` and compares with `==`. A numeric handle (`0x01117E48`) can never equal that string. |

Measured with `Measure_SQLiteImpact.au3` against a reference model:

```text
=== 1. Real SQLite handles ===
sqlite3.dll: 3.42.0
opened: 10 handles, e.g. 0x01117E48
remaining: 5 / model: 5
identical to model: True
=== 2. Synthetic pointers (20 -> 10) ===
remaining: 10 / model: 10
identical to model: True
=== 3. Artificial U+FAB1 collision ===
before=4 after=3 -> 268435456,805306368,<U+FAB1>
PASS
```

On x64, section 1 is skipped cleanly (`sqlite3_x64.dll` is not installed on this machine); sections 2 and 3 pass identically. Section 3 shows the theoretical failure mode **only when a `U+FAB1` string is artificially injected into the handle list** - which `SQLite.au3` never does.

One extra check, to avoid a false positive: `If $iElement > 0` at line 1030 is **not** a bug. Because index `0` is reserved for `''`, real handles always begin at index `1`. Verified: adding one handle yields `_ArraySearch = 1`, and `__SQLite_hDel` removes it correctly.

**Measured impact on `SQLite.au3`: 0.** The danger is real for arrays of **user data** (strings, duplicate range specifications), not for arrays of **numeric handles deleted one at a time**.

---

## The fix: `_ArrayDeleteEx`

The repair fits one idea: **never write into the data**. Keep a parallel flag array; marking the same row twice is idempotent, and no user value can ever be confused with a marker. `_ArrayDeleteEx(ByRef $aArray, $vRange)` is a complete replacement: 1D and 2D, both documented `$vRange` forms, the same `@error` contract 1..5, and the documented array form where `[0]` is the count.

The core of `ArrayDeleteEx.au3`:

```autoit
Func _ArrayDeleteEx(ByRef $aArray, $vRange)
    If Not IsArray($aArray) Then Return SetError(1, 0, -1)
    Local $iDims = UBound($aArray, 0)
    If $iDims > 2 Then Return SetError(2, 0, -1)
    Local $n = UBound($aArray), $iCols = ($iDims = 2) ? UBound($aArray, 2) : 0
    Local $iLast = $n - 1
    Local $aMark[$n] ; one flag per row: user data is never modified

    ;--- Expand $vRange into the flag array ------------------------------------
    If IsArray($vRange) Then
        If UBound($vRange, 0) <> 1 Or UBound($vRange) < 2 Then Return SetError(4, 0, -1)
        If $vRange[0] < 0 Or $vRange[0] > UBound($vRange) - 1 Then Return SetError(4, 0, -1)
        Local $vIdx
        For $k = 1 To $vRange[0]
            $vIdx = $vRange[$k]
            ; accept numeric strings, e.g. from StringSplit
            If IsString($vIdx) And StringRegExp(StringStripWS($vIdx, 3), '^\d+$') Then $vIdx = Number($vIdx)
            If Not IsNumber($vIdx) Or Int($vIdx) <> $vIdx Then Return SetError(3, 0, -1)
            If $vIdx < 0 Or $vIdx > $iLast Then Return SetError(5, 0, -1)
            $aMark[$vIdx] = 1
        Next
    Else
        Local $sRange = StringStripWS(String($vRange), 8)
        If $sRange = '' Then Return SetError(3, 0, -1)
        Local $aParts = StringSplit($sRange, ';')
        Local $aBounds, $iFrom, $iTo, $i
        For $p = 1 To $aParts[0]
            If Not StringRegExp($aParts[$p], '^\d+(-\d+)?$') Then Return SetError(3, 0, -1)
            $aBounds = StringSplit($aParts[$p], '-')
            $iFrom = Number($aBounds[1])
            $iTo = ($aBounds[0] = 2) ? Number($aBounds[2]) : $iFrom
            If $iFrom < 0 Or $iTo > $iLast Or $iTo < $iFrom Then Return SetError(5, 0, -1)
            For $i = $iFrom To $iTo
                $aMark[$i] = 1 ; marking twice counts as one deletion
            Next
        Next
    EndIf

    ;--- Compact once, then cut on the real number of kept rows ----------------
    Local $iKept = 0, $c
    If $iDims = 1 Then
        For $i = 0 To $iLast
            If $aMark[$i] = 0 Then
                If $i <> $iKept Then $aArray[$iKept] = $aArray[$i]
                $iKept += 1
            EndIf
        Next
        ReDim $aArray[$iKept]
    Else
        For $i = 0 To $iLast
            If $aMark[$i] = 0 Then
                If $i <> $iKept Then
                    For $c = 0 To $iCols - 1
                        $aArray[$iKept][$c] = $aArray[$i][$c]
                    Next
                EndIf
                $iKept += 1
            EndIf
        Next
        ReDim $aArray[$iKept][$iCols]
    EndIf
    Return $iKept
EndFunc   ;==>_ArrayDeleteEx
```

Self-test output, x86 and x64 (`Au3Check -d`: 0 error, 0 warning; exit `0`):

```text
case 1: n=5 -> 10,12,13,14,15
case 2: n=5 -> 10,12,13,14,15
case 3: n=4 -> 10,12,14,15
case 4: n=3 -> 1,<U+FAB1>,4
case 5: n=3 -> a,1	<U+FAB1>,2	d,4
case 6: n=22 -> 0,1,2,3,4,6,7,8,9,10,12,14,15,16,17,18,19,20,21,22,23,24
case 7: n=-1 @error=3
case 8: n=-1 @error=5
case 9: n=-1 @error=4
case 10: n=5 @error=0 -> 10,12,13,14,15
case 11: n=-1 @error=4
case 12: n=-1 @error=5
PASS
```

`10,12,13,14,15` despite `"1;1"` in both input forms. `1,<U+FAB1>,4` and `a,1 / <U+FAB1>,2 / d,4` with only the intended row removed. Two deliberate differences from the official UDF: a reversed range returns `@error = 5` instead of deleting index 0, and an unsorted out-of-bounds index returns `@error = 5` instead of crashing. Numeric strings are also accepted in the array form (e.g. from `StringSplit`).

---

## Verification ledger

Every number and every line of output in this article comes from one of the five companion scripts. All five are pure ASCII, English comments and English console output, `Opt('MustDeclareVars', 1)`, standard includes only.

| Script | Au3Check `-d` | x86 | x64 | Role |
|---|---|---|---|---|
| `Report_ArrayDelete.au3` | 0 error, 0 warning | exit `2` (2 bugs) | exit `2` (2 bugs) | Minimal reproduction |
| `Verify_ExtraCases.au3` | 0 error, 0 warning | `PASS`, exit `0` | `PASS`, exit `0` | Array form, unsorted range, 2D, help example |
| `Probe_OfficialBugs.au3` | 0 error, 0 warning | pass 3 confirmed; pass 4 blocking dialog | same | Bugs 3 and 4 |
| `ArrayDeleteEx.au3` | 0 error, 0 warning | `PASS`, exit `0` | `PASS`, exit `0` | Complete replacement + 12-case self-test |
| `Measure_SQLiteImpact.au3` | 0 error, 0 warning | `PASS`, exit `0` | `PASS`, exit `0` | Impact measurement on `SQLite.au3` |

### Functions and sources verified

| Function | Signature | Source |
|---|---|---|
| `_ArrayDelete` | `Func _ArrayDelete(ByRef $aArray, $vRange)` | `Array.au3:398` |
| `_ArrayAdd` | `Func _ArrayAdd(ByRef $aArray, $vValue, $iStart = 0, $sDelim_Item = "|", $sDelim_Row = @CRLF, $iForce = $ARRAYFILL_FORCE_DEFAULT)` | `Array.au3:77` |
| `_ArraySearch` | `Func _ArraySearch(Const ByRef $aArray, $vValue, $iStart = 0, $iEnd = 0, $iCase = 0, $iCompare = 0, $iForward = 1, $iSubItem = -1, $bRow = False)` | `Array.au3:992` |
| `_ArrayToString` | `Func _ArrayToString(Const ByRef $aArray, $sDelim_Col = "|", $iStart_Row = Default, $iEnd_Row = Default, $sDelim_Row = @CRLF, $iStart_Col = Default, $iEnd_Col = Default)` | `Array.au3:1678` |
| `__SQLite_hAdd` | `Func __SQLite_hAdd(ByRef $ahLists, $hGeneric)` | `SQLite.au3:1024` |
| `__SQLite_hDel` | `Func __SQLite_hDel(ByRef $ahLists, $hGeneric)` | `SQLite.au3:1028` |
| `_SQLite_Startup` | `Func _SQLite_Startup($sDll_Filename = "", $bUTF8ErrorMsg = False, $iForceLocal = 0, $hPrintCallback = $__g_hPrintCallback_SQLite, $bAutoItTypeConversion = False)` | `SQLite.au3:213` |
| `_SQLite_Open` | `Func _SQLite_Open($sDatabase_Filename = Default, $iAccessMode = Default, $iEncoding = Default, $bFKConstraints = Default)` | `SQLite.au3:261` |
| `_SQLite_Close` | `Func _SQLite_Close($hDB = -1)` | `SQLite.au3:755` |
| `_SQLite_Shutdown` | `Func _SQLite_Shutdown()` | `SQLite.au3:250` |
| `_SQLite_LibVersion` | `Func _SQLite_LibVersion()` | `SQLite.au3:414` |

---

## Limits and non-verified points

- `_ArrayDeleteEx` matches the documented contract of `_ArrayDelete`, including the array form where `[0]` is a count (so the official example `[3,5,11,13]` deletes rows 5, 11, and 13, not row 3). It is an independent replacement, not a patch applied to the installed `Array.au3`.
- No official include was modified. `IncludeX` is byte-identical to the installed AutoIt 3.3.18 includes; fixes for `WinAPIMem.au3` and `WinAPISys.au3` live in a separate submission package, while `_ArrayDelete` is documented here by reproduction only.
- Real SQLite handle testing ran on **x86 only** (`sqlite3.dll` 3.42.0); x64 lacks `sqlite3_x64.dll` on this machine, so section 1 of `Measure_SQLiteImpact.au3` is skipped there. The analysis of the four bugs does not depend on the DLL architecture.
- Other builds of AutoIt and other Windows versions were not tested.

---

## Next in the series

`_ArrayDelete` loses data without a sound. The next official include is more severe: in `WinAPISys.au3`, one function can **leave the keyboard and mouse blocked until a reboot** if your script stops at the wrong moment. Eight bugs, a clean unified diff, and a self-checking test that confirms all of them on x86 and x64.

**Next: *"Keyboard Blocked Until Reboot: An Audit of WinAPISys.au3"*.**

---

*Numeric1 - 2026 - Audited with AutoIt 3.3.18.0 - Companion scripts and reproduction logs published alongside this article.*
