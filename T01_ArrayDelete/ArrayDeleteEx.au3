;============================================================================
; ArrayDeleteEx.au3 - drop-in replacement for _ArrayDelete that never
; writes a sentinel into user data.
;
; Supports 1D and 2D arrays, both documented $vRange forms (range string and
; 1D array with the count in [0]), duplicates in any order, and the @error
; contract of the official _ArrayDelete (1..5).
;
; Storage strategy:
;   rows <= $ARRAYDELETEEX_BITMASK_ABOVE : flag array (fast for index lists)
;   rows >  $ARRAYDELETEEX_BITMASK_ABOVE : uint bitmask in a DllStruct
;                                          (1.25 MB for 10,000,000 rows)
;
; Usage : AutoIt3.exe ArrayDeleteEx.au3   (runs the self-test)
;         #include "ArrayDeleteEx.au3"     (only defines the functions)
; Author: Numeric1
;============================================================================
#include-once
Opt('MustDeclareVars', 1)
#include <Array.au3>

Global Const $ARRAYDELETEEX_BITMASK_ABOVE = 2000000

;============================================================================
; _ArrayDeleteEx
;   Deletes the rows described by $vRange from $aArray without using a sentinel
;   value inside the data. Duplicates are idempotent and ReDim uses the real
;   number of kept rows.
;   Returns the new size, or -1 with @error = 1..5 (same codes as _ArrayDelete).
;============================================================================
Func _ArrayDeleteEx(ByRef $aArray, $vRange)
	If Not IsArray($aArray) Then Return SetError(1, 0, -1)
	If UBound($aArray, 0) > 2 Then Return SetError(2, 0, -1)
	Local $iResult, $iError
	If UBound($aArray) > $ARRAYDELETEEX_BITMASK_ABOVE Then
		$iResult = __ArrayDeleteEx_Bitmask($aArray, $vRange)
	Else
		$iResult = __ArrayDeleteEx_Flag($aArray, $vRange)
	EndIf
	$iError = @error
	Return SetError($iError, 0, $iResult)
EndFunc   ;==>_ArrayDeleteEx

;============================================================================
; __ArrayDeleteEx_Flag - historical implementation: one flag per row.
;============================================================================
Func __ArrayDeleteEx_Flag(ByRef $aArray, $vRange)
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
EndFunc   ;==>__ArrayDeleteEx_Flag

;============================================================================
; __ArrayDeleteEx_Bitmask - one bit per row in a DllStruct of uint words.
;   Range strings mark whole words at once; compaction caches one word (32
;   rows) and skips zero words and full words.
;============================================================================
Func __ArrayDeleteEx_Bitmask(ByRef $aArray, $vRange)
	If Not IsArray($aArray) Then Return SetError(1, 0, -1)
	Local $iDims = UBound($aArray, 0)
	If $iDims > 2 Then Return SetError(2, 0, -1)
	Local $n = UBound($aArray), $iCols = ($iDims = 2) ? UBound($aArray, 2) : 0
	Local $iLast = $n - 1
	Local $iWords = Ceiling($n / 32)
	Local $aMask[32], $aFromMask[32], $aToMask[32], $b
	For $b = 0 To 31
		$aMask[$b] = BitShift(1, -$b)
	Next
	$aToMask[0] = $aMask[0]
	For $b = 1 To 31
		$aToMask[$b] = BitOR($aToMask[$b - 1], $aMask[$b])
	Next
	$aFromMask[31] = $aMask[31]
	For $b = 30 To 0 Step -1
		$aFromMask[$b] = BitOR($aFromMask[$b + 1], $aMask[$b])
	Next
	Local $tBits = DllStructCreate('uint array[' & $iWords & ']')

	;--- Expand $vRange into the bitmask ---------------------------------------
	If IsArray($vRange) Then
		If UBound($vRange, 0) <> 1 Or UBound($vRange) < 2 Then Return SetError(4, 0, -1)
		If $vRange[0] < 0 Or $vRange[0] > UBound($vRange) - 1 Then Return SetError(4, 0, -1)
		Local $vIdx, $w, $bit
		For $k = 1 To $vRange[0]
			$vIdx = $vRange[$k]
			If IsString($vIdx) And StringRegExp(StringStripWS($vIdx, 3), '^\d+$') Then $vIdx = Number($vIdx)
			If Not IsNumber($vIdx) Or Int($vIdx) <> $vIdx Then Return SetError(3, 0, -1)
			If $vIdx < 0 Or $vIdx > $iLast Then Return SetError(5, 0, -1)
			$w = BitShift($vIdx, 5)
			$bit = BitAND($vIdx, 31)
			; DllStruct elements are 1-based: word 0 is element 1
			DllStructSetData($tBits, 1, BitOR(DllStructGetData($tBits, 1, $w + 1), $aMask[$bit]), $w + 1)
		Next
	Else
		Local $sRange = StringStripWS(String($vRange), 8)
		If $sRange = '' Then Return SetError(3, 0, -1)
		Local $aParts = StringSplit($sRange, ';')
		Local $aBounds, $iFrom, $iTo, $j, $wFrom, $wTo, $bFrom, $bTo
		For $p = 1 To $aParts[0]
			If Not StringRegExp($aParts[$p], '^\d+(-\d+)?$') Then Return SetError(3, 0, -1)
			$aBounds = StringSplit($aParts[$p], '-')
			$iFrom = Number($aBounds[1])
			$iTo = ($aBounds[0] = 2) ? Number($aBounds[2]) : $iFrom
			If $iFrom < 0 Or $iTo > $iLast Or $iTo < $iFrom Then Return SetError(5, 0, -1)
			$wFrom = BitShift($iFrom, 5)
			$bFrom = BitAND($iFrom, 31)
			$wTo = BitShift($iTo, 5)
			$bTo = BitAND($iTo, 31)
			If $wFrom = $wTo Then
				DllStructSetData($tBits, 1, BitOR(DllStructGetData($tBits, 1, $wFrom + 1), BitAND($aFromMask[$bFrom], $aToMask[$bTo])), $wFrom + 1)
			Else
				DllStructSetData($tBits, 1, BitOR(DllStructGetData($tBits, 1, $wFrom + 1), $aFromMask[$bFrom]), $wFrom + 1)
				For $j = $wFrom + 1 To $wTo - 1
					DllStructSetData($tBits, 1, -1, $j + 1)
				Next
				DllStructSetData($tBits, 1, BitOR(DllStructGetData($tBits, 1, $wTo + 1), $aToMask[$bTo]), $wTo + 1)
			EndIf
		Next
	EndIf

	;--- Compact using one cached word per 32 rows ------------------------------
	Local $iKept = 0, $w2, $iWord, $iBase, $iEnd, $i, $c
	For $w2 = 0 To $iWords - 1
		$iWord = DllStructGetData($tBits, 1, $w2 + 1)
		$iBase = BitShift($w2, -5)
		$iEnd = $iBase + 31
		If $iEnd > $iLast Then $iEnd = $iLast
		If $iWord = 0 Then
			If $iKept = $iBase Then
				$iKept = $iEnd + 1
			ElseIf $iDims = 1 Then
				For $i = $iBase To $iEnd
					$aArray[$iKept] = $aArray[$i]
					$iKept += 1
				Next
			Else
				For $i = $iBase To $iEnd
					For $c = 0 To $iCols - 1
						$aArray[$iKept][$c] = $aArray[$i][$c]
					Next
					$iKept += 1
				Next
			EndIf
		ElseIf $iWord = 4294967295 Then
			; every row of this word is deleted
		ElseIf $iDims = 1 Then
			$b = 0
			For $i = $iBase To $iEnd
				If BitAND($iWord, $aMask[$b]) = 0 Then
					If $i <> $iKept Then $aArray[$iKept] = $aArray[$i]
					$iKept += 1
				EndIf
				$b += 1
			Next
		Else
			$b = 0
			For $i = $iBase To $iEnd
				If BitAND($iWord, $aMask[$b]) = 0 Then
					If $i <> $iKept Then
						For $c = 0 To $iCols - 1
							$aArray[$iKept][$c] = $aArray[$i][$c]
						Next
					EndIf
					$iKept += 1
				EndIf
				$b += 1
			Next
		EndIf
	Next
	If $iDims = 1 Then
		ReDim $aArray[$iKept]
	Else
		ReDim $aArray[$iKept][$iCols]
	EndIf
	Return $iKept
EndFunc   ;==>__ArrayDeleteEx_Bitmask

;============================================================================
; Self-test - runs only when this file is executed directly.
;============================================================================
If StringLower(@ScriptName) = 'arraydeleteex.au3' Then __ArrayDeleteEx_SelfTest()

Func __ArrayDeleteEx_SelfTest()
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

	;--- Direct bitmask-path checks (same contract, small arrays) ----------------
	Local $m1[6] = [10, 11, 12, 13, 14, 15]
	$n = __ArrayDeleteEx_Bitmask($m1, '1;1')
	ConsoleWrite('mask 1: n=' & $n & ' -> ' & _ArrayToString($m1, ',') & @CRLF)
	If $n <> 5 Or _ArrayToString($m1, ',') <> '10,12,13,14,15' Then $bPassed = False

	Local $m2[4][2] = [['a', 1], [ChrW(0xFAB1), 2], ['c', 3], ['d', 4]]
	$n = __ArrayDeleteEx_Bitmask($m2, '2')
	ConsoleWrite('mask 2: n=' & $n & ' -> ' & _ArrayToString($m2, ',', 0, -1, @TAB) & @CRLF)
	If $n <> 3 Or $m2[0][0] <> 'a' Or $m2[1][0] <> ChrW(0xFAB1) Or $m2[2][0] <> 'd' Then $bPassed = False

	; 65 rows: cross-word range touching bits 31, 32, 63 and 64
	Local $m3[65]
	For $i = 0 To 64
		$m3[$i] = $i
	Next
	$n = __ArrayDeleteEx_Bitmask($m3, '31;32;63-64')
	ConsoleWrite('mask 3: n=' & $n & ' first=' & $m3[0] & ' last=' & $m3[$n - 1] & ' at31=' & $m3[31] & @CRLF)
	If $n <> 61 Or $m3[0] <> 0 Or $m3[UBound($m3) - 1] <> 62 Or $m3[31] <> 33 Then $bPassed = False

	; 2D range across a word boundary: 70 rows, delete 30-40, row 41 moves to 30
	Local $m4[70][2]
	For $i = 0 To 69
		$m4[$i][0] = $i
		$m4[$i][1] = 'r' & $i
	Next
	$n = __ArrayDeleteEx_Bitmask($m4, '30-40')
	ConsoleWrite('mask 4: n=' & $n & ' at30=' & $m4[30][0] & ',' & $m4[30][1] & ' last=' & $m4[$n - 1][0] & @CRLF)
	If $n <> 59 Or $m4[30][0] <> 41 Or $m4[30][1] <> 'r41' Or $m4[58][0] <> 69 Then $bPassed = False

	; Delete every row (all words become 0xFFFFFFFF, last word stays partial)
	Local $m5[65]
	For $i = 0 To 64
		$m5[$i] = $i
	Next
	$n = __ArrayDeleteEx_Bitmask($m5, '0-64')
	ConsoleWrite('mask 5: n=' & $n & ' UBound=' & UBound($m5) & @CRLF)
	If $n <> 0 Or UBound($m5) <> 0 Then $bPassed = False

	; Numeric strings in the index array, duplicated
	Local $m6[6] = [10, 11, 12, 13, 14, 15]
	Local $mStrIdx[3] = [2, '1', '1']
	$n = __ArrayDeleteEx_Bitmask($m6, $mStrIdx)
	$iErr = @error
	ConsoleWrite('mask 6: n=' & $n & ' @error=' & $iErr & ' -> ' & _ArrayToString($m6, ',') & @CRLF)
	If $n <> 5 Or $iErr <> 0 Or _ArrayToString($m6, ',') <> '10,12,13,14,15' Then $bPassed = False

	; Empty row set (count 0) on a zero-length array
	Local $mZero[0], $mNone[2] = [0, 0]
	$n = __ArrayDeleteEx_Bitmask($mZero, $mNone)
	$iErr = @error
	ConsoleWrite('mask 7: n=' & $n & ' @error=' & $iErr & ' UBound=' & UBound($mZero) & @CRLF)
	If $n <> 0 Or $iErr <> 0 Or UBound($mZero) <> 0 Then $bPassed = False

	; Error contract of the bitmask path: @error 1..5
	Local $mBadType = 'not an array', $m3D[2][2][2], $mErr[3] = [7, 8, 9]
	$n = __ArrayDeleteEx_Bitmask($mBadType, '0')
	$iErr = @error
	ConsoleWrite('mask 8: n=' & $n & ' @error=' & $iErr & @CRLF)
	If $n <> -1 Or $iErr <> 1 Then $bPassed = False
	$n = __ArrayDeleteEx_Bitmask($m3D, '0')
	$iErr = @error
	ConsoleWrite('mask 9: n=' & $n & ' @error=' & $iErr & @CRLF)
	If $n <> -1 Or $iErr <> 2 Then $bPassed = False
	$n = __ArrayDeleteEx_Bitmask($mErr, 'abc')
	$iErr = @error
	ConsoleWrite('mask 10: n=' & $n & ' @error=' & $iErr & @CRLF)
	If $n <> -1 Or $iErr <> 3 Then $bPassed = False
	Local $mSmall[1]
	$n = __ArrayDeleteEx_Bitmask($mSmall, $mSmall)
	$iErr = @error
	ConsoleWrite('mask 11: n=' & $n & ' @error=' & $iErr & @CRLF)
	If $n <> -1 Or $iErr <> 4 Then $bPassed = False
	$n = __ArrayDeleteEx_Bitmask($mErr, '5-3')
	$iErr = @error
	ConsoleWrite('mask 12: n=' & $n & ' @error=' & $iErr & @CRLF)
	If $n <> -1 Or $iErr <> 5 Then $bPassed = False

	; Public dispatcher above the threshold takes the bitmask branch
	Local $mBig[$ARRAYDELETEEX_BITMASK_ABOVE + 1], $iLastBig = $ARRAYDELETEEX_BITMASK_ABOVE
	$mBig[0] = 11
	$mBig[$iLastBig - 1] = 77
	$mBig[$iLastBig] = 99
	$n = _ArrayDeleteEx($mBig, String($iLastBig))
	$iErr = @error
	ConsoleWrite('mask 13: n=' & $n & ' @error=' & $iErr & ' UBound=' & UBound($mBig) & ' first=' & $mBig[0] & ' last=' & $mBig[UBound($mBig) - 1] & @CRLF)
	If $n <> $iLastBig Or $iErr <> 0 Or UBound($mBig) <> $iLastBig Or $mBig[0] <> 11 Or $mBig[$iLastBig - 1] <> 77 Then $bPassed = False

	ConsoleWrite(($bPassed ? 'PASS' : 'FAIL') & @CRLF)
	Exit ($bPassed ? 0 : 1)
EndFunc   ;==>__ArrayDeleteEx_SelfTest
