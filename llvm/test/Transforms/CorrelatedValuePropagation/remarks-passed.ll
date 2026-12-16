; RUN: opt -passes=correlated-propagation -pass-remarks=correlated-value-propagation -disable-output %s 2>&1 | FileCheck %s --check-prefix=REMARK --implicit-check-not=remark
; RUN: opt -passes=correlated-propagation -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes=correlated-propagation -S %s | FileCheck %s --check-prefix=IR
; RUN: opt -passes=correlated-propagation -pass-remarks=correlated-value-propagation -S %s 2>/dev/null | FileCheck %s --check-prefix=IR

; REMARK: remark: passed.c:3:38: signed division made unsigned: operand signs are known
; REMARK: remark: passed.c:4:38: signed remainder made unsigned: operand signs are known
; REMARK: remark: passed.c:12:20: 64-bit division narrowed to 32 bits: both operands fit
; REMARK: remark: passed.c:20:7: run-time check removed: it always passes
; REMARK: remark: passed.c:30:7: run-time check folded: it always fails

; YAML:       --- !Passed
; YAML-NEXT:  Pass: correlated-value-propagation
; YAML-NEXT:  Name: SDivs
; YAML-NEXT:  DebugLoc: { File: passed.c, Line: 3, Column: 38 }
; YAML-LABEL: Name: SRems
; YAML-LABEL: Name: UDivURemsNarrowed
; YAML-NEXT:  DebugLoc: { File: passed.c, Line: 12, Column: 20 }
; YAML:       - Width: '64'
; YAML:       - NarrowWidth: '32'
; YAML-LABEL: Name: Cmps
; YAML-NEXT:  DebugLoc: { File: passed.c, Line: 20, Column: 7 }
; YAML-LABEL: Name: Cmps
; YAML-NEXT:  DebugLoc: { File: passed.c, Line: 30, Column: 7 }

declare void @panic_bounds_check(i64, i64) cold noreturn

; if (lengthInBits < 0) return 0;
; int wordsToSend = lengthInBits / 32;
; int remainingBits = lengthInBits % 32;
define i32 @words_guarded(i32 %lengthInBits) !dbg !10 {
; IR-LABEL: @words_guarded(
; IR:         udiv i32 %lengthInBits, 32
; IR:         urem i32 %lengthInBits, 32
entry:
  %neg = icmp slt i32 %lengthInBits, 0
  br i1 %neg, label %exit, label %body

body:
  %wordsToSend = sdiv i32 %lengthInBits, 32, !dbg !13
  %remainingBits = srem i32 %lengthInBits, 32, !dbg !14
  %r = add i32 %wordsToSend, %remainingBits
  ret i32 %r

exit:
  ret i32 0
}

define i64 @digits_small(i64 range(i64 0, 4294967296) %longvalue, i8 %base.byte) !dbg !20 {
; IR-LABEL: @digits_small(
; IR:         udiv i32
  %base = zext i8 %base.byte to i64
  %next = udiv i64 %longvalue, %base, !dbg !21
  ret i64 %next
}

define void @write_pair_in_bounds(ptr %buf, i64 range(i64 1, 43) %i) !dbg !30 {
; IR-LABEL: @write_pair_in_bounds(
; IR:         br i1 true,
entry:
  %in.bounds = icmp ult i64 %i, 43, !dbg !31
  br i1 %in.bounds, label %write, label %panic

write:
  %p = getelementptr inbounds i8, ptr %buf, i64 %i
  store i8 0, ptr %p
  ret void

panic:
  call void @panic_bounds_check(i64 %i, i64 43)
  unreachable
}

define void @always_out_of_bounds(ptr %buf, i64 range(i64 50, 60) %i) !dbg !40 {
; IR-LABEL: @always_out_of_bounds(
; IR:         br i1 false,
entry:
  %in.bounds = icmp ult i64 %i, 43, !dbg !41
  br i1 %in.bounds, label %write, label %panic

write:
  %p = getelementptr inbounds i8, ptr %buf, i64 %i
  store i8 0, ptr %p
  ret void

panic:
  call void @panic_bounds_check(i64 %i, i64 43)
  unreachable
}

; No remark: the folded compare does not guard a runtime's failure handler.
define i32 @plain_branch(i64 range(i64 1, 43) %i) {
entry:
  %small = icmp ult i64 %i, 43
  br i1 %small, label %a, label %b

a:
  ret i32 0

b:
  ret i32 1
}

!llvm.dbg.cu = !{!0}
!llvm.module.flags = !{!2}

!0 = distinct !DICompileUnit(language: DW_LANG_C11, file: !1, producer: "clang", isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!1 = !DIFile(filename: "passed.c", directory: "")
!2 = !{i32 2, !"Debug Info Version", i32 3}
!3 = !DISubroutineType(types: !{})
!10 = distinct !DISubprogram(name: "words_guarded", scope: !1, file: !1, line: 1, type: !3, scopeLine: 1, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!13 = !DILocation(line: 3, column: 38, scope: !10)
!14 = !DILocation(line: 4, column: 38, scope: !10)
!20 = distinct !DISubprogram(name: "digits_small", scope: !1, file: !1, line: 10, type: !3, scopeLine: 10, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!21 = !DILocation(line: 12, column: 20, scope: !20)
!30 = distinct !DISubprogram(name: "write_pair_in_bounds", scope: !1, file: !1, line: 18, type: !3, scopeLine: 18, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!31 = !DILocation(line: 20, column: 7, scope: !30)
!40 = distinct !DISubprogram(name: "always_out_of_bounds", scope: !1, file: !1, line: 28, type: !3, scopeLine: 28, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!41 = !DILocation(line: 30, column: 7, scope: !40)
