;============================================================================
; Probe_OfficialBugs.au3 - bugs 3 and 4 of the official _ArrayDelete.
;
; Usage : AutoIt3.exe Probe_OfficialBugs.au3 3   (safe: reversed range)
;         AutoIt3.exe Probe_OfficialBugs.au3 4   (BLOCKING DIALOG: run only
;                                                 under a watchdog!)
; Author: Numeric1
;============================================================================
Opt('MustDeclareVars', 1)
#include <Array.au3>

Switch $CmdLine[0] > 0 ? $CmdLine[1] : ''
    Case '3'
        ; BUG-3: reversed range '5-3' silently deletes index 0, @error = 0
        Local $a[6] = [10, 11, 12, 13, 14, 15]
        Local $n = _ArrayDelete($a, '5-3')
        ConsoleWrite('reversed 5-3: ret=' & $n & ' @error=' & @error & _
            ' -> ' & _ArrayToString($a, ',') & @CRLF)
    Case '4'
        ; BUG-4: unsorted out-of-bounds '7;2' bypasses the line 433 check
        ; and triggers a blocking runtime error at Array.au3:440.
        Local $b[5] = [10, 11, 12, 13, 14]
        Local $m = _ArrayDelete($b, '7;2')
        ConsoleWrite('unsorted 7;2: ret=' & $m & ' @error=' & @error & @CRLF)
    Case Else
        ConsoleWrite('pass 3 or 4' & @CRLF)
EndSwitch
