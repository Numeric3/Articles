;============================================================================
; Report_ArrayDelete.au3 - two real bugs in AutoIt's official _ArrayDelete,
; reproduced on AutoIt 3.3.18.0 (x86 and x64).
;
; Usage   : AutoIt3.exe Report_ArrayDelete.au3
; Exit    : number of confirmed bugs (0 = fixed include, 2 = still present)
; Author  : Numeric1
;============================================================================
Opt('MustDeclareVars', 1)
#include <Array.au3>

Local $iBugs = 0

; Bug 1: a repeated index in the range must remove ONE element, as documented
; ("the rows need not be in ascending order and can be duplicated").
Local $aValues[6] = [10, 11, 12, 13, 14, 15]
Local $iSize = _ArrayDelete($aValues, '1;1')
If $iSize = 4 Then
    $iBugs += 1
    ConsoleWrite('BUG 1: _ArrayDelete($aValues, "1;1") returns ' & $iSize & _
        ' instead of 5 -> ' & _ArrayToString($aValues, ',') & @CRLF)
EndIf

; Bug 2: ChrW(0xFAB1) is the internal sentinel used by _ArrayDelete.
; It is also a legal Unicode character, so real data holding it is lost.
Local $aData[4] = [1, ChrW(0xFAB1), 3, 4]
$iSize = _ArrayDelete($aData, 2) ; remove value 3 only
If $aData[1] <> ChrW(0xFAB1) Then
    $iBugs += 1
    ConsoleWrite('BUG 2: data value ChrW(0xFAB1) at index 1 was removed too -> ' & _
        _ArrayToString($aData, ',') & @CRLF)
EndIf

ConsoleWrite(@CRLF & 'bugs confirmed: ' & $iBugs & ' (/2)' & @CRLF)
Exit $iBugs
