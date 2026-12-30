;============================================================================
; Bench_Marking.au3 - marking-phase micro-benchmarks: flag array vs bitmask
; structures and marking strategies (per-bit, cached word, bulk range).
; Author: Numeric1
;============================================================================
Opt('MustDeclareVars', 1)

Global Const $N = 1000000
Global $aMask[32], $aFromMask[32], $aToMask[32]
For $b = 0 To 31
	$aMask[$b] = BitShift(1, -$b) ; left shift: b=31 -> -2147483648 (Int32)
Next
$aToMask[0] = $aMask[0]
For $b = 1 To 31
	$aToMask[$b] = BitOR($aToMask[$b - 1], $aMask[$b]) ; bits 0..b
Next
$aFromMask[31] = $aMask[31]
For $b = 30 To 0 Step -1
	$aFromMask[$b] = BitOR($aFromMask[$b + 1], $aMask[$b]) ; bits b..31
Next
Global Const $WORDS = Ceiling($N / 32)

; Deterministic scattered indices (LCG, 100,000 unique-ish values)
Global $aScatter[100000]
Local $seed = 123456789
For $k = 0 To 99999
	$seed = Mod($seed * 1103515245 + 12345, 2147483648)
	$aScatter[$k] = Mod($seed, $N)
Next

Func CountFlag(ByRef $aFlag, $n)
	Local $c = 0
	For $i = 0 To $n - 1
		If $aFlag[$i] Then $c += 1
	Next
	Return $c
EndFunc

Func PopcountStruct(ByRef $t, $words)
	Local $c = 0, $w, $b
	For $j = 1 To $words
		$w = DllStructGetData($t, 'array', $j)
		For $b = 0 To 31
			If BitAND($w, $aMask[$b]) <> 0 Then $c += 1
		Next
	Next
	Return $c
EndFunc

Func PopcountWords(ByRef $aWords, $words)
	Local $c = 0, $w, $b
	For $j = 0 To $words - 1
		$w = $aWords[$j]
		For $b = 0 To 31
			If BitAND($w, $aMask[$b]) <> 0 Then $c += 1
		Next
	Next
	Return $c
EndFunc

Func PopcountStruct64(ByRef $t, $words)
	Local $c = 0, $w, $b
	For $j = 1 To $words
		$w = DllStructGetData($t, 'array', $j)
		For $b = 0 To 31
			If BitAND($w, $aMask[$b]) <> 0 Then $c += 1
			If BitAND(BitShift($w, 32), $aMask[$b]) <> 0 Then $c += 1
		Next
	Next
	Return $c
EndFunc

;---------------------------------------------------------------------------
; P1: step 10 (100,000 marks)
;---------------------------------------------------------------------------
ConsoleWrite('=== P1 step 10 (100,000 marks) ===' & @CRLF)

Local $h
$h = TimerInit()
Local $aFlag[$N]
For $i = 0 To $N - 1 Step 10
	$aFlag[$i] = 1
Next
ConsoleWrite('flag array            : ' & Round(TimerDiff($h), 1) & ' ms  count=' & CountFlag($aFlag, $N) & @CRLF)

$h = TimerInit()
Local $tBits = DllStructCreate('uint array[' & $WORDS & ']')
Local $w, $b
For $i = 0 To $N - 1 Step 10
	$w = BitShift($i, 5)
	$b = BitAND($i, 31)
	DllStructSetData($tBits, 'array', BitOR(DllStructGetData($tBits, 'array', $w + 1), $aMask[$b]), $w + 1)
Next
ConsoleWrite('struct uint32 naive   : ' & Round(TimerDiff($h), 1) & ' ms  count=' & PopcountStruct($tBits, $WORDS) & @CRLF)

$h = TimerInit()
Local $tBits2 = DllStructCreate('uint array[' & $WORDS & ']')
Local $iCurW = -1, $iCurVal = 0
For $i = 0 To $N - 1 Step 10
	$w = BitShift($i, 5)
	If $w <> $iCurW Then
		If $iCurW >= 0 Then DllStructSetData($tBits2, 'array', $iCurVal, $iCurW + 1)
		$iCurW = $w
		$iCurVal = DllStructGetData($tBits2, 'array', $w + 1)
	EndIf
	$iCurVal = BitOR($iCurVal, $aMask[BitAND($i, 31)])
Next
If $iCurW >= 0 Then DllStructSetData($tBits2, 'array', $iCurVal, $iCurW + 1)
ConsoleWrite('struct uint32 cache   : ' & Round(TimerDiff($h), 1) & ' ms  count=' & PopcountStruct($tBits2, $WORDS) & @CRLF)

$h = TimerInit()
Local $aWords[$WORDS]
For $i = 0 To $N - 1 Step 10
	$w = BitShift($i, 5)
	$aWords[$w] = BitOR($aWords[$w], $aMask[BitAND($i, 31)])
Next
ConsoleWrite('array uint32 naive    : ' & Round(TimerDiff($h), 1) & ' ms  count=' & PopcountWords($aWords, $WORDS) & @CRLF)

$h = TimerInit()
Local $aWords2[$WORDS]
$iCurW = -1
$iCurVal = 0
For $i = 0 To $N - 1 Step 10
	$w = BitShift($i, 5)
	If $w <> $iCurW Then
		If $iCurW >= 0 Then $aWords2[$iCurW] = $iCurVal
		$iCurW = $w
		$iCurVal = $aWords2[$w]
	EndIf
	$iCurVal = BitOR($iCurVal, $aMask[BitAND($i, 31)])
Next
If $iCurW >= 0 Then $aWords2[$iCurW] = $iCurVal
ConsoleWrite('array uint32 cache    : ' & Round(TimerDiff($h), 1) & ' ms  count=' & PopcountWords($aWords2, $WORDS) & @CRLF)

$h = TimerInit()
Local $tBytes = DllStructCreate('byte array[' & $N & ']')
For $i = 0 To $N - 1 Step 10
	DllStructSetData($tBytes, 1, 1, $i + 1)
Next
Local $c = 0
For $i = 0 To $N - 1
	If DllStructGetData($tBytes, 1, $i + 1) Then $c += 1
Next
Local $tBytesTime = TimerDiff($h)
ConsoleWrite('byte struct           : ' & Round($tBytesTime, 1) & ' ms (incl verify) count=' & $c & @CRLF)

$h = TimerInit()
Local $tBits64 = DllStructCreate('uint64 array[' & Ceiling($N / 64) & ']')
Local $w64, $b64, $v64
For $i = 0 To $N - 1 Step 10
	$w64 = BitShift($i, 6)
	$b64 = BitAND($i, 63)
	$v64 = DllStructGetData($tBits64, 'array', $w64 + 1)
	; use floating 2^b because AutoIt bit ops are 32-bit: hi/lo split
	DllStructSetData($tBits64, 'array', $v64, $w64 + 1)
Next
; (uint64 per-bit marking not comparable: AutoIt BitOR is 32-bit only)
ConsoleWrite('uint64 bitmask        : skipped for marking (AutoIt BitOR is 32-bit)' & @CRLF)

;---------------------------------------------------------------------------
; P2: contiguous range 250000..749999 (500,000 marks)
;---------------------------------------------------------------------------
ConsoleWrite('=== P2 range 250000..749999 (500,000 marks) ===' & @CRLF)
Local $iFrom = 250000, $iTo = 749999

$h = TimerInit()
Local $aFlagR[$N]
For $i = $iFrom To $iTo
	$aFlagR[$i] = 1
Next
ConsoleWrite('flag array            : ' & Round(TimerDiff($h), 1) & ' ms  count=' & CountFlag($aFlagR, $N) & @CRLF)

$h = TimerInit()
Local $tBitsR = DllStructCreate('uint array[' & $WORDS & ']')
For $i = $iFrom To $iTo
	$w = BitShift($i, 5)
	$b = BitAND($i, 31)
	DllStructSetData($tBitsR, 'array', BitOR(DllStructGetData($tBitsR, 'array', $w + 1), $aMask[$b]), $w + 1)
Next
ConsoleWrite('struct uint32 naive   : ' & Round(TimerDiff($h), 1) & ' ms  count=' & PopcountStruct($tBitsR, $WORDS) & @CRLF)

; Bulk range marking: boundary masks + full middle words
Func RangeMaskStruct(ByRef $t, $from, $to)
	Local $wFrom = BitShift($from, 5), $bFrom = BitAND($from, 31)
	Local $wTo = BitShift($to, 5), $bTo = BitAND($to, 31)
	Local $mFrom = $aFromMask[$bFrom], $mTo = $aToMask[$bTo], $j
	If $wFrom = $wTo Then
		DllStructSetData($t, 'array', BitOR(DllStructGetData($t, 'array', $wFrom + 1), BitAND($mFrom, $mTo)), $wFrom + 1)
	Else
		DllStructSetData($t, 'array', BitOR(DllStructGetData($t, 'array', $wFrom + 1), $mFrom), $wFrom + 1)
		For $j = $wFrom + 1 To $wTo - 1
			DllStructSetData($t, 'array', -1, $j + 1)
		Next
		DllStructSetData($t, 'array', BitOR(DllStructGetData($t, 'array', $wTo + 1), $mTo), $wTo + 1)
	EndIf
EndFunc

$h = TimerInit()
Local $tBitsRb = DllStructCreate('uint array[' & $WORDS & ']')
RangeMaskStruct($tBitsRb, $iFrom, $iTo)
ConsoleWrite('struct uint32 bulk    : ' & Round(TimerDiff($h), 1) & ' ms  count=' & PopcountStruct($tBitsRb, $WORDS) & @CRLF)

Func RangeMaskWords(ByRef $aWords, $from, $to)
	Local $wFrom = BitShift($from, 5), $bFrom = BitAND($from, 31)
	Local $wTo = BitShift($to, 5), $bTo = BitAND($to, 31)
	Local $mFrom = $aFromMask[$bFrom], $mTo = $aToMask[$bTo], $j
	If $wFrom = $wTo Then
		$aWords[$wFrom] = BitOR($aWords[$wFrom], BitAND($mFrom, $mTo))
	Else
		$aWords[$wFrom] = BitOR($aWords[$wFrom], $mFrom)
		For $j = $wFrom + 1 To $wTo - 1
			$aWords[$j] = -1
		Next
		$aWords[$wTo] = BitOR($aWords[$wTo], $mTo)
	EndIf
EndFunc

$h = TimerInit()
Local $aWordsR[$WORDS]
RangeMaskWords($aWordsR, $iFrom, $iTo)
ConsoleWrite('array uint32 bulk     : ' & Round(TimerDiff($h), 1) & ' ms  count=' & PopcountWords($aWordsR, $WORDS) & @CRLF)

; equivalent naive array for comparison
$h = TimerInit()
Local $aWordsR2[$WORDS]
For $i = $iFrom To $iTo
	$w = BitShift($i, 5)
	$aWordsR2[$w] = BitOR($aWordsR2[$w], $aMask[BitAND($i, 31)])
Next
ConsoleWrite('array uint32 naive    : ' & Round(TimerDiff($h), 1) & ' ms  count=' & PopcountWords($aWordsR2, $WORDS) & @CRLF)

$h = TimerInit()
Local $tBytesR = DllStructCreate('byte array[' & $N & ']')
For $i = $iFrom To $iTo
	DllStructSetData($tBytesR, 1, 1, $i + 1)
Next
ConsoleWrite('byte struct           : ' & Round(TimerDiff($h), 1) & ' ms' & @CRLF)

;---------------------------------------------------------------------------
; P3: scattered indices (100,000 unsorted)
;---------------------------------------------------------------------------
ConsoleWrite('=== P3 scattered 100,000 unsorted indices ===' & @CRLF)
$h = TimerInit()
Local $aFlagS[$N]
For $k = 0 To 99999
	$aFlagS[$aScatter[$k]] = 1
Next
ConsoleWrite('flag array            : ' & Round(TimerDiff($h), 1) & ' ms  count=' & CountFlag($aFlagS, $N) & @CRLF)

$h = TimerInit()
Local $tBitsS = DllStructCreate('uint array[' & $WORDS & ']')
For $k = 0 To 99999
	$i = $aScatter[$k]
	$w = BitShift($i, 5)
	DllStructSetData($tBitsS, 'array', BitOR(DllStructGetData($tBitsS, 'array', $w + 1), $aMask[BitAND($i, 31)]), $w + 1)
Next
ConsoleWrite('struct uint32 naive   : ' & Round(TimerDiff($h), 1) & ' ms  count=' & PopcountStruct($tBitsS, $WORDS) & @CRLF)

$h = TimerInit()
Local $aWordsS[$WORDS]
For $k = 0 To 99999
	$i = $aScatter[$k]
	$w = BitShift($i, 5)
	$aWordsS[$w] = BitOR($aWordsS[$w], $aMask[BitAND($i, 31)])
Next
ConsoleWrite('array uint32 naive    : ' & Round(TimerDiff($h), 1) & ' ms  count=' & PopcountWords($aWordsS, $WORDS) & @CRLF)

$h = TimerInit()
Local $tBytesS = DllStructCreate('byte array[' & $N & ']')
For $k = 0 To 99999
	DllStructSetData($tBytesS, 1, 1, $aScatter[$k] + 1)
Next
ConsoleWrite('byte struct           : ' & Round(TimerDiff($h), 1) & ' ms' & @CRLF)

; keep alive
If $aFlag[0] + $aWords[0] + $aWords2[0] + $aWordsR[0] + $aWordsR2[0] + $aWordsS[0] + $tBits + $tBits2 + $tBitsR + $tBitsRb + $tBitsS + $tBytes + $tBytesR + $tBytesS + $tBits64 = -1 Then ConsoleWrite('' & @CRLF)
