;============================================================================
; Bench_One.au3 - one benchmark run in a fresh process.
; Usage: AutoIt3.exe Bench_One.au3 <flag|struct> <1|2|3>
;   pattern 1 = step 10 (100,000 marks, index style)
;   pattern 2 = range 250000..749999 (500,000 marks, range style)
;   pattern 3 = scatter 100,000 unsorted marks
; Reports mark time, compaction time (incl. ReDim), total, kept count.
; Author: Numeric1
;============================================================================
Opt('MustDeclareVars', 1)

Local $sVariant = $CmdLine[1], $iPattern = Number($CmdLine[2])
Local $sType = ($CmdLine[0] >= 3) ? $CmdLine[3] : 'uint'

Global Const $N = 1000000
Global Const $WORDS = Ceiling($N / 32)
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
Global $aSrc[$N]
For $i = 0 To $N - 1
	$aSrc[$i] = $i
Next
Global $aScatter[100000], $seed = 123456789
For $k = 0 To 99999
	$seed = Mod($seed * 1103515245 + 12345, 2147483648)
	$aScatter[$k] = Mod($seed, $N)
Next

Local $a = $aSrc
$a[$N - 1] = $a[$N - 1] ; force copy-on-write before timing

Local $hMark, $hComp, $tMark, $tComp, $iKept = 0, $i

If $sVariant = 'flag' Then
	$hMark = TimerInit()
	Local $aMark[$N]
	If $iPattern = 1 Then
		For $i = 0 To $N - 1 Step 10
			$aMark[$i] = 1
		Next
	ElseIf $iPattern = 2 Then
		For $i = 250000 To 749999
			$aMark[$i] = 1
		Next
	Else
		For $k = 0 To 99999
			$aMark[$aScatter[$k]] = 1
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
	Local $tBits = DllStructCreate($sType & ' array[' & $WORDS & ']')
	Local $w, $wFrom, $wTo, $mFrom, $mTo, $j
	If $iPattern = 1 Then
		For $i = 0 To $N - 1 Step 10
			$w = BitShift($i, 5)
			DllStructSetData($tBits, 1, BitOR(DllStructGetData($tBits, 1, $w + 1), $aMask[BitAND($i, 31)]), $w + 1)
		Next
	ElseIf $iPattern = 2 Then
		$wFrom = BitShift(250000, 5)
		$wTo = BitShift(749999, 5)
		$mFrom = $aFromMask[BitAND(250000, 31)]
		$mTo = $aToMask[BitAND(749999, 31)]
		DllStructSetData($tBits, 1, BitOR(DllStructGetData($tBits, 1, $wFrom + 1), $mFrom), $wFrom + 1)
		For $j = $wFrom + 1 To $wTo - 1
			DllStructSetData($tBits, 1, -1, $j + 1)
		Next
		DllStructSetData($tBits, 1, BitOR(DllStructGetData($tBits, 1, $wTo + 1), $mTo), $wTo + 1)
	Else
		For $k = 0 To 99999
			$i = $aScatter[$k]
			$w = BitShift($i, 5)
			DllStructSetData($tBits, 1, BitOR(DllStructGetData($tBits, 1, $w + 1), $aMask[BitAND($i, 31)]), $w + 1)
		Next
	EndIf
	$tMark = TimerDiff($hMark)

	$hComp = TimerInit()
	Local $iWord, $iBase, $iEnd
	For $w = 0 To $WORDS - 1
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
		ElseIf $iWord = -1 Or $iWord = 4294967295 Then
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

ConsoleWrite($sVariant & '|' & $iPattern & '|' & $sType & '|' & Round($tMark, 1) & '|' & Round($tComp, 1) & '|' & _
	Round($tMark + $tComp, 1) & '|' & $iKept & @CRLF)
Exit 0
