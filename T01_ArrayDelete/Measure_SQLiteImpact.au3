;============================================================================
; Measure_SQLiteImpact.au3 - does the _ArrayDelete bug affect SQLite.au3?
;
; SQLite.au3 calls _ArrayDelete once, in __SQLite_hDel (line 1030), with a
; single scalar index returned by _ArraySearch. Its handle lists hold numeric
; pointers, never Unicode strings. This script measures the result against a
; reference model on real SQLite handles and on synthetic pointers.
;
; Usage : AutoIt3.exe Measure_SQLiteImpact.au3
; Exit  : 0 = all checks passed, 1 = at least one check failed
; Author: Numeric1
;============================================================================
Opt('MustDeclareVars', 1)
#include <Array.au3>
#include <SQLite.au3>

Local $bPassed = True

;--- 1. Real SQLite database handles (needs sqlite3.dll / sqlite3_x64.dll) -----
ConsoleWrite('=== 1. Real SQLite handles ===' & @CRLF)
Local $i = 0, $bSame = False
_SQLite_Startup()
If @error Then
    ConsoleWrite('SKIP: sqlite3 DLL unavailable for this architecture (@error=' & @error & ')' & @CRLF)
Else
    ConsoleWrite('sqlite3.dll: ' & _SQLite_LibVersion() & @CRLF)
    Local $ahDBs[1], $aRef[1], $hDB
    For $i = 1 To 10
        $hDB = _SQLite_Open()
        __SQLite_hAdd($ahDBs, $hDB)
        _ArrayAdd($aRef, $hDB)
    Next
    ConsoleWrite('opened: ' & (UBound($ahDBs) - 1) & ' handles, e.g. 0x' & Hex($ahDBs[1], 8) & @CRLF)

    ; Delete 5 handles in a shuffled order; compare with the reference model.
    Local $aKill[5] = [$aRef[8], $aRef[2], $aRef[9], $aRef[5], $aRef[3]]
    For $i = 0 To 4
        __SQLite_hDel($ahDBs, $aKill[$i])
        _ArrayDelete($aRef, _ArraySearch($aRef, $aKill[$i]))
        _SQLite_Close($aKill[$i])
    Next
    $bSame = (_ArrayToString($ahDBs, ',') = _ArrayToString($aRef, ','))
    ConsoleWrite('remaining: ' & (UBound($ahDBs) - 1) & ' / model: ' & (UBound($aRef) - 1) & @CRLF)
    ConsoleWrite('identical to model: ' & $bSame & @CRLF)
    If Not $bSame Or UBound($ahDBs) <> 6 Then $bPassed = False

    For $i = 1 To UBound($ahDBs) - 1
        _SQLite_Close($ahDBs[$i])
    Next
    _SQLite_Shutdown()
EndIf

;--- 2. Synthetic pointer-like values ----------------------------------------
ConsoleWrite('=== 2. Synthetic pointers (20 -> 10) ===' & @CRLF)
Local $ahPtr[1], $aModel[1]
For $i = 1 To 20
    Local $vPtr = 0x10000000 + $i * 0x1000
    __SQLite_hAdd($ahPtr, $vPtr)
    _ArrayAdd($aModel, $vPtr)
Next

Local $aOrder[10] = [17, 3, 9, 1, 20, 12, 6, 15, 2, 11]
Local $aTargets[10]
For $i = 0 To 9
    $aTargets[$i] = $aModel[$aOrder[$i]]
Next
For $i = 0 To 9
    __SQLite_hDel($ahPtr, $aTargets[$i])
    _ArrayDelete($aModel, _ArraySearch($aModel, $aTargets[$i]))
Next
$bSame = (_ArrayToString($ahPtr, ',') = _ArrayToString($aModel, ','))
ConsoleWrite('remaining: ' & (UBound($ahPtr) - 1) & ' / model: ' & (UBound($aModel) - 1) & @CRLF)
ConsoleWrite('identical to model: ' & $bSame & @CRLF)
If Not $bSame Or UBound($ahPtr) <> 11 Then $bPassed = False

;--- 3. Artificial sentinel collision (shows the theoretical failure mode) ---
ConsoleWrite('=== 3. Artificial U+FAB1 collision ===' & @CRLF)
Local $ahColl[4] = [0x10000000, ChrW(0xFAB1), 0x20000000, 0x30000000]
Local $iBefore = UBound($ahColl)
__SQLite_hDel($ahColl, 0x20000000)
ConsoleWrite('before=' & $iBefore & ' after=' & UBound($ahColl) & _
    ' -> ' & _ArrayToString($ahColl, ',') & @CRLF)
If UBound($ahColl) <> 3 Or $ahColl[2] <> ChrW(0xFAB1) Then $bPassed = False

ConsoleWrite(($bPassed ? 'PASS' : 'FAIL') & @CRLF)
Exit ($bPassed ? 0 : 1)
