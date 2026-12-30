;============================================================================
; Verify_ExtraCases.au3 - supplementary evidence for the _ArrayDelete audit:
;   A. repeated index in the 1D-array form of $vRange
;   B. unsorted range with a repeated index
;   C. sentinel ChrW(0xFAB1) in column 0 of a 2D array
;   D. contradiction between the official help text and its own example
;
; Usage : AutoIt3.exe Verify_ExtraCases.au3
; Exit  : 0 = all predictions confirmed, 1 = at least one mismatch
; Author: Numeric1
;============================================================================
Opt('MustDeclareVars', 1)
#include <Array.au3>

Local $bPassed = True
Local $iSize, $sGot

;--- A. Repeated index via the 1D-array form ([0] = count) -------------------
ConsoleWrite('=== A. Repeated index via 1D array ===' & @CRLF)
Local $aValues[6] = [10, 11, 12, 13, 14, 15]
Local $aDel[3] = [2, 1, 1] ; two deletions, both on index 1
$iSize = _ArrayDelete($aValues, $aDel)
$sGot = _ArrayToString($aValues, ',')
ConsoleWrite('ret=' & $iSize & ' @error=' & @error & ' -> ' & $sGot & @CRLF)
If $iSize <> 4 Or $sGot <> '10,12,13,14' Then $bPassed = False

;--- B. Unsorted range with a repeated index ---------------------------------
ConsoleWrite('=== B. Unsorted range with duplicate ===' & @CRLF)
Local $b[6] = [10, 11, 12, 13, 14, 15]
$iSize = _ArrayDelete($b, '3;1;1')
$sGot = _ArrayToString($b, ',')
ConsoleWrite('ret=' & $iSize & ' @error=' & @error & ' -> ' & $sGot & @CRLF)
If $iSize <> 3 Or $sGot <> '10,12,14' Then $bPassed = False

;--- C. Sentinel in column 0 of a 2D array ----------------------------------
ConsoleWrite('=== C. Sentinel in 2D column 0 ===' & @CRLF)
Local $d[4][2] = [['a', 1], [ChrW(0xFAB1), 2], ['c', 3], ['d', 4]]
$iSize = _ArrayDelete($d, 2)
$sGot = _ArrayToString($d, ',', 0, -1, @TAB)
ConsoleWrite('ret=' & $iSize & ' @error=' & @error & ' -> ' & $sGot & @CRLF)
If $iSize <> 3 Or $d[0][0] <> 'a' Or $d[1][0] <> 'd' Or $d[2][0] <> ChrW(0xFAB1) Then $bPassed = False

;--- D. Official help example: [3,5,11,13] with count in [0] -----------------
ConsoleWrite('=== D. Official help example ===' & @CRLF)
Local $e[25]
For $i = 0 To 24
    $e[$i] = $i
Next
Local $aDoc[4] = [3, 5, 11, 13]
$iSize = _ArrayDelete($e, $aDoc)
$sGot = _ArrayToString($e, ',')
ConsoleWrite('ret=' & $iSize & ' @error=' & @error & ' -> ' & $sGot & @CRLF)
If $iSize <> 22 Or StringInStr(',' & $sGot & ',', ',3,') = 0 Then $bPassed = False

ConsoleWrite(($bPassed ? 'PASS' : 'FAIL') & @CRLF)
Exit ($bPassed ? 0 : 1)
