;============================================================================
; Probe_BitSemantics.au3 - AutoIt 3.3.18.0 bit/integer/struct semantics
; required to prove the bitmask design safe. Author: Numeric1
;============================================================================
Opt('MustDeclareVars', 1)

Func Show($label, $v)
	ConsoleWrite($label & ' = ' & $v & ' [' & VarGetType($v) & ']' & @CRLF)
EndFunc

Show('BitShift(1, 31)', BitShift(1, 31))
Show('BitShift(1, -31)', BitShift(1, -31))
Show('2^31', 2 ^ 31)
Show('0xFFFFFFFF', 0xFFFFFFFF)
Show('BitAND(2^31, 2^31)', BitAND(2 ^ 31, 2 ^ 31))
Show('BitOR(2147483647, 2^31)', BitOR(2147483647, 2 ^ 31))
Show('Hex(-2147483648, 16)', Hex(-2147483648, 16))
Show('Int(2147483648)', Int(2147483648))

Local $tU = DllStructCreate('uint array[2]')
DllStructSetData($tU, 1, 4294967295, 1)
DllStructSetData($tU, 1, -1, 2)
Show('struct uint 4294967295 ->', DllStructGetData($tU, 1, 1))
Show('struct uint -1 ->', DllStructGetData($tU, 1, 2))
Show('4294967295 = -1', (DllStructGetData($tU, 1, 2) = -1))
Show('4294967295 = 4294967295', (DllStructGetData($tU, 1, 2) = 4294967295))
Local $tI = DllStructCreate('int array[2]')
DllStructSetData($tI, 1, -1, 1)
Show('struct int -1 ->', DllStructGetData($tI, 1, 1))

; Empty string comparison used by unassigned AutoIt array elements
Local $aEmptyElem[2]
Show('unassigned array elem = 0', ($aEmptyElem[1] = 0))

; Bit matrix 0..31: all-ones, zero and single-bit word vs every mask
Local $aMask[32], $iFails = 0, $b
For $b = 0 To 31
	$aMask[$b] = BitShift(1, -$b)
Next
For $b = 0 To 31
	If BitAND(-1, $aMask[$b]) = 0 Then $iFails += 1
	If BitAND(0, $aMask[$b]) <> 0 Then $iFails += 1
	If BitAND($aMask[$b], $aMask[$b]) = 0 Then $iFails += 1
Next
ConsoleWrite('bit matrix 0..31 failures = ' & $iFails & @CRLF)

Show('DllStructGetSize(uint array[1000000])', DllStructGetSize(DllStructCreate('uint array[1000000]')))
Show('DllStructGetSize(byte array[1000000])', DllStructGetSize(DllStructCreate('byte array[1000000]')))
Local $tZero = DllStructCreate('uint array[0]')
Show('DllStructGetSize(uint array[0])', DllStructGetSize($tZero))
Local $aZero[3] = [1, 2, 3]
ReDim $aZero[0]
ConsoleWrite('ReDim to 0: UBound=' & UBound($aZero) & ' @error=' & @error & @CRLF)
If $iFails = 0 Then Exit 0
Exit 1
