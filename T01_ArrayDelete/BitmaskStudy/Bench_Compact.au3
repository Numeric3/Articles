;============================================================================
; Bench_Compact.au3 - compaction-phase benchmarks: flag array vs uint bitmask
; (naive per-row, word-cached) vs array-of-uint32 bitmask vs byte struct.
; 1,000,000 rows, three deletion patterns. Author: Numeric1
;============================================================================
Opt('MustDeclareVars', 1)

Global Const $N = 1000000
Global Const $WORDS = Ceiling($N / 32)
Global $aMask[32], $aFromMask[32], $aToMask[32]
Local $b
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

Global $aScatter[100000]
Local $seed = 123456789
For $k = 0 To 99999
	$seed = Mod($seed * 1103515245 + 12345, 2147483648)
	$aScatter[$k] = Mod($seed, $N)
Next

; Pattern 1: step 10 ; Pattern 2: range 250000..749999 ; Pattern 3: scatter
Func MarkFlag(ByRef $aMark, $pattern)
	Local $i, $k
	If $pattern = 1 Then
		For $i = 0 To $N - 1 Step 10
			$aMark[$i] = 1
		Next
	ElseIf $pattern = 2 Then
		For $i = 250000 To 749999
			$aMark[$i] = 1
		Next
	Else
		For $k = 0 To 99999
			$aMark[$aScatter[$k]] = 1
		Next
	EndIf
EndFunc

Func MarkStruct(ByRef $t, $pattern)
	Local $i, $k, $w, $b, $j, $wFrom, $wTo, $mFrom, $mTo
	If $pattern = 1 Then
		For $i = 0 To $N - 1 Step 10
			$w = BitShift($i, 5)
			$b = BitAND($i, 31)
			DllStructSetData($t, 'array', BitOR(DllStructGetData($t, 'array', $w + 1), $aMask[$b]), $w + 1)
		Next
	ElseIf $pattern = 2 Then
		$wFrom = BitShift(250000, 5)
		$wTo = BitShift(749999, 5)
		$mFrom = $aFromMask[BitAND(250000, 31)]
		$mTo = $aToMask[BitAND(749999, 31)]
		DllStructSetData($t, 'array', BitOR(DllStructGetData($t, 'array', $wFrom + 1), $mFrom), $wFrom + 1)
		For $j = $wFrom + 1 To $wTo - 1
			DllStructSetData($t, 'array', -1, $j + 1)
		Next
		DllStructSetData($t, 'array', BitOR(DllStructGetData($t, 'array', $wTo + 1), $mTo), $wTo + 1)
	Else
		For $k = 0 To 99999
			$i = $aScatter[$k]
			$w = BitShift($i, 5)
			$b = BitAND($i, 31)
			DllStructSetData($t, 'array', BitOR(DllStructGetData($t, 'array', $w + 1), $aMask[$b]), $w + 1)
		Next
	EndIf
EndFunc

Func MarkArray(ByRef $aWords, $pattern)
	Local $i, $k, $w, $b, $j, $wFrom, $wTo, $mFrom, $mTo
	If $pattern = 1 Then
		For $i = 0 To $N - 1 Step 10
			$w = BitShift($i, 5)
			$b = BitAND($i, 31)
			$aWords[$w] = BitOR($aWords[$w], $aMask[$b])
		Next
	ElseIf $pattern = 2 Then
		$wFrom = BitShift(250000, 5)
		$wTo = BitShift(749999, 5)
		$mFrom = $aFromMask[BitAND(250000, 31)]
		$mTo = $aToMask[BitAND(749999, 31)]
		If $wFrom = $wTo Then
			$aWords[$wFrom] = BitOR($aWords[$wFrom], BitAND($mFrom, $mTo))
		Else
			$aWords[$wFrom] = BitOR($aWords[$wFrom], $mFrom)
			For $j = $wFrom + 1 To $wTo - 1
				$aWords[$j] = -1
			Next
			$aWords[$wTo] = BitOR($aWords[$wTo], $mTo)
		EndIf
	Else
		For $k = 0 To 99999
			$i = $aScatter[$k]
			$w = BitShift($i, 5)
			$b = BitAND($i, 31)
			$aWords[$w] = BitOR($aWords[$w], $aMask[$b])
		Next
	EndIf
EndFunc

Func Checksum(ByRef $a, $n)
	Local $s = 0, $i
	For $i = 0 To $n - 1
		$s += $a[$i]
	Next
	Return $s
EndFunc

Func RunFlag($pattern)
	Local $aMark[$N]
	MarkFlag($aMark, $pattern)
	Local $a = $aSrc
	$a[$N - 1] = $a[$N - 1] ; force copy-on-write before timer
	Local $h = TimerInit(), $iKept = 0, $i
	For $i = 0 To $N - 1
		If $aMark[$i] = 0 Then
			If $i <> $iKept Then $a[$iKept] = $a[$i]
			$iKept += 1
		EndIf
	Next
	ReDim $a[$iKept]
	Local $t = TimerDiff($h)
	Return $iKept & '|' & Round($t, 1) & '|' & Checksum($a, $iKept)
EndFunc

Func RunStructNaive($pattern)
	Local $tBits = DllStructCreate('uint array[' & $WORDS & ']')
	MarkStruct($tBits, $pattern)
	Local $a = $aSrc
	$a[$N - 1] = $a[$N - 1]
	Local $h = TimerInit(), $iKept = 0, $i, $w, $b
	For $i = 0 To $N - 1
		$w = BitShift($i, 5)
		$b = BitAND($i, 31)
		If BitAND(DllStructGetData($tBits, 'array', $w + 1), $aMask[$b]) = 0 Then
			If $i <> $iKept Then $a[$iKept] = $a[$i]
			$iKept += 1
		EndIf
	Next
	ReDim $a[$iKept]
	Local $t = TimerDiff($h)
	Return $iKept & '|' & Round($t, 1) & '|' & Checksum($a, $iKept)
EndFunc

Func RunStructCached($pattern)
	Local $tBits = DllStructCreate('uint array[' & $WORDS & ']')
	MarkStruct($tBits, $pattern)
	Local $a = $aSrc
	$a[$N - 1] = $a[$N - 1]
	Local $h = TimerInit(), $iKept = 0, $w, $i, $b, $iWord, $iBase, $iEnd
	For $w = 0 To $WORDS - 1
		$iWord = DllStructGetData($tBits, 'array', $w + 1)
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
	Local $t = TimerDiff($h)
	Return $iKept & '|' & Round($t, 1) & '|' & Checksum($a, $iKept)
EndFunc

Func RunArrayCached($pattern)
	Local $aWords[$WORDS]
	MarkArray($aWords, $pattern)
	Local $a = $aSrc
	$a[$N - 1] = $a[$N - 1]
	Local $h = TimerInit(), $iKept = 0, $w, $i, $b, $iWord, $iBase, $iEnd
	For $w = 0 To $WORDS - 1
		$iWord = $aWords[$w]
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
	Local $t = TimerDiff($h)
	Return $iKept & '|' & Round($t, 1) & '|' & Checksum($a, $iKept)
EndFunc

Func RunBytes($pattern)
	Local $tBytes = DllStructCreate('byte array[' & $N & ']')
	Local $i, $k
	If $pattern = 1 Then
		For $i = 0 To $N - 1 Step 10
			DllStructSetData($tBytes, 1, 1, $i + 1)
		Next
	ElseIf $pattern = 2 Then
		For $i = 250000 To 749999
			DllStructSetData($tBytes, 1, 1, $i + 1)
		Next
	Else
		For $k = 0 To 99999
			DllStructSetData($tBytes, 1, 1, $aScatter[$k] + 1)
		Next
	EndIf
	Local $a = $aSrc
	$a[$N - 1] = $a[$N - 1]
	Local $h = TimerInit(), $iKept = 0
	For $i = 0 To $N - 1
		If DllStructGetData($tBytes, 1, $i + 1) = 0 Then
			If $i <> $iKept Then $a[$iKept] = $a[$i]
			$iKept += 1
		EndIf
	Next
	ReDim $a[$iKept]
	Local $t = TimerDiff($h)
	Return $iKept & '|' & Round($t, 1) & '|' & Checksum($a, $iKept)
EndFunc

Func Report($patternName, $variant, $res, ByRef $ref)
	Local $p = StringSplit($res, '|')
	If $ref = '' Then $ref = $p[1] & '|' & $p[3]
	Local $ok = ($ref = $p[1] & '|' & $p[3]) ? 'OK' : 'MISMATCH'
	ConsoleWrite('  ' & StringFormat('%-22s', $variant) & ' kept=' & $p[1] & '  time=' & _
		StringFormat('%7s', $p[2]) & ' ms  ' & $ok & @CRLF)
EndFunc

Local $s1, $s2, $s3
ConsoleWrite('=== P1 step 10 (100,000 deletions) ===' & @CRLF)
Report('P1', 'flag array', RunFlag(1), $s1)
Report('P1', 'struct naive', RunStructNaive(1), $s1)
Report('P1', 'struct word-cached', RunStructCached(1), $s1)
Report('P1', 'array word-cached', RunArrayCached(1), $s1)
Report('P1', 'byte struct', RunBytes(1), $s1)

ConsoleWrite('=== P2 range 250000..749999 (500,000 deletions) ===' & @CRLF)
Report('P2', 'flag array', RunFlag(2), $s2)
Report('P2', 'struct naive', RunStructNaive(2), $s2)
Report('P2', 'struct word-cached', RunStructCached(2), $s2)
Report('P2', 'array word-cached', RunArrayCached(2), $s2)
Report('P2', 'byte struct', RunBytes(2), $s2)

ConsoleWrite('=== P3 scatter 100,000 unsorted indices ===' & @CRLF)
Report('P3', 'flag array', RunFlag(3), $s3)
Report('P3', 'struct naive', RunStructNaive(3), $s3)
Report('P3', 'struct word-cached', RunStructCached(3), $s3)
Report('P3', 'array word-cached', RunArrayCached(3), $s3)
Report('P3', 'byte struct', RunBytes(3), $s3)
