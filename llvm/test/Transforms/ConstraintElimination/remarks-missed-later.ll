; RUN: opt -passes=constraint-elimination -pass-remarks-missed='^constraint-elimination$' -disable-output %s 2>&1 | FileCheck %s --check-prefix=REMARK --implicit-check-not=remark
; RUN: opt -passes=constraint-elimination -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes=constraint-elimination -S %s | FileCheck %s --check-prefix=IR
; RUN: opt -passes=constraint-elimination -pass-remarks-missed='^constraint-elimination$' -S %s 2>/dev/null | FileCheck %s --check-prefix=IR

; A run-time check that a fact a later check establishes would remove.

; REMARK: remark: window.c:5:3: run-time check 'lo <= count' not removed: later check 'hi <= count' would cover it; test 'hi <= count' first
; REMARK: remark: window.c:6:3: run-time check 'hi <= count' not removed: only 'lo <= count' and 'lo <= hi' are known
; REMARK: remark: window.swift:6:15: run-time check 'count >= lo' not removed: later check 'count >= hi' would cover it (inlined from '_checkIndex'); precondition(count >= hi) first would remove it
; REMARK: remark: window.swift:6:15: run-time check 'count >= hi' not removed: only 'count >= lo' and 'hi >= lo' are known (inlined from '_checkIndex')
; REMARK: remark: window.c:82:3: run-time check 'lo <= count' not removed: only 'lo <= hi' is known
; REMARK: remark: window.swift:22:15: run-time check on 'lo' not removed: later check on 'hi' would cover it (inlined from '_checkIndex'); a precondition first would remove it
; REMARK: remark: window.swift:22:15: run-time check on 'hi' not removed: only 'lo' is at most the value read from 'xs' and 'hi >= lo' are known (inlined from '_checkIndex')

; YAML-LABEL: Name: CheckNotRemoved
; YAML-NEXT:  DebugLoc: { File: window.c, Line: 5, Column: 3 }
; YAML-NEXT:  Function: window
; YAML:       - Condition: {{.*}}lo <= count{{.*}}
; YAML:       - Later: {{.*}}hi <= count{{.*}}
; YAML:       - Known: {{.*}}lo <= hi{{.*}}
; YAML:       - Check: icmp
; YAML-NEXT:    DebugLoc: { File: window.c, Line: 5, Column: 3 }
; YAML-NEXT:  - CheckIR: {{.}}ule %lo, %count{{.}}
; YAML-NEXT:  - Fact: {{.}}ule %lo, %hi{{.}}
; YAML-NEXT:  - LaterCheck: icmp
; YAML-NEXT:    DebugLoc: { File: window.c, Line: 6, Column: 3 }
; YAML-NEXT:  - LaterLoc: {{.}}window.c:6:3{{.}}
; YAML-NEXT:    DebugLoc: { File: window.c, Line: 6, Column: 3 }
; YAML-NEXT:  - Failure: call
; YAML-LABEL: Name: CheckNotRemoved
; YAML-NEXT:  DebugLoc: { File: window.c, Line: 6, Column: 3 }
; YAML-LABEL: Name: CheckNotRemoved
; YAML-NEXT:  DebugLoc: { File: window.swift, Line: 6, Column: 15 }
; YAML-NEXT:  Function: swift_window
; YAML:       - Later: {{.*}}count >= hi{{.*}}
; YAML:       - Inlined: _checkIndex
; YAML:       - Check: icmp
; YAML-NEXT:    DebugLoc: { File: window.swift, Line: 0, Column: 0 }
; YAML-NEXT:  - CheckIR: {{.}}uge %count, %lo{{.}}
; YAML:       - Failure: call llvm.trap
; YAML-LABEL: Name: CheckNotRemoved
; YAML-NEXT:  DebugLoc: { File: window.swift, Line: 6, Column: 15 }
; YAML-LABEL: Name: CheckNotRemoved
; YAML-NEXT:  DebugLoc: { File: window.c, Line: 82, Column: 3 }
; YAML-LABEL: Name: CheckNotRemoved
; YAML-NEXT:  DebugLoc: { File: window.swift, Line: 22, Column: 15 }
; YAML-NEXT:  Function: swift_window_load
; YAML:       - Condition: {{.*}}lo{{.*}} is at most the value read from {{.*}}xs{{.*}}
; YAML:       - Later: {{.*}}hi{{.*}} is at most the value read from {{.*}}xs{{.*}}

declare void @__assert_rtn(ptr, ptr, i32, ptr) cold noreturn
declare void @panic_bounds_check(i64, i64) cold noreturn
declare void @llvm.trap() cold noreturn
declare void @exit(i32) noreturn

; assert(lo <= hi); assert(lo <= count); assert(hi <= count);
; The second assert follows from the other two, but the third comes after it.
define void @window(i64 %count, i64 %lo, i64 %hi) !dbg !10 {
; IR-LABEL: @window(
; IR:         %lo.ok = icmp ule i64 %lo, %count
; IR-NEXT:    br i1 %lo.ok,
entry:
    #dbg_value(i64 %count, !11, !DIExpression(), !14)
    #dbg_value(i64 %lo, !12, !DIExpression(), !14)
    #dbg_value(i64 %hi, !13, !DIExpression(), !14)
  %ordered = icmp ule i64 %lo, %hi, !dbg !15
  br i1 %ordered, label %check.lo, label %fail, !dbg !15

check.lo:
  %lo.ok = icmp ule i64 %lo, %count, !dbg !16
  br i1 %lo.ok, label %check.hi, label %fail, !dbg !16

check.hi:
  %hi.ok = icmp ule i64 %hi, %count, !dbg !17
  br i1 %hi.ok, label %body, label %fail, !dbg !17

body:
  ret void

fail:
  call void @__assert_rtn(ptr null, ptr null, i32 0, ptr null)
  unreachable
}

; The same asserts with hi <= count tested first: lo <= count is removed.
define void @window_reordered(i64 %count, i64 %lo, i64 %hi) {
; IR-LABEL: @window_reordered(
; IR:         br i1 true, label %body, label %fail
entry:
  %ordered = icmp ule i64 %lo, %hi
  br i1 %ordered, label %check.hi, label %fail

check.hi:
  %hi.ok = icmp ule i64 %hi, %count
  br i1 %hi.ok, label %check.lo, label %fail

check.lo:
  %lo.ok = icmp ule i64 %lo, %count
  br i1 %lo.ok, label %body, label %fail

body:
  ret void

fail:
  call void @__assert_rtn(ptr null, ptr null, i32 0, ptr null)
  unreachable
}

; Swift: xs[lo..<hi], with the library's index checks inlined. The check of
; lo against the count comes before the check of hi.
define void @swift_window(i64 %count, i64 %lo, i64 %hi) !dbg !50 {
entry:
    #dbg_value(i64 %count, !60, !DIExpression(), !53)
    #dbg_value(i64 %lo, !51, !DIExpression(), !53)
    #dbg_value(i64 %hi, !52, !DIExpression(), !53)
  %ordered = icmp ult i64 %hi, %lo, !dbg !54
  br i1 %ordered, label %trap, label %check.lo, !dbg !54

check.lo:
  %lo.bad = icmp ult i64 %count, %lo, !dbg !57
  br i1 %lo.bad, label %trap1, label %check.hi, !dbg !57

check.hi:
  %hi.bad = icmp ult i64 %count, %hi, !dbg !58
  br i1 %hi.bad, label %trap2, label %body, !dbg !58

body:
  ret void

trap:
  call void @llvm.trap()
  unreachable

trap1:
  call void @llvm.trap()
  unreachable

trap2:
  call void @llvm.trap()
  unreachable
}

; The same Swift code with precondition(count >= hi) before the slice: both
; checks of the library are removed, and the precondition is the one check left
; of the three.
define void @swift_window_precondition(i64 %count, i64 %lo, i64 %hi) {
; IR-LABEL: @swift_window_precondition(
; IR:         br i1 false, label %trap1, label %check.hi
; IR:         br i1 false, label %trap2, label %body
entry:
  %ordered = icmp ult i64 %hi, %lo
  br i1 %ordered, label %trap, label %pre

pre:
  %pre.bad = icmp ult i64 %count, %hi
  br i1 %pre.bad, label %trap, label %check.lo

check.lo:
  %lo.bad = icmp ult i64 %count, %lo
  br i1 %lo.bad, label %trap1, label %check.hi

check.hi:
  %hi.bad = icmp ult i64 %count, %hi
  br i1 %hi.bad, label %trap2, label %body

body:
  ret void

trap:
  call void @llvm.trap()
  unreachable

trap1:
  call void @llvm.trap()
  unreachable

trap2:
  call void @llvm.trap()
  unreachable
}

; assert(lo <= count) before if (hi <= count): the later test is no check, so
; testing it first would change the program.
define void @later_not_check(i64 %count, i64 %lo, i64 %hi) !dbg !110 {
entry:
    #dbg_value(i64 %count, !111, !DIExpression(), !114)
    #dbg_value(i64 %lo, !112, !DIExpression(), !114)
    #dbg_value(i64 %hi, !113, !DIExpression(), !114)
  %ordered = icmp ule i64 %lo, %hi, !dbg !115
  br i1 %ordered, label %check.lo, label %exit, !dbg !115

check.lo:
  %lo.ok = icmp ule i64 %lo, %count, !dbg !116
  br i1 %lo.ok, label %test.hi, label %fail, !dbg !116

test.hi:
  %hi.ok = icmp ule i64 %hi, %count, !dbg !117
  br i1 %hi.ok, label %body, label %exit, !dbg !117

body:
  ret void

fail:
  call void @__assert_rtn(ptr null, ptr null, i32 0, ptr null)
  unreachable

exit:
  ret void
}

; Swift: the count is read from the array xs and has no name of its own.
define void @swift_window_load(ptr %xs, i64 %lo, i64 %hi) !dbg !140 {
entry:
    #dbg_value(ptr %xs, !141, !DIExpression(), !144)
    #dbg_value(i64 %lo, !142, !DIExpression(), !144)
    #dbg_value(i64 %hi, !143, !DIExpression(), !144)
  %ordered = icmp ult i64 %hi, %lo, !dbg !145
  br i1 %ordered, label %trap, label %check.lo, !dbg !145

check.lo:
  %count.addr = getelementptr inbounds i8, ptr %xs, i64 16
  %count = load i64, ptr %count.addr, !dbg !147
  %lo.bad = icmp ult i64 %count, %lo, !dbg !147
  br i1 %lo.bad, label %trap1, label %check.hi, !dbg !147

check.hi:
  %hi.bad = icmp ult i64 %count, %hi, !dbg !149
  br i1 %hi.bad, label %trap2, label %body, !dbg !149

body:
  ret void

trap:
  call void @llvm.trap()
  unreachable

trap1:
  call void @llvm.trap()
  unreachable

trap2:
  call void @llvm.trap()
  unreachable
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

!140 = distinct !DISubprogram(name: "windowSumLoad", scope: !5, file: !5, line: 20, type: !6, scopeLine: 20, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !4)
!141 = !DILocalVariable(name: "xs", arg: 1, scope: !140, file: !5, line: 20, type: !7)
!142 = !DILocalVariable(name: "lo", arg: 2, scope: !140, file: !5, line: 20, type: !7)
!143 = !DILocalVariable(name: "hi", arg: 3, scope: !140, file: !5, line: 20, type: !7)
!144 = !DILocation(line: 20, column: 1, scope: !140)
!145 = !DILocation(line: 22, column: 15, scope: !140)
!146 = distinct !DILocation(line: 22, column: 15, scope: !140)
!147 = !DILocation(line: 0, scope: !55, inlinedAt: !146)
!148 = distinct !DILocation(line: 22, column: 15, scope: !140)
!149 = !DILocation(line: 0, scope: !55, inlinedAt: !148)
