Opt('MustDeclareVars', 1)
#include <Array.au3>
#include 'ArrayDeleteEx_v2.au3'

Global $gSeed = 987654321
Func RndInt($n)
	$gSeed = Mod($gSeed * 1103515245 + 12345, 2147483648)
	Return Mod(Int($gSeed / 65536), $n)
EndFunc

; Independent reference model: validate, compute a keep-set, copy kept rows.
Func ModelDelete($aSrc, $vRange, ByRef $aOut, ByRef $iErr)
	Local $n = UBound($aSrc), $iDims = UBound($aSrc, 0)
	Local $iCols = ($iDims = 2) ? UBound($aSrc, 2) : 0
	Local $aKill[$n], $i, $j, $c
	$iErr = 0
	If IsArray($vRange) Then
		If UBound($vRange, 0) <> 1 Or UBound($vRange) < 2 Then
			$iErr = 4
			Return -1
		EndIf
		Local $vCount = $vRange[0]
		If IsString($vCount) Then
			If Not StringIsInt(StringStripWS($vCount, 3)) Then
				$iErr = 4
				Return -1
			EndIf
			$vCount = Number($vCount)
		ElseIf Not IsNumber($vCount) Or Int($vCount) <> $vCount Then
			$iErr = 4
			Return -1
		EndIf
		If $vCount < 0 Or $vCount > UBound($vRange) - 1 Then
			$iErr = 4
			Return -1
		EndIf
		Local $vIdx
		For $k = 1 To $vCount
			$vIdx = $vRange[$k]
			If IsString($vIdx) And StringRegExp(StringStripWS($vIdx, 3), '^\d+$') Then $vIdx = Number($vIdx)
			If Not IsNumber($vIdx) Or Int($vIdx) <> $vIdx Then
				$iErr = 3
				Return -1
			EndIf
			If $vIdx < 0 Or $vIdx > $n - 1 Then
				$iErr = 5
				Return -1
			EndIf
			$aKill[$vIdx] = 1
		Next
	Else
		If IsNumber($vRange) Then
			If Int($vRange) <> $vRange Then
				$iErr = 3
				Return -1
			EndIf
			If $vRange < 0 Or $vRange > $n - 1 Then
				$iErr = 5
				Return -1
			EndIf
			$aKill[$vRange] = 1
		Else
			Local $sRange = StringStripWS(String($vRange), 8)
			If $sRange = '' Then
				$iErr = 3
				Return -1
			EndIf
			Local $aParts = StringSplit($sRange, ';'), $aB
			For $p = 1 To $aParts[0]
				If Not StringRegExp($aParts[$p], '^\d+(-\d+)?$') Then
					$iErr = 3
					Return -1
				EndIf
				$aB = StringSplit($aParts[$p], '-')
				Local $f = Number($aB[1]), $t = ($aB[0] = 2) ? Number($aB[2]) : $f
				If $f < 0 Or $t > $n - 1 Or $t < $f Then
					$iErr = 5
					Return -1
				EndIf
				For $i = $f To $t
					$aKill[$i] = 1
				Next
			Next
		EndIf
	EndIf
	Local $iKept = 0
	For $i = 0 To $n - 1
		If $aKill[$i] = 0 Then $iKept += 1
	Next
	If $iDims = 1 Then
		Local $aRes[$iKept]
		Local $k2 = 0
		For $i = 0 To $n - 1
			If $aKill[$i] = 0 Then
				$aRes[$k2] = $aSrc[$i]
				$k2 += 1
			EndIf
		Next
		$aOut = $aRes
	Else
		Local $aRes2[$iKept][$iCols]
		Local $k2 = 0
		For $i = 0 To $n - 1
			If $aKill[$i] = 0 Then
				For $c = 0 To $iCols - 1
					$aRes2[$k2][$c] = $aSrc[$i][$c]
				Next
				$k2 += 1
			EndIf
		Next
		$aOut = $aRes2
	EndIf
	Return $iKept
EndFunc

Global $gCases = 0, $gFails = 0

Func CheckCase($aSrc, $vRange, $label)
	Local $aRef, $iErrRef
	Local $rRef = ModelDelete($aSrc, $vRange, $aRef, $iErrRef)
	Local $aGot = $aSrc
	Local $rGot = _ArrayDeleteEx($aGot, $vRange)
	Local $iErrGot = @error
	$gCases += 1
	Local $ok = ($rGot = $rRef And $iErrGot = $iErrRef)
	If $ok And $iErrGot = 0 Then
		Local $iDims = UBound($aSrc, 0)
		$ok = ($iDims = UBound($aGot, 0))
		If $ok Then
			For $i = 0 To $rRef - 1
				If $iDims = 1 Then
					If $aGot[$i] <> $aRef[$i] Then
						$ok = False
						ExitLoop
					EndIf
				Else
					For $c = 0 To UBound($aSrc, 2) - 1
						If $aGot[$i][$c] <> $aRef[$i][$c] Then
							$ok = False
							ExitLoop 2
						EndIf
					Next
				EndIf
			Next
		EndIf
	EndIf
	If Not $ok Then
		$gFails += 1
		If $gFails <= 15 Then
			Local $sR = IsArray($vRange) ? ('array[' & $vRange[0] & ']=' & _ArrayToString($vRange, ',')) : String($vRange)
			ConsoleWrite('FAIL ' & $label & ' n=' & UBound($aSrc) & ' r=' & $rGot & '/' & $rRef & ' e=' & $iErrGot & '/' & $iErrRef & ' range=' & $sR & @CRLF)
		EndIf
	EndIf
EndFunc

;--- 1. Targeted cases --------------------------------------------------------
Local $aBase[6] = [10, 11, 12, 13, 14, 15]
CheckCase($aBase, '1;1', 'dup')
CheckCase($aBase, '1-1;1', 'dup-range')
CheckCase($aBase, '3;1;1', 'unsorted-dup')
CheckCase($aBase, '5-3', 'reversed')
CheckCase($aBase, '1;5-3', 'reversed-mixed')
CheckCase($aBase, '7;2', 'oob-unsorted')
CheckCase($aBase, '4-5', 'tail')
CheckCase($aBase, '0-5', 'all')
CheckCase($aBase, '', 'empty')
CheckCase($aBase, 'abc', 'syntax')
Local $aBadCountText[3] = ['abc', 1, 2]
CheckCase($aBase, $aBadCountText, 'count-text')
Local $aBadCountFloat[3] = [1.5, 1, 2]
CheckCase($aBase, $aBadCountFloat, 'count-float')
Local $aBadCountStringFloat[3] = ['2.0', 1, 2]
CheckCase($aBase, $aBadCountStringFloat, 'count-string-float')
Local $aGoodCountDouble[3] = [2.0, 1, 2]
CheckCase($aBase, $aGoodCountDouble, 'count-double-integer')
Local $aGoodCountString[3] = ['2', 1, 2]
CheckCase($aBase, $aGoodCountString, 'count-string-integer')
CheckCase($aBase, 2, 'scalar')
CheckCase($aBase, '2', 'scalar-str')
CheckCase($aBase, -1, 'scalar-neg')
CheckCase($aBase, 1.5, 'scalar-float')
CheckCase($aBase, 6, 'scalar-oob')
Local $tDup[3] = [2, 1, 1], $tStr[3] = [3, '1', '1'], $tBad[3] = [2, 'abc', 1]
Local $tFloat[3] = [2, 1.5, 1], $tBogus[2] = [9, 1], $tShort[1] = [0]
CheckCase($aBase, $tDup, 'array-dup')
CheckCase($aBase, $tStr, 'array-str')
CheckCase($aBase, $tBad, 'array-bad')
CheckCase($aBase, $tFloat, 'array-float')
CheckCase($aBase, $tBogus, 'array-boguscount')
CheckCase($aBase, $tShort, 'array-short')
Local $aSent[4] = [1, ChrW(0xFAB1), 3, 4]
CheckCase($aSent, '2', 'sentinel-1d')
CheckCase($aSent, 2, 'sentinel-scalar')
Local $aSent2[4][2] = [['a', 1], [ChrW(0xFAB1), 2], ['c', 3], ['d', 4]]
CheckCase($aSent2, '2', 'sentinel-2d')
CheckCase($aSent2, 2, 'sentinel-2d-scalar')
Local $aZero[0], $aNone[2] = [0, 0]
CheckCase($aZero, $aNone, 'zero-array')
CheckCase($aZero, '0', 'zero-array-oob')

;--- 2. Exhaustive small 1D ranges and array indices ---------------------------
Local $aSmall[9]
For $i = 0 To 8
	$aSmall[$i] = 'v' & $i
Next
For $f = 0 To 8
	For $t = $f To 8
		CheckCase($aSmall, ($f = $t) ? String($f) : ($f & '-' & $t), 'exh-' & $f & '-' & $t)
	Next
Next
Local $aTwo[3] = [2, 0, 8]
CheckCase($aSmall, $aTwo, 'exh-ends')
Local $aAll[10] = [9, 0, 1, 2, 3, 4, 5, 6, 7, 8]
CheckCase($aSmall, $aAll, 'exh-all')

;--- 3. Randomised differential cases (1D and 2D) ------------------------------
For $t = 1 To 1200
	Local $n = RndInt(140) + 1
	Local $iDims = (RndInt(2) = 0) ? 1 : 2
	Local $iCols = ($iDims = 1) ? 0 : (RndInt(4) + 1)
	Local $aSrc
	If $iDims = 1 Then
		Local $a1[$n]
		For $i = 0 To $n - 1
			Local $v = RndInt(5)
			If $v = 0 Then
				$a1[$i] = ChrW(0xFAB1)
			ElseIf $v = 1 Then
				$a1[$i] = 's' & RndInt(50)
			Else
				$a1[$i] = $i * 7 - 300
			EndIf
		Next
		$aSrc = $a1
	Else
		Local $a2[$n][$iCols]
		For $i = 0 To $n - 1
			For $c = 0 To $iCols - 1
				$a2[$i][$c] = (Mod($i + $c, 7) = 0) ? ChrW(0xFAB1) : ($i * 100 + $c)
			Next
		Next
		$aSrc = $a2
	EndIf
	Local $mode = RndInt(5)
	Local $vRange
	If $mode = 0 Then
		; scalar
		$vRange = RndInt($n)
	ElseIf $mode = 1 Then
		; range string, 1..5 parts, duplicates/overlaps allowed
		Local $parts = RndInt(5) + 1, $s = ''
		For $p = 1 To $parts
			Local $a = RndInt($n), $b = $a + RndInt($n - $a)
			If RndInt(3) = 0 Then $b = $a
			If $p > 1 Then $s &= ';'
			$s &= ($a = $b) ? String($a) : ($a & '-' & $b)
		Next
		$vRange = $s
	ElseIf $mode = 2 Then
		; array form with count in [0]
		Local $cnt = RndInt(8), $del[$cnt + 1]
		$del[0] = $cnt
		For $k = 1 To $cnt
			$del[$k] = (RndInt(3) = 0) ? String(RndInt($n)) : RndInt($n)
		Next
		$vRange = $del
	ElseIf $mode = 3 Then
		; invalid range with 30% probability
		Switch RndInt(4)
			Case 0
				$vRange = 'abc'
			Case 1
				$vRange = String($n)
			Case 2
				$vRange = '9-2'
			Case Else
				$vRange = '0-' & ($n + 2)
		EndSwitch
	Else
		; invalid array form
		Local $b1[2] = [9, 1], $b2[3] = [2, 'x', 0], $b3[3] = [2, -1, 0]
		Switch RndInt(3)
			Case 0
				$vRange = $b1
			Case 1
				$vRange = $b2
			Case Else
				$vRange = $b3
		EndSwitch
	EndIf
	CheckCase($aSrc, $vRange, 'rand-' & $t)
Next

ConsoleWrite('Model cases: ' & $gCases & ', failures=' & $gFails & @CRLF)
ConsoleWrite(($gFails = 0 ? 'PASS' : 'FAIL') & @CRLF)
Exit ($gFails = 0 ? 0 : 1)
