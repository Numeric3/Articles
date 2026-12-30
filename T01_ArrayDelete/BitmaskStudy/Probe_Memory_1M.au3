; Probe_Memory_1M.au3 - clean per-structure private memory at N = 1,000,000.
; Each case is allocated and filled inside its own function, then freed.
; Author: Numeric1
Opt('MustDeclareVars', 1)
#include <WinAPIProc.au3>

Func Priv()
	Local $a = _WinAPI_GetProcessMemoryInfo()
	Return $a[9]
EndFunc

Func CaseFlag($label, $step)
	Local $p0 = Priv()
	Local $a[1000000]
	For $i = 0 To 999999 Step $step
		$a[$i] = 1
	Next
	Local $d = Round((Priv() - $p0) / 1024)
	ConsoleWrite(StringFormat('%-36s : %7d KB', $label, $d) & @CRLF)
	Return $a[0]
EndFunc

Func CaseData($label)
	Local $p0 = Priv()
	Local $a[1000000]
	For $i = 0 To 999999
		$a[$i] = $i
	Next
	Local $d = Round((Priv() - $p0) / 1024)
	ConsoleWrite(StringFormat('%-36s : %7d KB', $label, $d) & @CRLF)
	Return $a[0]
EndFunc

Func CaseStructUint($label, $setWords)
	Local $p0 = Priv()
	Local $t = DllStructCreate('uint array[31250]')
	Local $v = 0
	For $j = 1 To $setWords
		DllStructSetData($t, 'array', -1, $j)
	Next
	Local $d = Round((Priv() - $p0) / 1024)
	ConsoleWrite(StringFormat('%-36s : %7d KB', $label, $d) & @CRLF)
	Return $t
EndFunc

Func CaseArrayUint($label, $setWords)
	Local $p0 = Priv()
	Local $a[31250]
	For $j = 0 To $setWords - 1
		$a[$j] = -1
	Next
	Local $d = Round((Priv() - $p0) / 1024)
	ConsoleWrite(StringFormat('%-36s : %7d KB', $label, $d) & @CRLF)
	Return $a[0]
EndFunc

Func CaseByte($label)
	Local $p0 = Priv()
	Local $t = DllStructCreate('byte array[1000000]')
	For $j = 1 To 1000000
		DllStructSetData($t, 1, 1, $j)
	Next
	Local $d = Round((Priv() - $p0) / 1024)
	ConsoleWrite(StringFormat('%-36s : %7d KB', $label, $d) & @CRLF)
	Return $t
EndFunc

Local $base = Priv()
ConsoleWrite('baseline Private = ' & Round($base / 1024) & ' KB' & @CRLF)
CaseData('data 1M ints 0..999999')
CaseFlag('flag 1M empty (step > N)', 2000000)
CaseFlag('flag 1M, 100k marked', 10)
CaseFlag('flag 1M, 500k marked', 2)
CaseFlag('flag 1M, all marked', 1)
CaseStructUint('DllStruct uint32 31250 empty', 0)
CaseStructUint('DllStruct uint32 31250 all set', 31250)
CaseStructUint('DllStruct uint32 31250 10%', 3125)
CaseArrayUint('array uint32 31250 empty', 0)
CaseArrayUint('array uint32 31250 all set', 31250)
CaseArrayUint('array uint32 31250 10%', 3125)
CaseByte('DllStruct byte 1M all 1')
ConsoleWrite('after cases Private = ' & Round(Priv() / 1024) & ' KB' & @CRLF)
