;============================================================================
; ArrayDeleteEx.au3 - drop-in replacement for _ArrayDelete that never
; writes a sentinel into user data.
;
; Supports 1D and 2D arrays, both documented $vRange forms (range string and
; 1D array with the count in [0]), duplicates in any order, and the @error
; contract of the official _ArrayDelete (1..5).
;
; Usage : AutoIt3.exe ArrayDeleteEx.au3   (runs the self-test)
; Author: Numeric1
;============================================================================
Opt('MustDeclareVars', 1)
#include <Array.au3>

;============================================================================
; _ArrayDeleteEx
;   Deletes the rows described by $vRange from $aArray without using a sentinel
;   value inside the data. A parallel flag array marks rows; duplicates are
;   idempotent and ReDim uses the real number of kept rows.
;   Returns the new size, or -1 with @error = 1..5 (same codes as _ArrayDelete).
;============================================================================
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

;--- Self-test ----------------------------------------------------------------
Local $bPassed = True

; Bug 1: duplicate index in a range string (official: 4 rows instead of 5)
Local $a1[6] = [10, 11, 12, 13, 14, 15]
Local $n = _ArrayDeleteEx($a1, '1;1')
ConsoleWrite('case 1: n=' & $n & ' -> ' & _ArrayToString($a1, ',') & @CRLF)
If $n <> 5 Or _ArrayToString($a1, ',') <> '10,12,13,14,15' Then $bPassed = False

; Bug 1 (array form): [0] is the count, index 1 repeated
Local $a2[6] = [10, 11, 12, 13, 14, 15]
Local $aDel[3] = [2, 1, 1]
$n = _ArrayDeleteEx($a2, $aDel)
ConsoleWrite('case 2: n=' & $n & ' -> ' & _ArrayToString($a2, ',') & @CRLF)
If $n <> 5 Or _ArrayToString($a2, ',') <> '10,12,13,14,15' Then $bPassed = False

; Bug 1 (unsorted string)
Local $a3[6] = [10, 11, 12, 13, 14, 15]
$n = _ArrayDeleteEx($a3, '3;1;1')
ConsoleWrite('case 3: n=' & $n & ' -> ' & _ArrayToString($a3, ',') & @CRLF)
If $n <> 4 Or _ArrayToString($a3, ',') <> '10,12,14,15' Then $bPassed = False

; Bug 2: data equal to the official sentinel U+FAB1 (1D)
Local $a4[4] = [1, ChrW(0xFAB1), 3, 4]
$n = _ArrayDeleteEx($a4, '2')
ConsoleWrite('case 4: n=' & $n & ' -> ' & _ArrayToString($a4, ',') & @CRLF)
If $n <> 3 Or $a4[1] <> ChrW(0xFAB1) Then $bPassed = False

; Bug 2: data equal to the official sentinel in column 0 of a 2D array
Local $a5[4][2] = [['a', 1], [ChrW(0xFAB1), 2], ['c', 3], ['d', 4]]
$n = _ArrayDeleteEx($a5, '2')
ConsoleWrite('case 5: n=' & $n & ' -> ' & _ArrayToString($a5, ',', 0, -1, @TAB) & @CRLF)
If $n <> 3 Or $a5[0][0] <> 'a' Or $a5[1][0] <> ChrW(0xFAB1) Or $a5[2][0] <> 'd' Then $bPassed = False

; Documented array form: [0] is the count, so [3,5,11,13] removes rows 5, 11, 13
Local $a6[25]
For $i = 0 To 24
	$a6[$i] = $i
Next
Local $aDoc[4] = [3, 5, 11, 13]
$n = _ArrayDeleteEx($a6, $aDoc)
ConsoleWrite('case 6: n=' & $n & ' -> ' & _ArrayToString($a6, ',') & @CRLF)
If $n <> 22 Or StringInStr(',' & _ArrayToString($a6, ',') & ',', ',3,') = 0 Then $bPassed = False

; Error contract
Local $a7[3] = [7, 8, 9], $iErr
$n = _ArrayDeleteEx($a7, 'abc')
$iErr = @error
ConsoleWrite('case 7: n=' & $n & ' @error=' & $iErr & @CRLF)
If $n <> -1 Or $iErr <> 3 Then $bPassed = False
$n = _ArrayDeleteEx($a7, '9')
$iErr = @error
ConsoleWrite('case 8: n=' & $n & ' @error=' & $iErr & @CRLF)
If $n <> -1 Or $iErr <> 5 Then $bPassed = False
Local $a8[1]
$n = _ArrayDeleteEx($a8, $a8)
$iErr = @error
ConsoleWrite('case 9: n=' & $n & ' @error=' & $iErr & @CRLF)
If $n <> -1 Or $iErr <> 4 Then $bPassed = False

; Numeric strings in the index array (e.g. from StringSplit)
Local $a10[6] = [10, 11, 12, 13, 14, 15]
Local $aStrIdx[3] = [2, '1', '1']
$n = _ArrayDeleteEx($a10, $aStrIdx)
$iErr = @error
ConsoleWrite('case 10: n=' & $n & ' @error=' & $iErr & ' -> ' & _ArrayToString($a10, ',') & @CRLF)
If $n <> 5 Or $iErr <> 0 Or _ArrayToString($a10, ',') <> '10,12,13,14,15' Then $bPassed = False

; Bogus count [0] in the index array
Local $a11[4] = [1, 2, 3, 4]
Local $aBadCnt[3] = [9, 1, 2]
$n = _ArrayDeleteEx($a11, $aBadCnt)
$iErr = @error
ConsoleWrite('case 11: n=' & $n & ' @error=' & $iErr & @CRLF)
If $n <> -1 Or $iErr <> 4 Then $bPassed = False

; Reversed range is refused cleanly (official silently deletes index 0)
Local $a12[6] = [10, 11, 12, 13, 14, 15]
$n = _ArrayDeleteEx($a12, '5-3')
$iErr = @error
ConsoleWrite('case 12: n=' & $n & ' @error=' & $iErr & @CRLF)
If $n <> -1 Or $iErr <> 5 Then $bPassed = False

ConsoleWrite(($bPassed ? 'PASS' : 'FAIL') & @CRLF)
Exit ($bPassed ? 0 : 1)
