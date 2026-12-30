;============================================================================
; Bench_Scale.au3 - scale benchmark at larger N (fresh process).
; Usage: AutoIt3.exe Bench_Scale.au3 <flag|struct> <1|2> <N>
;   pattern 1 = every 10th row (step 10)
;   pattern 2 = range N/4 .. 3N/4 - 1 (middle half)
; Author: Numeric1
;============================================================================
Opt('MustDeclareVars', 1)

Local $sVariant = $CmdLine[1], $iPattern = Number($CmdLine[2]), $N = Number($CmdLine[3])
Local $iWords = Ceiling($N / 32)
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
Local $aSrc[$N]
For $i = 0 To $N - 1
	$aSrc[$i] = $i
Next
Local $a = $aSrc
$a[$N - 1] = $a[$N - 1]

Local $hMark, $hComp, $tMark, $tComp, $iKept = 0, $i
Local $iFrom = Int($N / 4), $iTo = Int($N * 3 / 4) - 1

If $sVariant = 'flag' Then
	$hMark = TimerInit()
	Local $aMark[$N]
	If $iPattern = 1 Then
		For $i = 0 To $N - 1 Step 10
			$aMark[$i] = 1
		Next
	Else
		For $i = $iFrom To $iTo
			$aMark[$i] = 1
		Next
	EndIf
	$tMark = TimerDiff($hMark)
	$hComp = TimerInit()
	For $i = 0 To $N - 1
		If $aMark[$i] = 0 Then
			If $i <> $iKept Then $a[$iKept] = $a[$i]
			$iKept += 1
		EndIf
	Next
	ReDim $a[$iKept]
	$tComp = TimerDiff($hComp)
Else
	$hMark = TimerInit()
	Local $tBits = DllStructCreate('uint array[' & $iWords & ']')
	Local $w, $wFrom, $wTo, $mFrom, $mTo, $j
	If $iPattern = 1 Then
		For $i = 0 To $N - 1 Step 10
			$w = BitShift($i, 5)
			DllStructSetData($tBits, 1, BitOR(DllStructGetData($tBits, 1, $w + 1), $aMask[BitAND($i, 31)]), $w + 1)
		Next
	Else
		$wFrom = BitShift($iFrom, 5)
		$wTo = BitShift($iTo, 5)
		$mFrom = $aFromMask[BitAND($iFrom, 31)]
		$mTo = $aToMask[BitAND($iTo, 31)]
		DllStructSetData($tBits, 1, BitOR(DllStructGetData($tBits, 1, $wFrom + 1), $mFrom), $wFrom + 1)
		For $j = $wFrom + 1 To $wTo - 1
			DllStructSetData($tBits, 1, -1, $j + 1)
		Next
		DllStructSetData($tBits, 1, BitOR(DllStructGetData($tBits, 1, $wTo + 1), $mTo), $wTo + 1)
	EndIf
	$tMark = TimerDiff($hMark)
	$hComp = TimerInit()
	Local $iWord, $iBase, $iEnd
	For $w = 0 To $iWords - 1
		$iWord = DllStructGetData($tBits, 1, $w + 1)
		$iBase = BitShift($w, -5)
		$iEnd = $iBase + 31
		If $iEnd > $N - 1 Then $iEnd = $N - 1
		If $iWord = 0 Then
			If $iKept = $iBase Then
				$iKept = $iEnd + 1
			Else
				For $i = $iBase To $iEnd
					$a[$iKept] = $a[$i]
					$iKept += 1
				Next
			EndIf
		ElseIf $iWord = 4294967295 Then
			; all rows of this word deleted
		Else
			$b = 0
			For $i = $iBase To $iEnd
				If BitAND($iWord, $aMask[$b]) = 0 Then
					If $i <> $iKept Then $a[$iKept] = $a[$i]
					$iKept += 1
				EndIf
				$b += 1
			Next
		EndIf
	Next
	ReDim $a[$iKept]
	$tComp = TimerDiff($hComp)
EndIf

ConsoleWrite($sVariant & '|' & $iPattern & '|' & $N & '|' & Round($tMark, 1) & '|' & Round($tComp, 1) & '|' & _
	Round($tMark + $tComp, 1) & '|' & $iKept & @CRLF)
Exit 0
