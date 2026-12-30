;============================================================================
; Test_ArrayDeleteExMask.au3 - differential + exhaustive tests for _ArrayDeleteExMask
; against the flag-array reference implementation. Author: Numeric1
;============================================================================
Opt('MustDeclareVars', 1)
#include <Array.au3>
#include "ArrayDeleteExMask.au3"

Func _ArrayDeleteExFlag(ByRef $aArray, $vRange)
	If Not IsArray($aArray) Then Return SetError(1, 0, -1)
	Local $iDims = UBound($aArray, 0)
	If $iDims > 2 Then Return SetError(2, 0, -1)
	Local $n = UBound($aArray), $iCols = ($iDims = 2) ? UBound($aArray, 2) : 0
	Local $iLast = $n - 1
	Local $aMark[$n]
	If IsArray($vRange) Then
		If UBound($vRange, 0) <> 1 Or UBound($vRange) < 2 Then Return SetError(4, 0, -1)
		If $vRange[0] < 0 Or $vRange[0] > UBound($vRange) - 1 Then Return SetError(4, 0, -1)
		Local $vIdx
		For $k = 1 To $vRange[0]
			$vIdx = $vRange[$k]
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
				$aMark[$i] = 1
			Next
		Next
	EndIf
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
EndFunc

; deterministic RNG (xorshift-like LCG)
Global $gSeed = 987654321
Func RndInt($n)
	$gSeed = Mod($gSeed * 1103515245 + 12345, 2147483648)
	Return Mod(Int($gSeed / 65536), $n)
EndFunc

Global $gFails = 0, $gCases = 0

Func Compare1D($arr, $range, $label)
	Local $a1 = $arr, $a2 = $arr
	Local $r1 = _ArrayDeleteExFlag($a1, $range)
	Local $e1 = @error
	Local $r2 = _ArrayDeleteExMask($a2, $range)
	Local $e2 = @error
	$gCases += 1
	Local $ok = ($r1 = $r2 And $e1 = $e2 And UBound($a1) = UBound($a2))
	If $ok Then
		For $i = 0 To UBound($a1) - 1
			If $a1[$i] <> $a2[$i] Then
				$ok = False
				ExitLoop
			EndIf
		Next
	EndIf
	If Not $ok Then
		$gFails += 1
		If $gFails <= 10 Then
			ConsoleWrite('FAIL ' & $label & ' r1=' & $r1 & ' e1=' & $e1 & ' r2=' & $r2 & ' e2=' & $e2 & @CRLF)
		EndIf
	EndIf
EndFunc

Func Compare2D($arr, $range, $label)
	Local $a1 = $arr, $a2 = $arr
	Local $r1 = _ArrayDeleteExFlag($a1, $range)
	Local $e1 = @error
	Local $r2 = _ArrayDeleteExMask($a2, $range)
	Local $e2 = @error
	$gCases += 1
	Local $ok = ($r1 = $r2 And $e1 = $e2 And UBound($a1) = UBound($a2))
	If $ok Then
		For $i = 0 To UBound($a1) - 1
			For $c = 0 To UBound($a1, 2) - 1
				If $a1[$i][$c] <> $a2[$i][$c] Then
					$ok = False
					ExitLoop 2
				EndIf
			Next
		Next
	EndIf
	If Not $ok Then
		$gFails += 1
		If $gFails <= 10 Then ConsoleWrite('FAIL2D ' & $label & ' r1=' & $r1 & ' e1=' & $e1 & ' r2=' & $r2 & ' e2=' & $e2 & @CRLF)
	EndIf
EndFunc

;--- 1. Targeted boundary cases ---------------------------------------------
Local $aN[11] = [1, 2, 31, 32, 33, 63, 64, 65, 96, 97, 130]
For $ni = 0 To UBound($aN) - 1
	Local $n = $aN[$ni], $base[$n]
	For $i = 0 To $n - 1
		$base[$i] = 'v' & $i
	Next
	Compare1D($base, '0', 'first-n' & $n)
	Compare1D($base, String($n - 1), 'last-n' & $n)
	Compare1D($base, '0-' & ($n - 1), 'all-n' & $n)
	Compare1D($base, '0;' & ($n - 1), 'ends-n' & $n)
	If $n > 32 Then
		Compare1D($base, '31', 'bit31-n' & $n)
		Compare1D($base, '32', 'bit32-n' & $n)
		Compare1D($base, '30-33', 'cross30-33-n' & $n)
		Compare1D($base, '31-32', 'cross31-32-n' & $n)
	EndIf
	If $n > 64 Then
		Compare1D($base, '63', 'bit63-n' & $n)
		Compare1D($base, '62-65', 'cross62-65-n' & $n)
	EndIf
	Compare1D($base, '0;0;1;1;' & ($n - 1) & ';' & ($n - 1), 'dups-n' & $n)
Next

;--- 2. Exhaustive single-range masking check -------------------------------
Func PopCountBits(ByRef $t, $words, $n)
	Local $c = 0, $j, $v, $b
	For $j = 1 To $words
		$v = DllStructGetData($t, 1, $j)
		For $b = 0 To 31
			If BitAND($v, BitShift(1, -$b)) <> 0 Then $c += 1
		Next
	Next
	For $b = 0 To $words * 32 - $n - 1
		; padding bits are checked separately by caller
	Next
	Return $c
EndFunc

; Build masks exactly as _ArrayDeleteExMask does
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

Local $aRangeN[9] = [1, 2, 31, 32, 33, 63, 64, 65, 130]
Local $gRangeChecks = 0, $gRangeFails = 0
For $ni = 0 To UBound($aRangeN) - 1
	Local $rn = $aRangeN[$ni], $rw = Ceiling($rn / 32)
	Local $t = DllStructCreate('uint array[' & $rw & ']')
	For $from = 0 To $rn - 1
		For $to = $from To $rn - 1
			For $j = 1 To $rw
				DllStructSetData($t, 1, 0, $j)
			Next
			Local $wf = BitShift($from, 5), $bf = BitAND($from, 31)
			Local $wt = BitShift($to, 5), $bt = BitAND($to, 31)
			If $wf = $wt Then
				DllStructSetData($t, 1, BitAND($aFromMask[$bf], $aToMask[$bt]), $wf + 1)
			Else
				DllStructSetData($t, 1, $aFromMask[$bf], $wf + 1)
				For $j = $wf + 1 To $wt - 1
					DllStructSetData($t, 1, -1, $j + 1)
				Next
				DllStructSetData($t, 1, $aToMask[$bt], $wt + 1)
			EndIf
			; verify every bit 0..rn-1 exactly, and padding bits zero
			Local $ok = True
			For $i = 0 To $rn - 1
				Local $word = DllStructGetData($t, 1, BitShift($i, 5) + 1)
				Local $set = (BitAND($word, $aMask[BitAND($i, 31)]) <> 0)
				If $set <> ($i >= $from And $i <= $to) Then
					$ok = False
					ExitLoop
				EndIf
			Next
			If $ok Then
				For $i = $rn To $rw * 32 - 1
					Local $word2 = DllStructGetData($t, 1, BitShift($i, 5) + 1)
					If BitAND($word2, $aMask[BitAND($i, 31)]) <> 0 Then
						$ok = False
						ExitLoop
					EndIf
				Next
			EndIf
			$gRangeChecks += 1
			If Not $ok Then
				$gRangeFails += 1
				If $gRangeFails <= 5 Then ConsoleWrite('RANGE FAIL n=' & $rn & ' from=' & $from & ' to=' & $to & @CRLF)
			EndIf
		Next
	Next
Next
ConsoleWrite('Exhaustive range masks: ' & $gRangeChecks & ' checks, failures=' & $gRangeFails & @CRLF)

;--- 3. Randomized differential tests (1D) ----------------------------------
For $t = 1 To 400
	Local $n = RndInt(300) + 1
	Local $arr[$n]
	For $i = 0 To $n - 1
		Local $v = RndInt(5)
		If $v = 0 Then
			$arr[$i] = ChrW(0xFAB1)
		ElseIf $v = 1 Then
			$arr[$i] = 's' & RndInt(50)
		Else
			$arr[$i] = RndInt(100000)
		EndIf
	Next
	If RndInt(2) = 0 Then
		; range string, 1..5 parts, valid, duplicates/overlaps allowed
		Local $parts = RndInt(5) + 1, $s = ''
		For $p = 1 To $parts
			Local $a = RndInt($n), $b = $a + RndInt($n - $a)
			If RndInt(3) = 0 Then $b = $a
			If $p > 1 Then $s &= ';'
			$s &= ($a = $b) ? String($a) : (String($a) & '-' & String($b))
		Next
		Compare1D($arr, $s, 'rand1d-str-' & $t)
	Else
		; array form with count in [0], mix numbers and numeric strings
		Local $cnt = RndInt(6), $del[$cnt + 1]
		$del[0] = $cnt
		For $k = 1 To $cnt
			$del[$k] = (RndInt(3) = 0) ? String(RndInt($n)) : RndInt($n)
		Next
		Compare1D($arr, $del, 'rand1d-arr-' & $t)
	EndIf
	; occasional error cases
	If Mod($t, 20) = 0 Then Compare1D($arr, 'abc', 'err3-' & $t)
	If Mod($t, 20) = 1 Then Compare1D($arr, String($n), 'err5-' & $t)
	If Mod($t, 20) = 2 Then Compare1D($arr, '5-3', 'err-rev-' & $t)
Next

;--- 4. Randomized differential tests (2D) ----------------------------------
For $t = 1 To 150
	Local $n = RndInt(70) + 1, $cols = RndInt(4) + 1
	Local $arr[$n][$cols]
	For $i = 0 To $n - 1
		For $c = 0 To $cols - 1
			$arr[$i][$c] = $i * 100 + $c
		Next
	Next
	If RndInt(2) = 0 Then
		Local $parts = RndInt(4) + 1, $s = ''
		For $p = 1 To $parts
			Local $a = RndInt($n), $b = $a + RndInt($n - $a)
			If $p > 1 Then $s &= ';'
			$s &= ($a = $b) ? String($a) : (String($a) & '-' & String($b))
		Next
		Compare2D($arr, $s, 'rand2d-str-' & $t)
	Else
		Local $cnt = RndInt(6), $del[$cnt + 1]
		$del[0] = $cnt
		For $k = 1 To $cnt
			$del[$k] = RndInt($n)
		Next
		Compare2D($arr, $del, 'rand2d-arr-' & $t)
	EndIf
Next

ConsoleWrite('Differential cases: ' & $gCases & ' cases, failures=' & $gFails & @CRLF)
If $gFails = 0 And $gRangeFails = 0 Then
	ConsoleWrite('PASS' & @CRLF)
	Exit 0
Else
	ConsoleWrite('FAIL' & @CRLF)
	Exit 1
EndIf
