; RUN: opt -passes=correlated-propagation -pass-remarks-missed=correlated-value-propagation -disable-output %s 2>&1 | FileCheck %s --check-prefix=REMARK --implicit-check-not=remark
; RUN: opt -passes=correlated-propagation -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes=correlated-propagation -S %s | FileCheck %s --check-prefix=IR
; RUN: opt -passes=correlated-propagation -pass-remarks-missed=correlated-value-propagation -S %s 2>/dev/null | FileCheck %s --check-prefix=IR

; REMARK: remark: remarks.c:3:38: signed division not made unsigned: dividend 'lengthInBits' may be negative; a non-negative dividend would allow it
; REMARK: remark: remarks.c:4:38: signed remainder not made unsigned: dividend 'lengthInBits' may be negative; a non-negative dividend would allow it
; REMARK: remark: remarks.c:12:12: signed division not made unsigned: dividend may be negative; a non-negative dividend would allow it
; REMARK: remark: remarks.c:22:31: 64-bit remainder not narrowed to 32 bits: dividend 'longvalue' needs 64 bits; narrower operands allow it
; REMARK: remark: remarks.c:23:30: 64-bit division not narrowed to 32 bits: dividend 'longvalue' needs 64 bits; narrower operands allow it
; REMARK: remark: remarks.c:32:9: 64-bit remainder not narrowed to 32 bits: divisor 'n' needs 64 bits; narrower operands allow it
; REMARK: remark: remarks.c:50:10: 64-bit remainder not narrowed to 32 bits: divisor '__bc' needs 64 bits (inlined from '__constrain_hash'); narrower operands allow it
; REMARK: remark: remarks.c:62:10: 64-bit remainder not narrowed to 32 bits: divisor needs 64 bits (inlined from '__constrain_hash'); narrower operands allow it

; YAML-LABEL: Name: SDivNotUnsigned
; YAML-NEXT:  DebugLoc: { File: remarks.c, Line: 3, Column: 38 }
; YAML-NEXT:  Function: words
; YAML:       - Dividend: lengthInBits
; YAML-LABEL: Name: SRemNotUnsigned
; YAML-NEXT:  DebugLoc: { File: remarks.c, Line: 4, Column: 38 }
; YAML-NEXT:  Function: words
; YAML-LABEL: Name: SDivNotUnsigned
; YAML-NEXT:  DebugLoc: { File: remarks.c, Line: 12, Column: 12 }
; YAML-NEXT:  Function: other_names
; YAML-NOT:   - Dividend:
; YAML:       - DividendMin: '-100000'
; YAML:       - DividendMax: '99'
; YAML-LABEL: Name: URemNotNarrowed
; YAML-NEXT:  DebugLoc: { File: remarks.c, Line: 22, Column: 31 }
; YAML-NEXT:  Function: digits
; YAML:       - Width: '64'
; YAML:       - NarrowWidth: '32'
; YAML:       - Dividend: longvalue
; YAML:       - DividendBits: '64'
; YAML-LABEL: Name: UDivNotNarrowed
; YAML-NEXT:  DebugLoc: { File: remarks.c, Line: 23, Column: 30 }
; YAML-LABEL: Name: URemNotNarrowed
; YAML-NEXT:  DebugLoc: { File: remarks.c, Line: 32, Column: 9 }
; YAML-NEXT:  Function: grid_index
; YAML:       - Divisor: n
; YAML:       - DivisorBits: '64'
; YAML-LABEL: Name: URemNotNarrowed
; YAML-NEXT:  DebugLoc: { File: remarks.c, Line: 50, Column: 10 }
; YAML-NEXT:  Function: find_bucket
; YAML:       - Divisor: __bc
; YAML:       - Inlined: __constrain_hash
; YAML:       - InlinedLoc: '__hash_table:170:76'
; YAML-NEXT:    DebugLoc: { File: __hash_table, Line: 170, Column: 76 }
; YAML-LABEL: Name: URemNotNarrowed
; YAML-NEXT:  DebugLoc: { File: remarks.c, Line: 62, Column: 10 }
; YAML-NEXT:  Function: find_bucket_template
; YAML:       - Inlined: __constrain_hash
; YAML:       - InlinedName: '__constrain_hash<unsigned long>'

; int wordsToSend = lengthInBits / 32;
; int remainingBits = lengthInBits % 32;
define i32 @words(i32 %lengthInBits) !dbg !10 {
; IR-LABEL: @words(
; IR:         sdiv i32 %lengthInBits, 32
; IR:         srem i32 %lengthInBits, 32
    #dbg_value(i32 %lengthInBits, !11, !DIExpression(), !12)
  %wordsToSend = sdiv i32 %lengthInBits, 32, !dbg !13
  %remainingBits = srem i32 %lengthInBits, 32, !dbg !14
  %r = add i32 %wordsToSend, %remainingBits
  ret i32 %r
}

; The same code after `if (lengthInBits < 0) return 0;`.
define i32 @words_guarded(i32 %lengthInBits) {
; IR-LABEL: @words_guarded(
; IR:         udiv i32 %lengthInBits, 32
; IR:         urem i32 %lengthInBits, 32
entry:
  %neg = icmp slt i32 %lengthInBits, 0
  br i1 %neg, label %exit, label %body

body:
  %wordsToSend = sdiv i32 %lengthInBits, 32
  %remainingBits = srem i32 %lengthInBits, 32
  %r = add i32 %wordsToSend, %remainingBits
  ret i32 %r

exit:
  ret i32 0
}

; Neither record names %x: one describes %x / 2, the other belongs to an
; inlined copy of another function.
define i32 @other_names(i32 range(i32 -100000, 100) %x) !dbg !20 {
    #dbg_value(i32 %x, !21, !DIExpression(DW_OP_constu, 2, DW_OP_div, DW_OP_stack_value), !22)
    #dbg_value(i32 %x, !41, !DIExpression(), !42)
  %d = sdiv i32 %x, 4, !dbg !23
  ret i32 %d
}

; do {
;   *(--bufpt) = cset[longvalue % base];
;   longvalue = longvalue / base;
; } while (longvalue > 0);
define i64 @digits(i64 %longvalue, i8 %base.byte) !dbg !30 {
; IR-LABEL: @digits(
; IR:         urem i64 %longvalue, %base
; IR:         udiv i64 %longvalue, %base
    #dbg_value(i64 %longvalue, !31, !DIExpression(), !32)
  %base = zext i8 %base.byte to i64
  %digit = urem i64 %longvalue, %base, !dbg !33
  %next = udiv i64 %longvalue, %base, !dbg !34
  %r = add i64 %digit, %next
  ret i64 %r
}

; The same code with a longvalue that fits in 32 bits.
define i64 @digits_small(i64 range(i64 0, 4294967296) %longvalue, i8 %base.byte) {
; IR-LABEL: @digits_small(
; IR:         urem i32
; IR:         udiv i32
  %base = zext i8 %base.byte to i64
  %digit = urem i64 %longvalue, %base
  %next = udiv i64 %longvalue, %base
  %r = add i64 %digit, %next
  ret i64 %r
}

; if (i % n == 0)
define i1 @grid_index(i64 range(i64 0, 1000000) %i, i64 %n) !dbg !35 {
; IR-LABEL: @grid_index(
; IR:         urem i64 %i, %n
    #dbg_value(i64 %n, !36, !DIExpression(), !37)
  %rem = urem i64 %i, %n, !dbg !38
  %c = icmp eq i64 %rem, 0
  ret i1 %c
}

; The same code with an n that fits in 32 bits.
define i1 @grid_index_small(i64 range(i64 0, 1000000) %i, i64 range(i64 1, 1000) %n) {
; IR-LABEL: @grid_index_small(
; IR:         urem i32
  %rem = urem i64 %i, %n
  %c = icmp eq i64 %rem, 0
  ret i1 %c
}

; No remark: the unsigned division is no cheaper for a variable divisor.
define i32 @sdiv_variable(i32 %a, i32 %b) {
  %d = sdiv i32 %a, %b
  ret i32 %d
}

; No remark: the backend turns a division by a constant into a multiplication.
define i64 @udiv_constant(i64 range(i64 0, 1099511627776) %x) {
  %d = udiv i64 %x, 10
  ret i64 %d
}

; No remark: a 32-bit division is no slower than a 16-bit one.
define i32 @udiv_32(i32 range(i32 0, 100000) %x, i32 %y) {
  %d = udiv i32 %x, %y
  ret i32 %d
}

; No remark: nothing bounds either operand.
define i64 @udiv_unbounded(i64 %x, i64 %y) {
  %d = udiv i64 %x, %y
  ret i64 %d
}

; The remainder comes from libc++'s __constrain_hash, inlined at line 50.
define i64 @find_bucket(i64 range(i64 0, 4294967296) %h, i64 %bc) !dbg !52 {
    #dbg_value(i64 %bc, !55, !DIExpression(), !56)
  %bucket = urem i64 %h, %bc, !dbg !54
  ret i64 %bucket
}

; The same, inlined from a template: the line leaves its arguments out.
define i64 @find_bucket_template(i64 range(i64 0, 4294967296) %h, i64 %bc) !dbg !57 {
  %bucket = urem i64 %h, %bc, !dbg !59
  ret i64 %bucket
}

!llvm.dbg.cu = !{!0}
!llvm.module.flags = !{!2}

!0 = distinct !DICompileUnit(language: DW_LANG_C11, file: !1, producer: "clang", isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!1 = !DIFile(filename: "remarks.c", directory: "")
!2 = !{i32 2, !"Debug Info Version", i32 3}
!3 = !DISubroutineType(types: !{})
!4 = !DIBasicType(name: "int", size: 32, encoding: DW_ATE_signed)
!5 = !DIBasicType(name: "unsigned long", size: 64, encoding: DW_ATE_unsigned)
!10 = distinct !DISubprogram(name: "words", scope: !1, file: !1, line: 1, type: !3, scopeLine: 1, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!11 = !DILocalVariable(name: "lengthInBits", arg: 1, scope: !10, file: !1, line: 1, type: !4)
!12 = !DILocation(line: 1, column: 1, scope: !10)
!13 = !DILocation(line: 3, column: 38, scope: !10)
!14 = !DILocation(line: 4, column: 38, scope: !10)
!20 = distinct !DISubprogram(name: "other_names", scope: !1, file: !1, line: 10, type: !3, scopeLine: 10, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!21 = !DILocalVariable(name: "half", scope: !20, file: !1, line: 11, type: !4)
!22 = !DILocation(line: 11, column: 1, scope: !20)
!23 = !DILocation(line: 12, column: 12, scope: !20)
!30 = distinct !DISubprogram(name: "digits", scope: !1, file: !1, line: 20, type: !3, scopeLine: 20, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!31 = !DILocalVariable(name: "longvalue", arg: 1, scope: !30, file: !1, line: 20, type: !5)
!32 = !DILocation(line: 20, column: 1, scope: !30)
!33 = !DILocation(line: 22, column: 31, scope: !30)
!34 = !DILocation(line: 23, column: 30, scope: !30)
!35 = distinct !DISubprogram(name: "grid_index", scope: !1, file: !1, line: 30, type: !3, scopeLine: 30, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!36 = !DILocalVariable(name: "n", arg: 2, scope: !35, file: !1, line: 30, type: !5)
!37 = !DILocation(line: 30, column: 1, scope: !35)
!38 = !DILocation(line: 32, column: 9, scope: !35)
!40 = distinct !DISubprogram(name: "callee", scope: !1, file: !1, line: 40, type: !3, scopeLine: 40, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!41 = !DILocalVariable(name: "inlined", arg: 1, scope: !40, file: !1, line: 40, type: !4)
!42 = !DILocation(line: 40, column: 1, scope: !40, inlinedAt: !23)
!50 = distinct !DISubprogram(name: "__constrain_hash", scope: !51, file: !51, line: 169, type: !3, scopeLine: 169, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!51 = !DIFile(filename: "__hash_table", directory: "")
!52 = distinct !DISubprogram(name: "find_bucket", scope: !1, file: !1, line: 48, type: !3, scopeLine: 48, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!53 = !DILocation(line: 50, column: 10, scope: !52)
!54 = !DILocation(line: 170, column: 76, scope: !50, inlinedAt: !53)
!55 = !DILocalVariable(name: "__bc", arg: 2, scope: !50, file: !51, line: 169, type: !5)
!56 = !DILocation(line: 169, column: 1, scope: !50, inlinedAt: !53)
!57 = distinct !DISubprogram(name: "find_bucket_template", scope: !1, file: !1, line: 60, type: !3, scopeLine: 60, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!58 = !DILocation(line: 62, column: 10, scope: !57)
!59 = !DILocation(line: 170, column: 76, scope: !60, inlinedAt: !58)
!60 = distinct !DISubprogram(name: "__constrain_hash<unsigned long>", scope: !51, file: !51, line: 169, type: !3, scopeLine: 169, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
