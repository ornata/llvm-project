; RUN: opt -passes=constraint-elimination -pass-remarks-missed='^constraint-elimination$' -disable-output %s 2>&1 | FileCheck %s --check-prefix=REMARK --implicit-check-not=remark
; RUN: opt -passes=constraint-elimination -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes=constraint-elimination -S %s | FileCheck %s --check-prefix=IR
; RUN: opt -passes=constraint-elimination -pass-remarks-missed='^constraint-elimination$' -S %s 2>/dev/null | FileCheck %s --check-prefix=IR

; A run-time check that a value which may wrap around keeps.

; REMARK: remark: pair.rs:4:16: run-time check 'i < len' not removed: 'i + 1' may wrap; test 'i < len' first; -C overflow-checks=on trades it for an overflow check

; YAML-LABEL: Name: CheckNotRemoved
; YAML-NEXT:  DebugLoc: { File: pair.rs, Line: 4, Column: 16 }
; YAML-NEXT:  Function: pair
; YAML:       - MayWrapText: {{.}}i + 1{{.}}
; YAML:       - CheckIR: {{.}}ult %i, %len{{.}}
; YAML-NEXT:  - Fact: {{.}}ult %next, %len{{.}}
; YAML-NEXT:  - MayWrap: add
; YAML-NEXT:    DebugLoc: { File: pair.rs, Line: 3, Column: 8 }
; YAML-NOT:   Name: CheckNotRemoved

declare void @__assert_rtn(ptr, ptr, i32, ptr) cold noreturn
declare void @panic_bounds_check(i64, i64) cold noreturn
declare void @llvm.trap() cold noreturn
declare void @exit(i32) noreturn

; Rust: if i + 1 < xs.len() { xs[i] ... }, with overflow checks off.
define i64 @pair(ptr %xs, i64 %len, i64 %i) !dbg !20 {
; IR-LABEL: @pair(
; IR:         %in.bounds = icmp ult i64 %i, %len
; IR-NEXT:    br i1 %in.bounds,
entry:
    #dbg_value(i64 %i, !21, !DIExpression(), !23)
    #dbg_value(i64 %len, !22, !DIExpression(), !23)
  %next = add i64 %i, 1, !dbg !24
  %has.next = icmp ult i64 %next, %len, !dbg !24
  br i1 %has.next, label %then, label %exit, !dbg !24

then:
  %in.bounds = icmp ult i64 %i, %len, !dbg !25
  br i1 %in.bounds, label %load, label %panic, !dbg !25

load:
  %p = getelementptr inbounds i64, ptr %xs, i64 %i
  %v = load i64, ptr %p
  ret i64 %v

panic:
  call void @panic_bounds_check(i64 %i, i64 %len)
  unreachable

exit:
  ret i64 0
}

; The same code where i + 1 cannot wrap around: the check is removed.
define i64 @pair_nuw(ptr %xs, i64 %len, i64 %i) {
; IR-LABEL: @pair_nuw(
; IR:         br i1 true, label %load, label %panic
entry:
  %next = add nuw i64 %i, 1
  %has.next = icmp ult i64 %next, %len
  br i1 %has.next, label %then, label %exit

then:
  %in.bounds = icmp ult i64 %i, %len
  br i1 %in.bounds, label %load, label %panic

load:
  %p = getelementptr inbounds i64, ptr %xs, i64 %i
  %v = load i64, ptr %p
  ret i64 %v

panic:
  call void @panic_bounds_check(i64 %i, i64 %len)
  unreachable

exit:
  ret i64 0
}

; The same code testing i < len before i + 1 < len: the check is removed and
; no check is added.
define i64 @pair_tested(ptr %xs, i64 %len, i64 %i) {
; IR-LABEL: @pair_tested(
; IR:         br i1 true, label %load, label %panic
entry:
  %lt = icmp ult i64 %i, %len
  br i1 %lt, label %test.next, label %exit

test.next:
  %next = add i64 %i, 1
  %has.next = icmp ult i64 %next, %len
  br i1 %has.next, label %then, label %exit

then:
  %in.bounds = icmp ult i64 %i, %len
  br i1 %in.bounds, label %load, label %panic

load:
  %p = getelementptr inbounds i64, ptr %xs, i64 %i
  %v = load i64, ptr %p
  ret i64 %v

panic:
  call void @panic_bounds_check(i64 %i, i64 %len)
  unreachable

exit:
  ret i64 0
}

; No remark on wrapping: an add of a constant beyond 32 bits is a range test
; of the compiler's own, here that 2 * i does not overflow.
define i64 @wide_constant(ptr %xs, i64 %len, i64 %i) !dbg !120 {
; IR-LABEL: @wide_constant(
; IR:         br i1 %in.bounds, label %load, label %panic
entry:
    #dbg_value(i64 %i, !121, !DIExpression(), !123)
    #dbg_value(i64 %len, !122, !DIExpression(), !123)
  %biased = add i64 %i, 4611686018427387904, !dbg !124
  %fits = icmp ult i64 %biased, %len, !dbg !124
  br i1 %fits, label %then, label %exit, !dbg !124

then:
  %in.bounds = icmp ult i64 %i, %len, !dbg !125
  br i1 %in.bounds, label %load, label %panic, !dbg !125

load:
  %p = getelementptr inbounds i64, ptr %xs, i64 %i
  %v = load i64, ptr %p
  ret i64 %v

panic:
  call void @panic_bounds_check(i64 %i, i64 %len)
  unreachable

exit:
  ret i64 0
}

!llvm.dbg.cu = !{!0, !2, !4}
!llvm.module.flags = !{!9}

!0 = distinct !DICompileUnit(language: DW_LANG_C11, file: !1, producer: "clang", isOptimized: true, emissionKind: FullDebug)
!1 = !DIFile(filename: "window.c", directory: "")
!2 = distinct !DICompileUnit(language: DW_LANG_Rust, file: !3, producer: "rustc", isOptimized: true, emissionKind: FullDebug)
!3 = !DIFile(filename: "pair.rs", directory: "")
!4 = distinct !DICompileUnit(language: DW_LANG_Swift, file: !5, producer: "swiftc", isOptimized: true, emissionKind: FullDebug)
!5 = !DIFile(filename: "window.swift", directory: "")
!6 = !DISubroutineType(types: !{})
!7 = !DIBasicType(name: "size_t", size: 64, encoding: DW_ATE_unsigned)
!9 = !{i32 2, !"Debug Info Version", i32 3}

!10 = distinct !DISubprogram(name: "window", scope: !1, file: !1, line: 3, type: !6, scopeLine: 3, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!11 = !DILocalVariable(name: "count", arg: 1, scope: !10, file: !1, line: 3, type: !7)
!12 = !DILocalVariable(name: "lo", arg: 2, scope: !10, file: !1, line: 3, type: !7)
!13 = !DILocalVariable(name: "hi", arg: 3, scope: !10, file: !1, line: 3, type: !7)
!14 = !DILocation(line: 3, column: 1, scope: !10)
!15 = !DILocation(line: 4, column: 3, scope: !10)
!16 = !DILocation(line: 5, column: 3, scope: !10)
!17 = !DILocation(line: 6, column: 3, scope: !10)

!20 = distinct !DISubprogram(name: "pair", scope: !3, file: !3, line: 2, type: !6, scopeLine: 2, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!21 = !DILocalVariable(name: "i", arg: 2, scope: !20, file: !3, line: 2, type: !7)
!22 = !DILocalVariable(name: "len", scope: !20, file: !3, line: 2, type: !7)
!23 = !DILocation(line: 2, column: 1, scope: !20)
!24 = !DILocation(line: 3, column: 8, scope: !20)
!25 = !DILocation(line: 4, column: 16, scope: !20)

!30 = distinct !DISubprogram(name: "unrelated", scope: !1, file: !1, line: 20, type: !6, scopeLine: 20, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!31 = !DILocalVariable(name: "i", arg: 1, scope: !30, file: !1, line: 20, type: !7)
!32 = !DILocalVariable(name: "n", arg: 2, scope: !30, file: !1, line: 20, type: !7)
!33 = !DILocation(line: 20, column: 1, scope: !30)
!34 = !DILocation(line: 21, column: 3, scope: !30)

!40 = distinct !DISubprogram(name: "related", scope: !1, file: !1, line: 30, type: !6, scopeLine: 30, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!41 = !DILocalVariable(name: "i", arg: 1, scope: !40, file: !1, line: 30, type: !7)
!42 = !DILocalVariable(name: "n", arg: 2, scope: !40, file: !1, line: 30, type: !7)
!43 = !DILocalVariable(name: "m", arg: 3, scope: !40, file: !1, line: 30, type: !7)
!44 = !DILocation(line: 30, column: 1, scope: !40)
!45 = !DILocation(line: 31, column: 7, scope: !40)
!46 = !DILocation(line: 32, column: 5, scope: !40)

!50 = distinct !DISubprogram(name: "windowSum", scope: !5, file: !5, line: 3, type: !6, scopeLine: 3, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !4)
!51 = !DILocalVariable(name: "lo", arg: 2, scope: !50, file: !5, line: 3, type: !7)
!52 = !DILocalVariable(name: "hi", arg: 3, scope: !50, file: !5, line: 3, type: !7)
!53 = !DILocation(line: 3, column: 1, scope: !50)
!54 = !DILocation(line: 6, column: 15, scope: !50)
!55 = distinct !DISubprogram(name: "_checkIndex", scope: !5, file: !5, type: !6, flags: DIFlagArtificial, spFlags: DISPFlagLocalToUnit | DISPFlagDefinition | DISPFlagOptimized, unit: !4)
!56 = distinct !DILocation(line: 6, column: 15, scope: !50)
!57 = !DILocation(line: 0, scope: !55, inlinedAt: !56)
!59 = distinct !DILocation(line: 6, column: 15, scope: !50)
!60 = !DILocalVariable(name: "count", scope: !50, file: !5, line: 4, type: !7)
!58 = !DILocation(line: 0, scope: !55, inlinedAt: !59)

!70 = distinct !DISubprogram(name: "nothing_known", scope: !1, file: !1, line: 40, type: !6, scopeLine: 40, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!71 = !DILocalVariable(name: "i", arg: 1, scope: !70, file: !1, line: 40, type: !7)
!72 = !DILocalVariable(name: "n", arg: 2, scope: !70, file: !1, line: 40, type: !7)
!73 = !DILocation(line: 40, column: 1, scope: !70)
!74 = !DILocation(line: 41, column: 3, scope: !70)

!80 = distinct !DISubprogram(name: "no_line", scope: !1, file: !1, line: 50, type: !6, scopeLine: 50, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!81 = !DILocalVariable(name: "i", arg: 1, scope: !80, file: !1, line: 50, type: !7)
!82 = !DILocation(line: 51, column: 3, scope: !80)
!83 = !DILocation(line: 0, scope: !80)
!84 = !DILocalVariable(name: "m", arg: 3, scope: !80, file: !1, line: 50, type: !7)

!90 = distinct !DISubprogram(name: "two_branches", scope: !1, file: !1, line: 60, type: !6, scopeLine: 60, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!91 = !DILocalVariable(name: "i", arg: 1, scope: !90, file: !1, line: 60, type: !7)
!92 = !DILocation(line: 61, column: 3, scope: !90)
!93 = !DILocation(line: 62, column: 3, scope: !90)
!94 = !DILocalVariable(name: "m", arg: 3, scope: !90, file: !1, line: 60, type: !7)

!100 = distinct !DISubprogram(name: "not_implied", scope: !1, file: !1, line: 70, type: !6, scopeLine: 70, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!101 = !DILocalVariable(name: "i", arg: 1, scope: !100, file: !1, line: 70, type: !7)
!102 = !DILocalVariable(name: "n", arg: 2, scope: !100, file: !1, line: 70, type: !7)
!103 = !DILocation(line: 70, column: 1, scope: !100)
!104 = !DILocation(line: 71, column: 7, scope: !100)
!105 = !DILocation(line: 72, column: 5, scope: !100)

!110 = distinct !DISubprogram(name: "later_not_check", scope: !1, file: !1, line: 80, type: !6, scopeLine: 80, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!111 = !DILocalVariable(name: "count", arg: 1, scope: !110, file: !1, line: 80, type: !7)
!112 = !DILocalVariable(name: "lo", arg: 2, scope: !110, file: !1, line: 80, type: !7)
!113 = !DILocalVariable(name: "hi", arg: 3, scope: !110, file: !1, line: 80, type: !7)
!114 = !DILocation(line: 80, column: 1, scope: !110)
!115 = !DILocation(line: 81, column: 7, scope: !110)
!116 = !DILocation(line: 82, column: 3, scope: !110)
!117 = !DILocation(line: 83, column: 7, scope: !110)

!120 = distinct !DISubprogram(name: "wide_constant", scope: !3, file: !3, line: 10, type: !6, scopeLine: 10, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!121 = !DILocalVariable(name: "i", arg: 2, scope: !120, file: !3, line: 10, type: !7)
!122 = !DILocalVariable(name: "len", scope: !120, file: !3, line: 10, type: !7)
!123 = !DILocation(line: 10, column: 1, scope: !120)
!124 = !DILocation(line: 11, column: 8, scope: !120)
!125 = !DILocation(line: 12, column: 16, scope: !120)
