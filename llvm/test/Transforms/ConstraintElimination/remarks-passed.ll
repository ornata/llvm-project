; RUN: opt -passes=constraint-elimination -pass-remarks='^constraint-elimination$' -disable-output %s 2>&1 | FileCheck %s --check-prefix=REMARK --implicit-check-not=remark
; RUN: opt -passes=constraint-elimination -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes=constraint-elimination -S %s | FileCheck %s --check-prefix=IR
; RUN: opt -passes=constraint-elimination -pass-remarks='^constraint-elimination$' -S %s 2>/dev/null | FileCheck %s --check-prefix=IR

; A compare the pass replaces with true or false gets a passed remark with
; the facts that imply it.

; REMARK: remark: window.c:6:3: run-time check 'lo <= count' removed: implied by 'hi <= count' and 'lo <= hi'
; REMARK: remark: window.c:13:7: comparison 'i < n' removed: implied by 'm <= n' and 'i < m'
; REMARK: remark: window.c:22:3: run-time check 'i < n' removed: an earlier test shows it
; REMARK: remark: window.c:32:3: run-time check removed: it always passes
; REMARK: remark: window.swift:6:15: run-time check 'count >= lo' removed: implied by 'count >= hi' and 'hi >= lo' (inlined from '_checkIndex')

; YAML-LABEL: Name: CondsRemoved
; YAML-NEXT:  DebugLoc: { File: window.c, Line: 6, Column: 3 }
; YAML-NEXT:  Function: window
; YAML:       - Condition: {{.*}}lo <= count{{.*}}
; YAML:       - Because: {{.*}}hi <= count{{.*}}
; YAML:       - Because: {{.*}}lo <= hi{{.*}}
; YAML:       - Check: icmp
; YAML-NEXT:    DebugLoc: { File: window.c, Line: 6, Column: 3 }
; YAML-NEXT:  - CheckIR: {{.}}ule %lo, %count{{.}}
; YAML-NEXT:  - Fact: {{.}}ule %hi, %count{{.}}
; YAML-NEXT:  - Fact: {{.}}ule %lo, %hi{{.}}
; YAML-LABEL: Name: CondsRemoved
; YAML-NEXT:  DebugLoc: { File: window.c, Line: 13, Column: 7 }
; YAML-LABEL: Name: CondsRemoved
; YAML-NEXT:  DebugLoc: { File: window.c, Line: 22, Column: 3 }
; YAML:       - CheckIR: {{.}}ult %i, %n{{.}}
; YAML-LABEL: Name: CondsRemoved
; YAML-NEXT:  DebugLoc: { File: window.c, Line: 32, Column: 3 }
; YAML-LABEL: Name: CondsRemoved
; YAML-NEXT:  DebugLoc: { File: window.swift, Line: 6, Column: 15 }
; YAML-NEXT:  Function: swift_window
; YAML:       - Inlined: _checkIndex
; YAML:       - Check: icmp
; YAML-NEXT:    DebugLoc: { File: window.swift, Line: 0, Column: 0 }

declare void @__assert_rtn(ptr, ptr, i32, ptr) cold noreturn
declare void @llvm.trap() cold noreturn
declare void @use(i1)

; assert(lo <= hi); assert(hi <= count); assert(lo <= count);
define void @window(i64 %count, i64 %lo, i64 %hi) !dbg !10 {
; IR-LABEL: @window(
; IR:         br i1 true, label %body, label %fail
entry:
    #dbg_value(i64 %count, !11, !DIExpression(), !14)
    #dbg_value(i64 %lo, !12, !DIExpression(), !14)
    #dbg_value(i64 %hi, !13, !DIExpression(), !14)
  %ordered = icmp ule i64 %lo, %hi, !dbg !15
  br i1 %ordered, label %check.hi, label %fail, !dbg !15

check.hi:
  %hi.ok = icmp ule i64 %hi, %count, !dbg !16
  br i1 %hi.ok, label %check.lo, label %fail, !dbg !16

check.lo:
  %lo.ok = icmp ule i64 %lo, %count, !dbg !17
  br i1 %lo.ok, label %body, label %fail, !dbg !17

body:
  ret void

fail:
  call void @__assert_rtn(ptr null, ptr null, i32 0, ptr null)
  unreachable
}

; if (i < m && m <= n) use(i < n);
define void @comparison(i64 %i, i64 %n, i64 %m) !dbg !20 {
; IR-LABEL: @comparison(
; IR:         call void @use(i1 true)
entry:
    #dbg_value(i64 %i, !21, !DIExpression(), !24)
    #dbg_value(i64 %n, !22, !DIExpression(), !24)
    #dbg_value(i64 %m, !23, !DIExpression(), !24)
  %lt.m = icmp ult i64 %i, %m, !dbg !25
  br i1 %lt.m, label %le, label %exit, !dbg !25

le:
  %m.le = icmp ule i64 %m, %n, !dbg !25
  br i1 %m.le, label %then, label %exit, !dbg !25

then:
  %lt.n = icmp ult i64 %i, %n, !dbg !26
  call void @use(i1 %lt.n)
  ret void

exit:
  ret void
}

; if (i < n) assert(!(i >= n)): the compare is replaced with false.
define void @inverted(i64 %i, i64 %n) !dbg !30 {
; IR-LABEL: @inverted(
; IR:         br i1 false, label %fail, label %body
entry:
    #dbg_value(i64 %i, !31, !DIExpression(), !33)
    #dbg_value(i64 %n, !32, !DIExpression(), !33)
  %lt = icmp ult i64 %i, %n, !dbg !34
  br i1 %lt, label %check, label %exit, !dbg !34

check:
  %bad = icmp uge i64 %i, %n, !dbg !35
  br i1 %bad, label %fail, label %body, !dbg !35

body:
  ret void

fail:
  call void @__assert_rtn(ptr null, ptr null, i32 0, ptr null)
  unreachable

exit:
  ret void
}

; The facts have no names, so the remark gives none.
define void @unnamed(i64 %i, i64 %n) !dbg !40 {
entry:
  %lt = icmp ult i64 %i, %n, !dbg !41
  br i1 %lt, label %check, label %exit, !dbg !41

check:
  %ok = icmp ult i64 %i, %n, !dbg !42
  br i1 %ok, label %body, label %fail, !dbg !42

body:
  ret void

fail:
  call void @__assert_rtn(ptr null, ptr null, i32 0, ptr null)
  unreachable

exit:
  ret void
}

; Swift: xs[lo..<hi] with hi checked against the count first.
define void @swift_window(i64 %count, i64 %lo, i64 %hi) !dbg !50 {
entry:
    #dbg_value(i64 %count, !53, !DIExpression(), !54)
    #dbg_value(i64 %lo, !51, !DIExpression(), !54)
    #dbg_value(i64 %hi, !52, !DIExpression(), !54)
  %ordered = icmp ult i64 %hi, %lo, !dbg !55
  br i1 %ordered, label %trap, label %check.hi, !dbg !55

check.hi:
  %hi.bad = icmp ult i64 %count, %hi, !dbg !58
  br i1 %hi.bad, label %trap, label %check.lo, !dbg !58

check.lo:
  %lo.bad = icmp ult i64 %count, %lo, !dbg !59
  br i1 %lo.bad, label %trap, label %body, !dbg !59

body:
  ret void

trap:
  call void @llvm.trap()
  unreachable
}

!llvm.dbg.cu = !{!0, !4}
!llvm.module.flags = !{!9}

!0 = distinct !DICompileUnit(language: DW_LANG_C11, file: !1, producer: "clang", isOptimized: true, emissionKind: FullDebug)
!1 = !DIFile(filename: "window.c", directory: "")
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

!20 = distinct !DISubprogram(name: "comparison", scope: !1, file: !1, line: 10, type: !6, scopeLine: 10, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!21 = !DILocalVariable(name: "i", arg: 1, scope: !20, file: !1, line: 10, type: !7)
!22 = !DILocalVariable(name: "n", arg: 2, scope: !20, file: !1, line: 10, type: !7)
!23 = !DILocalVariable(name: "m", arg: 3, scope: !20, file: !1, line: 10, type: !7)
!24 = !DILocation(line: 10, column: 1, scope: !20)
!25 = !DILocation(line: 11, column: 7, scope: !20)
!26 = !DILocation(line: 13, column: 7, scope: !20)

!30 = distinct !DISubprogram(name: "inverted", scope: !1, file: !1, line: 20, type: !6, scopeLine: 20, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!31 = !DILocalVariable(name: "i", arg: 1, scope: !30, file: !1, line: 20, type: !7)
!32 = !DILocalVariable(name: "n", arg: 2, scope: !30, file: !1, line: 20, type: !7)
!33 = !DILocation(line: 20, column: 1, scope: !30)
!34 = !DILocation(line: 21, column: 7, scope: !30)
!35 = !DILocation(line: 22, column: 3, scope: !30)

!40 = distinct !DISubprogram(name: "unnamed", scope: !1, file: !1, line: 30, type: !6, scopeLine: 30, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!41 = !DILocation(line: 31, column: 7, scope: !40)
!42 = !DILocation(line: 32, column: 3, scope: !40)

!50 = distinct !DISubprogram(name: "windowSum", scope: !5, file: !5, line: 3, type: !6, scopeLine: 3, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !4)
!51 = !DILocalVariable(name: "lo", arg: 2, scope: !50, file: !5, line: 3, type: !7)
!52 = !DILocalVariable(name: "hi", arg: 3, scope: !50, file: !5, line: 3, type: !7)
!53 = !DILocalVariable(name: "count", scope: !50, file: !5, line: 4, type: !7)
!54 = !DILocation(line: 3, column: 1, scope: !50)
!55 = !DILocation(line: 6, column: 15, scope: !50)
!56 = distinct !DISubprogram(name: "_checkIndex", scope: !5, file: !5, type: !6, flags: DIFlagArtificial, spFlags: DISPFlagLocalToUnit | DISPFlagDefinition | DISPFlagOptimized, unit: !4)
!57 = distinct !DILocation(line: 6, column: 15, scope: !50)
!58 = !DILocation(line: 0, scope: !56, inlinedAt: !57)
!60 = distinct !DILocation(line: 6, column: 15, scope: !50)
!59 = !DILocation(line: 0, scope: !56, inlinedAt: !60)
