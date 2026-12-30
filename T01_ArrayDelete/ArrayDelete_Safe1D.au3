;============================================================================
; ArrayDelete_Safe1D.au3 - principle for a correct 1D deletion.
;
; A parallel flag array is used instead of writing a sentinel value into the
; data: marking the same index twice is idempotent, and no data value can ever
; be confused with a marker.
;
; Scope: 1D arrays, range string only ("i", "i-j", "i;j-..."). Not a full
; replacement for the official UDF (no 2D, no index-array form).
;
; Usage : AutoIt3.exe ArrayDelete_Safe1D.au3
; Exit  : 0 = all checks passed, 1 = at least one check failed
; Author: Numeric1
;============================================================================
Opt('MustDeclareVars', 1)
#include <Array.au3>

;============================================================================
; _ArrayDelete_Safe1D
;   Deletes the rows described by $sRange from 1D array $aArray.
;   Returns the new size, or -1 with @error = 3 (bad range) / 5 (out of bounds).
;============================================================================
Func _ArrayDelete_Safe1D(ByRef $aArray, $sRange)
    If Not IsArray($aArray) Then Return SetError(1, 0, -1)
    Local $iLast = UBound($aArray) - 1
    If $iLast < 0 Then Return 0

    Local $aMark[UBound($aArray)] ; one flag per row, data stays untouched
    Local $aParts = StringSplit(StringStripWS($sRange, 8), ';')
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

    Local $iKept = 0
    For $i = 0 To $iLast
        If $aMark[$i] = 0 Then
            If $i <> $iKept Then $aArray[$iKept] = $aArray[$i]
            $iKept += 1
        EndIf
    Next
    ReDim $aArray[$iKept] ; cut on the real number of kept rows
    Return $iKept
EndFunc   ;==>_ArrayDelete_Safe1D

;--- Self-test ----------------------------------------------------------------
Local $bPassed = True

Local $a1[6] = [10, 11, 12, 13, 14, 15]
Local $n = _ArrayDelete_Safe1D($a1, '1;1')
Local $sGot = _ArrayToString($a1, ',')
ConsoleWrite('case 1: n=' & $n & ' -> ' & $sGot & @CRLF)
If $n <> 5 Or $sGot <> '10,12,13,14,15' Then $bPassed = False

Local $a2[4] = [1, ChrW(0xFAB1), 3, 4]
$n = _ArrayDelete_Safe1D($a2, '2')
$sGot = _ArrayToString($a2, ',')
ConsoleWrite('case 2: n=' & $n & ' -> ' & $sGot & @CRLF)
If $n <> 3 Or $a2[1] <> ChrW(0xFAB1) Or $sGot <> '1,' & ChrW(0xFAB1) & ',4' Then $bPassed = False

Local $a3[6] = [10, 11, 12, 13, 14, 15]
$n = _ArrayDelete_Safe1D($a3, '1-3')
$sGot = _ArrayToString($a3, ',')
ConsoleWrite('case 3: n=' & $n & ' -> ' & $sGot & @CRLF)
If $n <> 3 Or $sGot <> '10,14,15' Then $bPassed = False

Local $a4[3] = [7, 8, 9]
$n = _ArrayDelete_Safe1D($a4, 'abc')
Local $iErr = @error
ConsoleWrite('case 4: n=' & $n & ' @error=' & $iErr & @CRLF)
If $n <> -1 Or $iErr <> 3 Then $bPassed = False

$n = _ArrayDelete_Safe1D($a4, '9')
$iErr = @error
ConsoleWrite('case 5: n=' & $n & ' @error=' & $iErr & @CRLF)
If $n <> -1 Or $iErr <> 5 Then $bPassed = False

ConsoleWrite(($bPassed ? 'PASS' : 'FAIL') & @CRLF)
Exit ($bPassed ? 0 : 1)
