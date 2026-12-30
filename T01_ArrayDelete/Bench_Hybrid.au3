;============================================================================
; Bench_Hybrid.au3 - whole-function timing of the production hybrid paths.
; Usage: AutoIt3.exe Bench_Hybrid.au3 <flag|mask|public> <1|2|3> [N]
;   pattern 1 = every 10th row (array index form, N/10 entries)
;   pattern 2 = middle half (range string, N/2 rows deleted)
;   pattern 3 = 100,000 unsorted indices (array index form)
; Default N = 1,000,000. Author: Numeric1
;============================================================================
Opt('MustDeclareVars', 1)
#include "ArrayDeleteEx.au3"

Local $sMode = $CmdLine[1], $iPattern = Number($CmdLine[2]), $N = ($CmdLine[0] >= 3) ? Number($CmdLine[3]) : 1000000
Local $aSrc[$N]
For $i = 0 To $N - 1
	$aSrc[$i] = $i
Next
Local $vRange
If $iPattern = 1 Then
	Local $cnt = Int(($N + 9) / 10)
	Dim $vRange[$cnt + 1]
	$vRange[0] = $cnt
	Local $k = 1
	For $i = 0 To $N - 1 Step 10
		$vRange[$k] = $i
		$k += 1
	Next
ElseIf $iPattern = 2 Then
	$vRange = Int($N / 4) & '-' & (Int($N * 3 / 4) - 1)
Else
	Local $aScatter[100000], $seed = 123456789
	For $k = 0 To 99999
		$seed = Mod($seed * 1103515245 + 12345, 2147483648)
		$aScatter[$k] = Mod($seed, $N)
	Next
	Dim $vRange[100001]
	$vRange[0] = 100000
	For $k = 0 To 99999
		$vRange[$k + 1] = $aScatter[$k]
	Next
EndIf
Local $a = $aSrc
$a[$N - 1] = $a[$N - 1]
Local $h = TimerInit(), $ret
Switch $sMode
	Case 'flag'
		$ret = __ArrayDeleteEx_Flag($a, $vRange)
	Case 'mask'
		$ret = __ArrayDeleteEx_Bitmask($a, $vRange)
	Case Else
		$ret = _ArrayDeleteEx($a, $vRange)
EndSwitch
Local $dt = TimerDiff($h), $err = @error
ConsoleWrite($sMode & '|' & $iPattern & '|' & $N & '|' & Round($dt, 1) & '|' & $ret & '|' & $err & '|' & UBound($a) & @CRLF)
