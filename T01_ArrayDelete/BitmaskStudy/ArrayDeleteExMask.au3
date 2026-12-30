;============================================================================
; ArrayDeleteExMask.au3 - bitmask (uint words in a DllStruct) version of
; _ArrayDeleteEx for feasibility testing. Author: Numeric1
;============================================================================
Opt('MustDeclareVars', 1)

Func _ArrayDeleteExMask(ByRef $aArray, $vRange)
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
			; every row of this full word is deleted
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
EndFunc
