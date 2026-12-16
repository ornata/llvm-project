; RUN: opt -passes=constraint-elimination -pass-remarks-missed='^constraint-elimination$' -disable-output %s 2>&1 | FileCheck %s --check-prefix=REMARK --implicit-check-not=remark
; RUN: opt -passes=constraint-elimination -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes=constraint-elimination -S %s | FileCheck %s --check-prefix=IR
; RUN: opt -passes=constraint-elimination -pass-remarks-missed='^constraint-elimination$' -S %s 2>/dev/null | FileCheck %s --check-prefix=IR

; A compare deciding a branch to a call of a declared cold noreturn function,
; which the pass could not remove, gets a missed remark with the facts known
; about its values.

; REMARK: remark: window.c:32:5: run-time check 'i < n' not removed: only 'i < m' is known
; REMARK: remark: window.c:72:5: run-time check 'i < n' not removed: known 'i <= n' is not enough
; REMARK: remark: window.c:62:3: run-time check not removed: only 'i < m' is known

; YAML-LABEL: Name: CheckNotRemoved
; YAML-NEXT:  DebugLoc: { File: window.c, Line: 32, Column: 5 }
; YAML-NEXT:  Function: related
; YAML:       - Condition: {{.*}}i < n{{.*}}
; YAML:       - Known: {{.*}}i < m{{.*}}
; YAML:       - Check: icmp
; YAML-NEXT:    DebugLoc: { File: window.c, Line: 32, Column: 5 }
; YAML-NEXT:  - CheckIR: {{.}}ult %i, %n{{.}}
; YAML-NEXT:  - Fact: {{.}}ult %i, %m{{.}}
; YAML-NEXT:  - Failure: call
; YAML-LABEL: Name: CheckNotRemoved
; YAML-NEXT:  DebugLoc: { File: window.c, Line: 72, Column: 5 }
; YAML-NEXT:  Function: not_implied
; YAML:       - Fact: {{.}}ule %i, %n{{.}}
; YAML-LABEL: Name: CheckNotRemoved
; YAML-NEXT:  DebugLoc: { File: window.c, Line: 62, Column: 3 }
; YAML-NEXT:  Function: two_branches
; YAML-NOT:   Name: CheckNotRemoved

; IR-LABEL: @related(
; IR:         %ok = icmp ult i64 %i, %n
; IR-NEXT:    br i1 %ok, label %body, label %fail
; IR-LABEL: @proven(
; IR:         br i1 true, label %body, label %fail

declare void @__assert_rtn(ptr, ptr, i32, ptr) cold noreturn
declare void @panic_bounds_check(i64, i64) cold noreturn
declare void @llvm.trap() cold noreturn
declare void @exit(i32) noreturn

; assert(i < n) where i < m is known, which does not bound i by n.
define void @related(i64 %i, i64 %n, i64 %m) !dbg !40 {
entry:
    #dbg_value(i64 %i, !41, !DIExpression(), !44)
    #dbg_value(i64 %n, !42, !DIExpression(), !44)
    #dbg_value(i64 %m, !43, !DIExpression(), !44)
  %lt.m = icmp ult i64 %i, %m, !dbg !45
  br i1 %lt.m, label %check, label %exit, !dbg !45

check:
  %ok = icmp ult i64 %i, %n, !dbg !46
  br i1 %ok, label %body, label %fail, !dbg !46

body:
  ret void

fail:
  call void @__assert_rtn(ptr null, ptr null, i32 0, ptr null)
  unreachable

exit:
  ret void
}

; assert(i < n) where i <= n is known, which relates i to n but falls short.
define void @not_implied(i64 %i, i64 %n) !dbg !100 {
entry:
    #dbg_value(i64 %i, !101, !DIExpression(), !103)
    #dbg_value(i64 %n, !102, !DIExpression(), !103)
  %le = icmp ule i64 %i, %n, !dbg !104
  br i1 %le, label %check, label %exit, !dbg !104

check:
  %ok = icmp ult i64 %i, %n, !dbg !105
  br i1 %ok, label %body, label %fail, !dbg !105

body:
  ret void

fail:
  call void @__assert_rtn(ptr null, ptr null, i32 0, ptr null)
  unreachable

exit:
  ret void
}

; No remark: nothing is known about i or n, so the remark would only restate
; the check.
define void @nothing_known(i64 %i, i64 %n) !dbg !70 {
entry:
    #dbg_value(i64 %i, !71, !DIExpression(), !73)
    #dbg_value(i64 %n, !72, !DIExpression(), !73)
  %ok = icmp ult i64 %i, %n, !dbg !74
  br i1 %ok, label %body, label %fail, !dbg !74

body:
  ret void

fail:
  call void @__assert_rtn(ptr null, ptr null, i32 0, ptr null)
  unreachable
}

; No remark: the check has no source line, as in code the compiler generated.
define void @no_line(i64 %i, i64 %n, i64 %m) !dbg !80 {
entry:
    #dbg_value(i64 %i, !81, !DIExpression(), !82)
    #dbg_value(i64 %m, !84, !DIExpression(), !82)
  %lt.m = icmp ult i64 %i, %m, !dbg !82
  br i1 %lt.m, label %check, label %exit, !dbg !82

check:
  %ok = icmp ult i64 %i, %n, !dbg !83
  br i1 %ok, label %body, label %fail, !dbg !83

body:
  ret void

fail:
  call void @__assert_rtn(ptr null, ptr null, i32 0, ptr null)
  unreachable

exit:
  ret void
}

; One remark for a compare that decides two branches to a failure.
define void @two_branches(i64 %i, i64 %n, i64 %m, i1 %c) !dbg !90 {
entry:
    #dbg_value(i64 %i, !91, !DIExpression(), !92)
    #dbg_value(i64 %m, !94, !DIExpression(), !92)
  %lt.m = icmp ult i64 %i, %m, !dbg !92
  br i1 %lt.m, label %check, label %exit, !dbg !92

check:
  %ok = icmp ult i64 %i, %n, !dbg !93
  br i1 %c, label %a, label %b

a:
  br i1 %ok, label %body, label %fail, !dbg !93

b:
  br i1 %ok, label %body, label %fail, !dbg !93

body:
  ret void

fail:
  call void @__assert_rtn(ptr null, ptr null, i32 0, ptr null)
  unreachable

exit:
  ret void
}

; No remark: the check is proven.
define void @proven(i64 %i, i64 %n) {
entry:
  %lt = icmp ult i64 %i, %n
  br i1 %lt, label %check, label %exit

check:
  %ok = icmp ult i64 %i, %n
  br i1 %ok, label %body, label %fail

body:
  ret void

fail:
  call void @__assert_rtn(ptr null, ptr null, i32 0, ptr null)
  unreachable

exit:
  ret void
}

; No remark: neither successor fails.
define i32 @no_failure(i64 %i, i64 %n) {
entry:
  %ok = icmp ult i64 %i, %n
  br i1 %ok, label %a, label %b

a:
  ret i32 0

b:
  ret i32 1
}

; No remark: exit is not cold, so this may be the program's own error path.
define void @not_cold(i64 %i, i64 %n) {
entry:
  %ok = icmp ult i64 %i, %n
  br i1 %ok, label %body, label %fail

body:
  ret void

fail:
  call void @exit(i32 1)
  unreachable
}

; No remark: the cold function is defined here, like a usage message.
define void @usage() cold noreturn {
  call void @exit(i32 1)
  unreachable
}

define void @defined_failure(i64 %i, i64 %n) {
entry:
  %ok = icmp ult i64 %i, %n
  br i1 %ok, label %body, label %fail

body:
  ret void

fail:
  call void @usage()
  unreachable
}

; No remark: a loop condition is no check, though the code after the loop
; fails: for (i = 0; i < n; i++) use(i); abort();
define void @loop_then_fail(i64 %n, i64 %m) !dbg !130 {
entry:
    #dbg_value(i64 %n, !131, !DIExpression(), !133)
    #dbg_value(i64 %m, !132, !DIExpression(), !133)
  %n.le = icmp ule i64 %n, %m, !dbg !133
  br i1 %n.le, label %header, label %exit, !dbg !133

header:
  %i = phi i64 [ 0, %entry ], [ %i.next, %latch ]
    #dbg_value(i64 %i, !134, !DIExpression(), !133)
  %more = icmp ult i64 %i, %m, !dbg !135
  br i1 %more, label %latch, label %fail, !dbg !135

latch:
  call void @use(i64 %i)
  %i.next = add i64 %i, 1
  br label %header

fail:
  call void @__assert_rtn(ptr null, ptr null, i32 0, ptr null)
  unreachable

exit:
  ret void
}

declare void @use(i64)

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

!130 = distinct !DISubprogram(name: "loop_then_fail", scope: !1, file: !1, line: 90, type: !6, scopeLine: 90, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!131 = !DILocalVariable(name: "n", arg: 1, scope: !130, file: !1, line: 90, type: !7)
!132 = !DILocalVariable(name: "m", arg: 2, scope: !130, file: !1, line: 90, type: !7)
!133 = !DILocation(line: 91, column: 3, scope: !130)
!134 = !DILocalVariable(name: "i", scope: !130, file: !1, line: 92, type: !7)
!135 = !DILocation(line: 92, column: 17, scope: !130)
