;============================================================================
; ArrayDeleteEx_v2.au3 - autonomous v2 drop-in replacement
; Drop-in replacement for _ArrayDelete with:
;   - full validation before allocation or range expansion
;   - zero-allocation fast paths (single index, tail deletion)
;   - run-based compaction for range strings (no bitmap)
;   - uint32 DllStruct bitmask + word-shift gapCopy for index arrays
; Author: Numeric1
;============================================================================
#include-once
Opt('MustDeclareVars', 1)
#include <Array.au3>

Global Const $ARRAYDELETEEX_V2_WORDARRAY_MAX = 2000000

;============================================================================
; _ArrayDeleteEx - public dispatcher
;============================================================================
Func _ArrayDeleteEx(ByRef $aArray, $vRange)
	If Not IsArray($aArray) Then Return SetError(1, 0, -1)
	Local $iDims = UBound($aArray, 0)
	If $iDims > 2 Then Return SetError(2, 0, -1)
	Local $n = UBound($aArray), $iCols = ($iDims = 2) ? UBound($aArray, 2) : 0
	Local $iLast = $n - 1

	;--- Fast path 1: single scalar index (number or numeric string) ------------
	Local $sScalar = ''
	If IsNumber($vRange) Then
		If Int($vRange) <> $vRange Then Return SetError(3, 0, -1)
		If $vRange < 0 Then Return SetError(5, 0, -1)
		$sScalar = String(Int($vRange))
	ElseIf IsString($vRange) Then
		Local $sTrim = StringStripWS($vRange, 3)
		If StringRegExp($sTrim, '^-\d+$') Then Return SetError(5, 0, -1)
		If StringRegExp($sTrim, '^\d+$') Then $sScalar = $sTrim
	EndIf
	If $sScalar <> '' Then
		Local $iIdx = Number($sScalar)
		If $iIdx < 0 Or $iIdx > $iLast Then Return SetError(5, 0, -1)
		Local $i, $c
		If $iDims = 1 Then
			For $i = $iIdx + 1 To $iLast
				$aArray[$i - 1] = $aArray[$i]
			Next
			ReDim $aArray[$iLast]
		Else
			For $i = $iIdx + 1 To $iLast
				For $c = 0 To $iCols - 1
					$aArray[$i - 1][$c] = $aArray[$i][$c]
				Next
			Next
			ReDim $aArray[$iLast][$iCols]
		EndIf
		Return SetError(0, 0, $iLast)
	EndIf

	;--- Array form: bitmask + gapCopy ------------------------------------------
	If IsArray($vRange) Then
		Local $iRes = __ArrayDeleteEx_Bitmask($aArray, $vRange)
		Return SetError(@error, 0, $iRes)
	EndIf

	;--- Range string: parse and merge runs, validate before any mutation -------
	Local $sRange = StringStripWS(String($vRange), 8)
	If $sRange = '' Then Return SetError(3, 0, -1)
	Local $aParts = StringSplit($sRange, ';')
	Local $aF[$aParts[0] + 1], $aT[$aParts[0] + 1], $nRuns = 0
	Local $p, $aBounds, $iFrom, $iTo, $k, $j, $fTmp, $tTmp
	;--- Pass 1: validate every part before any mutation ------------------------
	For $p = 1 To $aParts[0]
		If Not StringRegExp($aParts[$p], '^\d+(-\d+)?$') Then Return SetError(3, 0, -1)
		$aBounds = StringSplit($aParts[$p], '-')
		$iFrom = Number($aBounds[1])
		$iTo = ($aBounds[0] = 2) ? Number($aBounds[2]) : $iFrom
		If $iFrom < 0 Or $iTo > $iLast Or $iTo < $iFrom Then Return SetError(5, 0, -1)
		$aF[$p] = $iFrom
		$aT[$p] = $iTo
	Next
	;--- Sort pairs by $aF (insertion sort; range parts are few) -----------------
	For $p = 2 To $aParts[0]
		$fTmp = $aF[$p]
		$tTmp = $aT[$p]
		$k = $p - 1
		While $k >= 1 And $aF[$k] > $fTmp
			$aF[$k + 1] = $aF[$k]
			$aT[$k + 1] = $aT[$k]
			$k -= 1
		WEnd
		$aF[$k + 1] = $fTmp
		$aT[$k + 1] = $tTmp
	Next
	;--- Linear merge of overlapping / adjacent runs -----------------------------
	For $p = 1 To $aParts[0]
		If $nRuns > 0 And $aF[$p] <= $aT[$nRuns] + 1 Then
			If $aT[$p] > $aT[$nRuns] Then $aT[$nRuns] = $aT[$p]
		Else
			$nRuns += 1
			$aF[$nRuns] = $aF[$p]
			$aT[$nRuns] = $aT[$p]
		EndIf
	Next

	;--- Fast path 2: single merged run ending at $iLast -> ReDim only ----------
	If $nRuns = 1 And $aT[1] = $iLast Then
		If $iDims = 1 Then
			ReDim $aArray[$aF[1]]
		Else
			ReDim $aArray[$aF[1]][$iCols]
		EndIf
		Return SetError(0, 0, $aF[1])
	EndIf

	;--- General range string: compact by merged runs, no bitmap ----------------
	Local $iKept = 0, $iPrev = -1, $i, $c, $k
	If $iDims = 1 Then
		For $k = 1 To $nRuns
			For $i = $iPrev + 1 To $aF[$k] - 1
				$aArray[$iKept] = $aArray[$i]
				$iKept += 1
			Next
			$iPrev = $aT[$k]
		Next
		For $i = $iPrev + 1 To $iLast
			$aArray[$iKept] = $aArray[$i]
			$iKept += 1
		Next
		ReDim $aArray[$iKept]
		Return SetError(0, 0, $iKept)
	EndIf
	For $k = 1 To $nRuns
		For $i = $iPrev + 1 To $aF[$k] - 1
			For $c = 0 To $iCols - 1
				$aArray[$iKept][$c] = $aArray[$i][$c]
			Next
			$iKept += 1
		Next
		$iPrev = $aT[$k]
	Next
	For $i = $iPrev + 1 To $iLast
		For $c = 0 To $iCols - 1
			$aArray[$iKept][$c] = $aArray[$i][$c]
		Next
		$iKept += 1
	Next
	ReDim $aArray[$iKept][$iCols]
	Return SetError(0, 0, $iKept)
EndFunc   ;==>_ArrayDeleteEx

;============================================================================
; __ArrayDeleteEx_Bitmask - validate + mark + word-shift gapCopy compaction.
;   n <= 2,000,000 : native uint-word array (fastest marking on x86 and x64)
;   n >  2,000,000 : DllStruct uint32 (1.25 MB @ 10M floor)
; No user data is touched during marking: on error the private storage is
; simply discarded. Two monomorphic paths avoid a per-index branch in the
; hot loops (measured: co-locating both storage types cost 4.2 s on x86).
;============================================================================
Func __ArrayDeleteEx_Bitmask(ByRef $aArray, $vRange)
	If Not IsArray($aArray) Then Return SetError(1, 0, -1)
	Local $iDims = UBound($aArray, 0)
	If $iDims > 2 Then Return SetError(2, 0, -1)
	Local $n = UBound($aArray), $iCols = ($iDims = 2) ? UBound($aArray, 2) : 0
	Local $iLast = $n - 1, $iWords = Ceiling($n / 32)
	Local $aMask[32], $b
	For $b = 0 To 31
		$aMask[$b] = BitShift(1, -$b)
	Next
	Local $iRes
	If $n <= $ARRAYDELETEEX_V2_WORDARRAY_MAX Then
		$iRes = __ArrayDeleteExB_Words($aArray, $vRange, $iDims, $iCols, $iLast, $iWords, $aMask)
	Else
		$iRes = __ArrayDeleteExB_Struct($aArray, $vRange, $iDims, $iCols, $iLast, $iWords, $aMask)
	EndIf
	Return SetError(@error, 0, $iRes)
EndFunc   ;==>__ArrayDeleteEx_Bitmask

Func __ArrayDeleteExB_Words(ByRef $aArray, ByRef $vRange, $iDims, $iCols, $iLast, $iWords, ByRef $aMask)
	Local $aWords[$iWords]
	Local $vIdx, $p, $aBounds, $iFrom, $iTo, $aParts, $w, $bit, $i, $k
	If IsArray($vRange) Then
		If UBound($vRange, 0) <> 1 Or UBound($vRange) < 2 Then Return SetError(4, 0, -1)
		Local $vCount = $vRange[0]
		If IsString($vCount) Then
			If Not StringIsInt(StringStripWS($vCount, 3)) Then Return SetError(4, 0, -1)
			$vCount = Number($vCount)
		ElseIf Not IsNumber($vCount) Or Int($vCount) <> $vCount Then
			Return SetError(4, 0, -1)
		EndIf
		If $vCount < 0 Or $vCount > UBound($vRange) - 1 Then Return SetError(4, 0, -1)
		For $k = 1 To $vCount
			$vIdx = $vRange[$k]
			If IsString($vIdx) Then
				If Not StringIsInt(StringStripWS($vIdx, 3)) Then Return SetError(3, 0, -1)
				$vIdx = Number($vIdx)
			ElseIf Not IsNumber($vIdx) Or Int($vIdx) <> $vIdx Then
				Return SetError(3, 0, -1)
			EndIf
			If $vIdx < 0 Or $vIdx > $iLast Then Return SetError(5, 0, -1)
			$w = BitShift($vIdx, 5)
			$bit = BitAND($vIdx, 31)
			$aWords[$w] = BitOR($aWords[$w], $aMask[$bit])
		Next
	Else
		Local $sRange = StringStripWS(String($vRange), 8)
		If $sRange = '' Then Return SetError(3, 0, -1)
		$aParts = StringSplit($sRange, ';')
		For $p = 1 To $aParts[0]
			If Not StringRegExp($aParts[$p], '^\d+(-\d+)?$') Then Return SetError(3, 0, -1)
			$aBounds = StringSplit($aParts[$p], '-')
			$iFrom = Number($aBounds[1])
			$iTo = ($aBounds[0] = 2) ? Number($aBounds[2]) : $iFrom
			If $iFrom < 0 Or $iTo > $iLast Or $iTo < $iFrom Then Return SetError(5, 0, -1)
			For $i = $iFrom To $iTo
				$w = BitShift($i, 5)
				$bit = BitAND($i, 31)
				$aWords[$w] = BitOR($aWords[$w], $aMask[$bit])
			Next
		Next
	EndIf
	Local $iKept = 0, $iWord, $work, $iBase, $iEnd, $iPos, $iRunEnd, $c
	For $w = 0 To $iWords - 1
		$iWord = $aWords[$w]
		$iBase = BitShift($w, -5)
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
		ElseIf $iWord <> 4294967295 Then
			$iPos = $iBase
			While $iPos <= $iEnd
				If BitAND($iWord, 1) <> 0 Then
					$iPos += 1
					$iWord = BitShift($iWord, 1)
				Else
					$iRunEnd = $iPos
					$work = $iWord
					While $iRunEnd <= $iEnd And BitAND($work, 1) = 0
						$iRunEnd += 1
						$work = BitShift($work, 1)
					WEnd
					If $iKept <> $iPos Then
						If $iDims = 1 Then
							For $i = $iPos To $iRunEnd - 1
								$aArray[$iKept] = $aArray[$i]
								$iKept += 1
							Next
						Else
							For $i = $iPos To $iRunEnd - 1
								For $c = 0 To $iCols - 1
									$aArray[$iKept][$c] = $aArray[$i][$c]
								Next
								$iKept += 1
							Next
						EndIf
					Else
						$iKept = $iRunEnd
					EndIf
					$iWord = $work
					$iPos = $iRunEnd
				EndIf
			WEnd
		EndIf
	Next
	If $iDims = 1 Then
		ReDim $aArray[$iKept]
	Else
		ReDim $aArray[$iKept][$iCols]
	EndIf
	Return SetError(0, 0, $iKept)
EndFunc   ;==>__ArrayDeleteExB_Words

Func __ArrayDeleteExB_Struct(ByRef $aArray, ByRef $vRange, $iDims, $iCols, $iLast, $iWords, ByRef $aMask)
	Local $tBits = DllStructCreate('uint array[' & $iWords & ']')
	Local $vIdx, $p, $aBounds, $iFrom, $iTo, $aParts, $w, $bit, $i, $k
	If IsArray($vRange) Then
		If UBound($vRange, 0) <> 1 Or UBound($vRange) < 2 Then Return SetError(4, 0, -1)
		Local $vCount = $vRange[0]
		If IsString($vCount) Then
			If Not StringIsInt(StringStripWS($vCount, 3)) Then Return SetError(4, 0, -1)
			$vCount = Number($vCount)
		ElseIf Not IsNumber($vCount) Or Int($vCount) <> $vCount Then
			Return SetError(4, 0, -1)
		EndIf
		If $vCount < 0 Or $vCount > UBound($vRange) - 1 Then Return SetError(4, 0, -1)
		For $k = 1 To $vCount
			$vIdx = $vRange[$k]
			If IsString($vIdx) Then
				If Not StringIsInt(StringStripWS($vIdx, 3)) Then Return SetError(3, 0, -1)
				$vIdx = Number($vIdx)
			ElseIf Not IsNumber($vIdx) Or Int($vIdx) <> $vIdx Then
				Return SetError(3, 0, -1)
			EndIf
			If $vIdx < 0 Or $vIdx > $iLast Then Return SetError(5, 0, -1)
			$w = BitShift($vIdx, 5)
			$bit = BitAND($vIdx, 31)
			DllStructSetData($tBits, 1, BitOR(DllStructGetData($tBits, 1, $w + 1), $aMask[$bit]), $w + 1)
		Next
	Else
		Local $sRange = StringStripWS(String($vRange), 8)
		If $sRange = '' Then Return SetError(3, 0, -1)
		$aParts = StringSplit($sRange, ';')
		For $p = 1 To $aParts[0]
			If Not StringRegExp($aParts[$p], '^\d+(-\d+)?$') Then Return SetError(3, 0, -1)
			$aBounds = StringSplit($aParts[$p], '-')
			$iFrom = Number($aBounds[1])
			$iTo = ($aBounds[0] = 2) ? Number($aBounds[2]) : $iFrom
			If $iFrom < 0 Or $iTo > $iLast Or $iTo < $iFrom Then Return SetError(5, 0, -1)
			For $i = $iFrom To $iTo
				$w = BitShift($i, 5)
				$bit = BitAND($i, 31)
				DllStructSetData($tBits, 1, BitOR(DllStructGetData($tBits, 1, $w + 1), $aMask[$bit]), $w + 1)
			Next
		Next
	EndIf
	Local $iKept = 0, $iWord, $work, $iBase, $iEnd, $iPos, $iRunEnd, $c
	For $w = 0 To $iWords - 1
		$iWord = DllStructGetData($tBits, 1, $w + 1)
		$iBase = BitShift($w, -5)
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
		ElseIf $iWord <> 4294967295 Then
			$iPos = $iBase
			While $iPos <= $iEnd
				If BitAND($iWord, 1) <> 0 Then
					$iPos += 1
					$iWord = BitShift($iWord, 1)
				Else
					$iRunEnd = $iPos
					$work = $iWord
					While $iRunEnd <= $iEnd And BitAND($work, 1) = 0
						$iRunEnd += 1
						$work = BitShift($work, 1)
					WEnd
					If $iKept <> $iPos Then
						If $iDims = 1 Then
							For $i = $iPos To $iRunEnd - 1
								$aArray[$iKept] = $aArray[$i]
								$iKept += 1
							Next
						Else
							For $i = $iPos To $iRunEnd - 1
								For $c = 0 To $iCols - 1
									$aArray[$iKept][$c] = $aArray[$i][$c]
								Next
								$iKept += 1
							Next
						EndIf
					Else
						$iKept = $iRunEnd
					EndIf
					$iWord = $work
					$iPos = $iRunEnd
				EndIf
			WEnd
		EndIf
	Next
	If $iDims = 1 Then
		ReDim $aArray[$iKept]
	Else
		ReDim $aArray[$iKept][$iCols]
	EndIf
	Return SetError(0, 0, $iKept)
EndFunc   ;==>__ArrayDeleteExB_Struct

;============================================================================
; __ArrayDeleteEx_Flag - historical flag implementation, hardened validation
; (kept for differential testing against the bitmask path).
;============================================================================
Func __ArrayDeleteEx_Flag(ByRef $aArray, $vRange)
	If Not IsArray($aArray) Then Return SetError(1, 0, -1)
	Local $iDims = UBound($aArray, 0)
	If $iDims > 2 Then Return SetError(2, 0, -1)
	Local $n = UBound($aArray), $iCols = ($iDims = 2) ? UBound($aArray, 2) : 0
	Local $iLast = $n - 1

	;--- Pass 1: validate everything before allocating $aMark -------------------
	Local $vIdx, $p, $aBounds, $iFrom, $iTo, $aParts
	If IsArray($vRange) Then
		If UBound($vRange, 0) <> 1 Or UBound($vRange) < 2 Then Return SetError(4, 0, -1)
		Local $vCount = $vRange[0]
		If IsString($vCount) Then
			If Not StringIsInt(StringStripWS($vCount, 3)) Then Return SetError(4, 0, -1)
			$vCount = Number($vCount)
		ElseIf Not IsNumber($vCount) Or Int($vCount) <> $vCount Then
			Return SetError(4, 0, -1)
		EndIf
		If $vCount < 0 Or $vCount > UBound($vRange) - 1 Then Return SetError(4, 0, -1)
		For $k = 1 To $vCount
			$vIdx = $vRange[$k]
			If IsString($vIdx) And StringRegExp(StringStripWS($vIdx, 3), '^\d+$') Then $vIdx = Number($vIdx)
			If Not IsNumber($vIdx) Or Int($vIdx) <> $vIdx Then Return SetError(3, 0, -1)
			If $vIdx < 0 Or $vIdx > $iLast Then Return SetError(5, 0, -1)
		Next
	Else
		Local $sRange = StringStripWS(String($vRange), 8)
		If $sRange = '' Then Return SetError(3, 0, -1)
		$aParts = StringSplit($sRange, ';')
		For $p = 1 To $aParts[0]
			If Not StringRegExp($aParts[$p], '^\d+(-\d+)?$') Then Return SetError(3, 0, -1)
			$aBounds = StringSplit($aParts[$p], '-')
			$iFrom = Number($aBounds[1])
			$iTo = ($aBounds[0] = 2) ? Number($aBounds[2]) : $iFrom
			If $iFrom < 0 Or $iTo > $iLast Or $iTo < $iFrom Then Return SetError(5, 0, -1)
		Next
	EndIf

	;--- Pass 2: mark + compact --------------------------------------------------
	Local $aMark[$n], $i
	If IsArray($vRange) Then
		For $k = 1 To $vCount
			$vIdx = $vRange[$k]
			If IsString($vIdx) Then $vIdx = Number($vIdx)
			$aMark[$vIdx] = 1
		Next
	Else
		For $p = 1 To $aParts[0]
			$aBounds = StringSplit($aParts[$p], '-')
			$iFrom = Number($aBounds[1])
			$iTo = ($aBounds[0] = 2) ? Number($aBounds[2]) : $iFrom
			For $i = $iFrom To $iTo
				$aMark[$i] = 1
			Next
		Next
	EndIf
	Local $iKept = 0, $i, $c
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
	Return SetError(0, 0, $iKept)
EndFunc   ;==>__ArrayDeleteEx_Flag
