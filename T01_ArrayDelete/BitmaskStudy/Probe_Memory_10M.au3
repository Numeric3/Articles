; Probe_Memory_10M.au3 - real PrivateUsage at N = 10,000,000 rows.
; Author: Numeric1
Opt('MustDeclareVars', 1)
#include <WinAPIProc.au3>

Func Priv()
	Local $a = _WinAPI_GetProcessMemoryInfo()
	Return $a[9]
EndFunc

Func CaseFlag($label, $n, $step)
	Local $p0 = Priv()
	Local $a[$n]
	For $i = 0 To $n - 1 Step $step
		$a[$i] = 1
	Next
	Local $d = Round((Priv() - $p0) / 1024)
	ConsoleWrite(StringFormat('%-38s : %8d KB (%6.1f MB)', $label, $d, $d / 1024) & @CRLF)
	Return $a[0]
EndFunc

Func CaseStructUint($label, $words)
	Local $p0 = Priv()
	Local $t = DllStructCreate('uint array[' & $words & ']')
	For $j = 1 To $words
		DllStructSetData($t, 1, -1, $j)
	Next
	Local $d = Round((Priv() - $p0) / 1024)
	ConsoleWrite(StringFormat('%-38s : %8d KB (%6.1f MB)', $label, $d, $d / 1024) & @CRLF)
	Return $t
EndFunc

Func CaseArrayUint($label, $words)
	Local $p0 = Priv()
	Local $a[$words]
	For $j = 0 To $words - 1
		$a[$j] = -1
	Next
	Local $d = Round((Priv() - $p0) / 1024)
	ConsoleWrite(StringFormat('%-38s : %8d KB (%6.1f MB)', $label, $d, $d / 1024) & @CRLF)
	Return $a[0]
EndFunc

Func CaseStructByte($label, $n)
	Local $p0 = Priv()
	Local $t = DllStructCreate('byte array[' & $n & ']')
	For $j = 1 To $n
		DllStructSetData($t, 1, 1, $j)
	Next
	Local $d = Round((Priv() - $p0) / 1024)
	ConsoleWrite(StringFormat('%-38s : %8d KB (%6.1f MB)', $label, $d, $d / 1024) & @CRLF)
	Return $t
EndFunc

Local $base = Priv()
ConsoleWrite('baseline Private = ' & Round($base / 1024) & ' KB' & @CRLF)
CaseFlag('flag 10M empty', 10000000, 20000000)
CaseFlag('flag 10M, 1M marked (step 10)', 10000000, 10)
CaseFlag('flag 10M, all marked', 10000000, 1)
CaseStructUint('DllStruct uint32 312500 all set', 312500)
CaseArrayUint('array uint32 312500 all set', 312500)
CaseStructByte('DllStruct byte 10M all 1', 10000000)
ConsoleWrite('after cases Private = ' & Round(Priv() / 1024) & ' KB' & @CRLF)
