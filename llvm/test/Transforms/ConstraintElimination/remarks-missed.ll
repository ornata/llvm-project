; RUN: opt -passes=constraint-elimination \
; RUN:   -pass-remarks-missed=constraint-elimination -disable-output %s 2>&1 \
; RUN:   | FileCheck %s --implicit-check-not=remark
; RUN: opt -passes=constraint-elimination -S %s -o %t.off
; RUN: opt -passes=constraint-elimination -pass-remarks-output=%t.yaml -S %s -o %t.on
; RUN: diff %t.off %t.on

declare void @llvm.trap()
declare void @use(i64)
declare { i64, i1 } @llvm.sadd.with.overflow.i64(i64, i64)

; CHECK: remark: checks.c:3:5: check not proven: could not show i < n on this path{{$}}
define void @kept_check(i64 %i, i64 %n) !dbg !10 {
entry:
    #dbg_value(i64 %i, !11, !DIExpression(), !13)
    #dbg_value(i64 %n, !12, !DIExpression(), !13)
  %small = icmp ult i64 %i, 10
  br i1 %small, label %check, label %out

check:
  %ok = icmp ult i64 %i, %n
  br i1 %ok, label %out, label %trap, !dbg !14

trap:
  call void @llvm.trap()
  unreachable

out:
  ret void
}

; The trap is on the true edge, so the check is the inverse compare.
; CHECK: remark: checks.c:7:5: check not proven: could not show i >= 0 on this path{{$}}
define void @trap_if_true(i64 %i) !dbg !20 {
entry:
    #dbg_value(i64 %i, !21, !DIExpression(), !22)
  %neg = icmp slt i64 %i, 0
  br i1 %neg, label %trap, label %out, !dbg !23

trap:
  call void @llvm.trap()
  unreachable

out:
  ret void
}

; Both checks of a logical AND that traps when false: precondition(i >= 0 &&
; j < n).
; CHECK: remark: checks.c:11:5: check not proven: could not show i >= 0 on this path{{$}}
; CHECK: remark: checks.c:11:5: check not proven: could not show j < n on this path{{$}}
define void @logical_and(i64 %i, i64 %j, i64 %n) !dbg !30 {
entry:
    #dbg_value(i64 %i, !31, !DIExpression(), !34)
    #dbg_value(i64 %j, !32, !DIExpression(), !34)
    #dbg_value(i64 %n, !33, !DIExpression(), !34)
  %a = icmp sge i64 %i, 0
  %b = icmp slt i64 %j, %n
  %and = select i1 %a, i1 %b, i1 false
  br i1 %and, label %out, label %trap, !dbg !35

trap:
  call void @llvm.trap()
  unreachable

out:
  ret void
}

; The second use is proven by the first; the remark is at the first branch.
; CHECK: remark: checks.c:15:5: check not proven: could not show i < n on this path{{$}}
define void @two_uses(i64 %i, i64 %n) !dbg !40 {
entry:
    #dbg_value(i64 %i, !41, !DIExpression(), !43)
    #dbg_value(i64 %n, !42, !DIExpression(), !43)
  %c = icmp ult i64 %i, %n
  br i1 %c, label %a, label %trap, !dbg !44

a:
  br i1 %c, label %out, label %trap, !dbg !45

trap:
  call void @llvm.trap()
  unreachable

out:
  ret void
}

; x > 10 is implied by x > 5, so the AND/OR fallback folds the OR to x > 5,
; which is the check that stays.
; CHECK: remark: checks.c:19:5: check not proven: could not show x <= 5 on this path{{$}}
define void @or_fallback(i64 %x) !dbg !50 {
entry:
    #dbg_value(i64 %x, !51, !DIExpression(), !52)
  %a = icmp ugt i64 %x, 10
  %b = icmp ugt i64 %x, 5
  %or = or i1 %a, %b
  br i1 %or, label %trap, label %out, !dbg !53

trap:
  call void @llvm.trap()
  unreachable

out:
  ret void
}

; Swift: precondition(a < b) with a user-defined < inlined: the remark is at
; the precondition, in the caller's names.
; CHECK: remark: checks.c:24:5: check not proven: could not show a < b on this path{{$}}
define void @inlined_operator(i64 %a, i64 %b) !dbg !60 {
entry:
    #dbg_value(i64 %a, !61, !DIExpression(), !63)
    #dbg_value(i64 %b, !62, !DIExpression(), !63)
  %lt = icmp slt i64 %a, %b, !dbg !66
  br i1 %lt, label %out, label %trap, !dbg !67

trap:
  call void @llvm.trap()
  unreachable

out:
  ret void
}

; An overflow check in two nested loops.
; CHECK: remark: checks.c:30:9: overflow check not proven: could not show i + k cannot overflow on this path (in 2 nested loops){{$}}
define void @nested_loops(i64 %n, i64 %k) !dbg !70 {
entry:
    #dbg_value(i64 %k, !72, !DIExpression(), !73)
  br label %outer

outer:
  %j = phi i64 [ 0, %entry ], [ %j.next, %outer.latch ]
  br label %inner

inner:
  %i = phi i64 [ 0, %outer ], [ %i.next, %inner.latch ]
    #dbg_value(i64 %i, !71, !DIExpression(), !73)
  %s = call { i64, i1 } @llvm.sadd.with.overflow.i64(i64 %i, i64 %k), !dbg !74
  %o = extractvalue { i64, i1 } %s, 1, !dbg !74
  br i1 %o, label %trap, label %inner.latch, !dbg !74

inner.latch:
  %v = extractvalue { i64, i1 } %s, 0
  call void @use(i64 %v)
  %i.next = add i64 %i, 1
  %i.done = icmp eq i64 %i.next, %n
  br i1 %i.done, label %outer.latch, label %inner

outer.latch:
  %j.next = add i64 %j, 1
  %j.done = icmp eq i64 %j.next, %n
  br i1 %j.done, label %out, label %outer

trap:
  call void @llvm.trap()
  unreachable

out:
  ret void
}

; No check: a compare that decides no branch to a trap.
define i1 @no_branch(i64 %i, i64 %n) !dbg !100 {
    #dbg_value(i64 %i, !101, !DIExpression(), !103)
    #dbg_value(i64 %n, !102, !DIExpression(), !103)
  %c = icmp ult i64 %i, %n
  ret i1 %c
}

; No check: both edges trap.
define void @trap_both_edges(i64 %i, i64 %n) !dbg !110 {
entry:
    #dbg_value(i64 %i, !111, !DIExpression(), !113)
    #dbg_value(i64 %n, !112, !DIExpression(), !113)
  %c = icmp ult i64 %i, %n
  br i1 %c, label %t1, label %t2, !dbg !114

t1:
  call void @llvm.trap()
  unreachable

t2:
  call void @llvm.trap()
  unreachable
}

; No check: an unreachable block with no call is an assumption.
define void @assumption(i64 %i, i64 %n) !dbg !120 {
entry:
    #dbg_value(i64 %i, !121, !DIExpression(), !123)
    #dbg_value(i64 %n, !122, !DIExpression(), !123)
  %c = icmp ult i64 %i, %n
  br i1 %c, label %out, label %never, !dbg !124

never:
  unreachable

out:
  ret void
}

; No check: an AND that traps when true does not trap on either operand alone.
define void @and_trap_if_true(i64 %i, i64 %n) !dbg !130 {
entry:
    #dbg_value(i64 %i, !131, !DIExpression(), !133)
    #dbg_value(i64 %n, !132, !DIExpression(), !133)
  %a = icmp ult i64 %i, %n
  %b = icmp ugt i64 %i, 3
  %and = and i1 %a, %b
  br i1 %and, label %trap, label %out, !dbg !134

trap:
  call void @llvm.trap()
  unreachable

out:
  ret void
}

; No check: an AND under an OR traps on neither operand alone.
define void @and_under_or(i64 %i, i64 %n, i1 %c) !dbg !140 {
entry:
    #dbg_value(i64 %i, !141, !DIExpression(), !143)
    #dbg_value(i64 %n, !142, !DIExpression(), !143)
  %a = icmp ult i64 %i, %n
  %b = icmp ugt i64 %i, 3
  %and = and i1 %a, %b
  %or = or i1 %and, %c
  br i1 %or, label %out, label %trap, !dbg !144

trap:
  call void @llvm.trap()
  unreachable

out:
  ret void
}

; No check: a logical op with another use is not followed to the branch.
define i1 @shared_and(i64 %i, i64 %n) !dbg !150 {
entry:
    #dbg_value(i64 %i, !151, !DIExpression(), !153)
    #dbg_value(i64 %n, !152, !DIExpression(), !153)
  %a = icmp ult i64 %i, %n
  %b = icmp ugt i64 %i, 3
  %and = and i1 %a, %b
  br i1 %and, label %out, label %trap, !dbg !154

trap:
  call void @llvm.trap()
  unreachable

out:
  ret i1 %and
}

!llvm.dbg.cu = !{!0}
!llvm.module.flags = !{!2}

!0 = distinct !DICompileUnit(language: DW_LANG_C11, file: !1, producer: "clang", isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!1 = !DIFile(filename: "checks.c", directory: "/src")
!2 = !{i32 2, !"Debug Info Version", i32 3}
!3 = !DISubroutineType(types: !{})
!4 = !DIBasicType(name: "long", size: 64, encoding: DW_ATE_signed)
!10 = distinct !DISubprogram(name: "kept_check", scope: !1, file: !1, line: 1, type: !3, unit: !0, spFlags: DISPFlagDefinition)
!11 = !DILocalVariable(name: "i", arg: 1, scope: !10, file: !1, line: 1, type: !4)
!12 = !DILocalVariable(name: "n", arg: 2, scope: !10, file: !1, line: 1, type: !4)
!13 = !DILocation(line: 1, column: 1, scope: !10)
!14 = !DILocation(line: 3, column: 5, scope: !10)
!20 = distinct !DISubprogram(name: "trap_if_true", scope: !1, file: !1, line: 6, type: !3, unit: !0, spFlags: DISPFlagDefinition)
!21 = !DILocalVariable(name: "i", arg: 1, scope: !20, file: !1, line: 6, type: !4)
!22 = !DILocation(line: 6, column: 1, scope: !20)
!23 = !DILocation(line: 7, column: 5, scope: !20)
!30 = distinct !DISubprogram(name: "logical_and", scope: !1, file: !1, line: 10, type: !3, unit: !0, spFlags: DISPFlagDefinition)
!31 = !DILocalVariable(name: "i", arg: 1, scope: !30, file: !1, line: 10, type: !4)
!32 = !DILocalVariable(name: "j", arg: 2, scope: !30, file: !1, line: 10, type: !4)
!33 = !DILocalVariable(name: "n", arg: 3, scope: !30, file: !1, line: 10, type: !4)
!34 = !DILocation(line: 10, column: 1, scope: !30)
!35 = !DILocation(line: 11, column: 5, scope: !30)
!40 = distinct !DISubprogram(name: "two_uses", scope: !1, file: !1, line: 14, type: !3, unit: !0, spFlags: DISPFlagDefinition)
!41 = !DILocalVariable(name: "i", arg: 1, scope: !40, file: !1, line: 14, type: !4)
!42 = !DILocalVariable(name: "n", arg: 2, scope: !40, file: !1, line: 14, type: !4)
!43 = !DILocation(line: 14, column: 1, scope: !40)
!44 = !DILocation(line: 15, column: 5, scope: !40)
!45 = !DILocation(line: 16, column: 5, scope: !40)
!50 = distinct !DISubprogram(name: "or_fallback", scope: !1, file: !1, line: 18, type: !3, unit: !0, spFlags: DISPFlagDefinition)
!51 = !DILocalVariable(name: "x", arg: 1, scope: !50, file: !1, line: 18, type: !4)
!52 = !DILocation(line: 18, column: 1, scope: !50)
!53 = !DILocation(line: 19, column: 5, scope: !50)
!60 = distinct !DISubprogram(name: "inlined_operator", scope: !1, file: !1, line: 22, type: !3, unit: !0, spFlags: DISPFlagDefinition)
!61 = !DILocalVariable(name: "a", arg: 1, scope: !60, file: !1, line: 22, type: !4)
!62 = !DILocalVariable(name: "b", arg: 2, scope: !60, file: !1, line: 22, type: !4)
!63 = !DILocation(line: 22, column: 1, scope: !60)
!64 = distinct !DISubprogram(name: "<", scope: !1, file: !1, line: 40, type: !3, unit: !0, spFlags: DISPFlagDefinition)
!65 = distinct !DILocation(line: 24, column: 18, scope: !60)
!66 = !DILocation(line: 41, column: 3, scope: !64, inlinedAt: !65)
!67 = !DILocation(line: 24, column: 5, scope: !60)
!70 = distinct !DISubprogram(name: "nested_loops", scope: !1, file: !1, line: 27, type: !3, unit: !0, spFlags: DISPFlagDefinition)
!71 = !DILocalVariable(name: "i", scope: !70, file: !1, line: 29, type: !4)
!72 = !DILocalVariable(name: "k", arg: 2, scope: !70, file: !1, line: 27, type: !4)
!73 = !DILocation(line: 27, column: 1, scope: !70)
!74 = !DILocation(line: 30, column: 9, scope: !70)
!100 = distinct !DISubprogram(name: "no_branch", scope: !1, file: !1, line: 50, type: !3, unit: !0, spFlags: DISPFlagDefinition)
!101 = !DILocalVariable(name: "i", arg: 1, scope: !100, file: !1, line: 50, type: !4)
!102 = !DILocalVariable(name: "n", arg: 2, scope: !100, file: !1, line: 50, type: !4)
!103 = !DILocation(line: 50, column: 1, scope: !100)
!104 = !DILocation(line: 51, column: 5, scope: !100)
!110 = distinct !DISubprogram(name: "trap_both_edges", scope: !1, file: !1, line: 55, type: !3, unit: !0, spFlags: DISPFlagDefinition)
!111 = !DILocalVariable(name: "i", arg: 1, scope: !110, file: !1, line: 55, type: !4)
!112 = !DILocalVariable(name: "n", arg: 2, scope: !110, file: !1, line: 55, type: !4)
!113 = !DILocation(line: 55, column: 1, scope: !110)
!114 = !DILocation(line: 56, column: 5, scope: !110)
!120 = distinct !DISubprogram(name: "assumption", scope: !1, file: !1, line: 60, type: !3, unit: !0, spFlags: DISPFlagDefinition)
!121 = !DILocalVariable(name: "i", arg: 1, scope: !120, file: !1, line: 60, type: !4)
!122 = !DILocalVariable(name: "n", arg: 2, scope: !120, file: !1, line: 60, type: !4)
!123 = !DILocation(line: 60, column: 1, scope: !120)
!124 = !DILocation(line: 61, column: 5, scope: !120)
!130 = distinct !DISubprogram(name: "and_trap_if_true", scope: !1, file: !1, line: 65, type: !3, unit: !0, spFlags: DISPFlagDefinition)
!131 = !DILocalVariable(name: "i", arg: 1, scope: !130, file: !1, line: 65, type: !4)
!132 = !DILocalVariable(name: "n", arg: 2, scope: !130, file: !1, line: 65, type: !4)
!133 = !DILocation(line: 65, column: 1, scope: !130)
!134 = !DILocation(line: 66, column: 5, scope: !130)
!140 = distinct !DISubprogram(name: "and_under_or", scope: !1, file: !1, line: 70, type: !3, unit: !0, spFlags: DISPFlagDefinition)
!141 = !DILocalVariable(name: "i", arg: 1, scope: !140, file: !1, line: 70, type: !4)
!142 = !DILocalVariable(name: "n", arg: 2, scope: !140, file: !1, line: 70, type: !4)
!143 = !DILocation(line: 70, column: 1, scope: !140)
!144 = !DILocation(line: 71, column: 5, scope: !140)
!150 = distinct !DISubprogram(name: "shared_and", scope: !1, file: !1, line: 75, type: !3, unit: !0, spFlags: DISPFlagDefinition)
!151 = !DILocalVariable(name: "i", arg: 1, scope: !150, file: !1, line: 75, type: !4)
!152 = !DILocalVariable(name: "n", arg: 2, scope: !150, file: !1, line: 75, type: !4)
!153 = !DILocation(line: 75, column: 1, scope: !150)
!154 = !DILocation(line: 76, column: 5, scope: !150)
