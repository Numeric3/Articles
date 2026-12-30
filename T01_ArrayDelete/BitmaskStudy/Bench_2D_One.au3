;============================================================================
; Bench_2D_One.au3 - 2D compaction benchmark, fresh process.
; Usage: AutoIt3.exe Bench_2D_One.au3 <flag|struct> <1|2>
;   ROWS=300000, COLS=4; pattern 1 = every 10th row, 2 = range 75000..224999.
; Author: Numeric1
;============================================================================
Opt('MustDeclareVars', 1)

Local $sVariant = $CmdLine[1], $iPattern = Number($CmdLine[2])
Global Const $ROWS = 300000, $COLS = 4, $WORDS = Ceiling($ROWS / 32)
Global $aMask[32], $aFromMask[32], $aToMask[32], $b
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
Global $aSrc[$ROWS][$COLS]
For $i = 0 To $ROWS - 1
	For $c = 0 To $COLS - 1
		$aSrc[$i][$c] = $i * 1000 + $c
	Next
Next

Local $a = $aSrc
$a[0][0] = $a[0][0] ; force copy before timing
Local $hMark, $hComp, $tMark, $tComp, $iKept = 0, $i, $c

If $sVariant = 'flag' Then
	$hMark = TimerInit()
	Local $aMark[$ROWS]
	If $iPattern = 1 Then
		For $i = 0 To $ROWS - 1 Step 10
			$aMark[$i] = 1
		Next
	Else
		For $i = 75000 To 224999
			$aMark[$i] = 1
		Next
	EndIf
	$tMark = TimerDiff($hMark)
	$hComp = TimerInit()
	For $i = 0 To $ROWS - 1
		If $aMark[$i] = 0 Then
			If $i <> $iKept Then
				For $c = 0 To $COLS - 1
					$a[$iKept][$c] = $a[$i][$c]
				Next
			EndIf
			$iKept += 1
		EndIf
	Next
	ReDim $a[$iKept][$COLS]
	$tComp = TimerDiff($hComp)
Else
	$hMark = TimerInit()
	Local $tBits = DllStructCreate('uint array[' & $WORDS & ']')
	Local $w, $wFrom, $wTo, $mFrom, $mTo, $j
	If $iPattern = 1 Then
		For $i = 0 To $ROWS - 1 Step 10
			$w = BitShift($i, 5)
			DllStructSetData($tBits, 1, BitOR(DllStructGetData($tBits, 1, $w + 1), $aMask[BitAND($i, 31)]), $w + 1)
		Next
	Else
		$wFrom = BitShift(75000, 5)
		$wTo = BitShift(224999, 5)
		$mFrom = $aFromMask[BitAND(75000, 31)]
		$mTo = $aToMask[BitAND(224999, 31)]
		DllStructSetData($tBits, 1, BitOR(DllStructGetData($tBits, 1, $wFrom + 1), $mFrom), $wFrom + 1)
		For $j = $wFrom + 1 To $wTo - 1
			DllStructSetData($tBits, 1, -1, $j + 1)
		Next
		DllStructSetData($tBits, 1, BitOR(DllStructGetData($tBits, 1, $wTo + 1), $mTo), $wTo + 1)
	EndIf
	$tMark = TimerDiff($hMark)
	$hComp = TimerInit()
	Local $iWord, $iBase, $iEnd
	For $w = 0 To $WORDS - 1
		$iWord = DllStructGetData($tBits, 1, $w + 1)
		$iBase = BitShift($w, -5)
		$iEnd = $iBase + 31
		If $iEnd > $ROWS - 1 Then $iEnd = $ROWS - 1
		If $iWord = 0 Then
			If $iKept = $iBase Then
				$iKept = $iEnd + 1
			Else
				For $i = $iBase To $iEnd
					For $c = 0 To $COLS - 1
						$a[$iKept][$c] = $a[$i][$c]
					Next
					$iKept += 1
				Next
			EndIf
		ElseIf $iWord = 4294967295 Then
			; all rows deleted
		Else
			$b = 0
			For $i = $iBase To $iEnd
				If BitAND($iWord, $aMask[$b]) = 0 Then
					If $i <> $iKept Then
						For $c = 0 To $COLS - 1
							$a[$iKept][$c] = $a[$i][$c]
						Next
					EndIf
					$iKept += 1
				EndIf
				$b += 1
			Next
		EndIf
	Next
	ReDim $a[$iKept][$COLS]
	$tComp = TimerDiff($hComp)
EndIf

ConsoleWrite($sVariant & '|' & $iPattern & '|' & Round($tMark, 1) & '|' & Round($tComp, 1) & '|' & _
	Round($tMark + $tComp, 1) & '|' & $iKept & '|' & $a[0][0] & @CRLF)
Exit 0
