Opt('MustDeclareVars', 1)
#include <Array.au3>
#include 'ArrayDeleteEx_v2.au3'
Global Const $ARRAYDELETEEX_BITMASK_ABOVE = 2000000

;============================================================================
; Self-test - runs only when this file is executed directly.
;============================================================================
__ArrayDeleteEx_SelfTest()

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
