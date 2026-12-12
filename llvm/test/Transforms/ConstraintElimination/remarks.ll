; RUN: opt -passes=constraint-elimination -pass-remarks=constraint-elimination \
; RUN:   -disable-output %s 2>&1 | FileCheck %s --implicit-check-not=remark
; RUN: opt -passes=constraint-elimination \
; RUN:   -pass-remarks-analysis=constraint-elimination -disable-output %s 2>&1 \
; RUN:   | FileCheck %s --check-prefix=ANALYSIS --implicit-check-not=remark
; RUN: opt -passes=constraint-elimination -pass-remarks-output=%t.yaml \
; RUN:   -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML < %t.yaml

declare void @panic()
declare void @panic_bounds_check(i64, i64)
declare void @llvm.trap()

; Rust: assert!(n <= a.len()); for i in 0..n { s += a[i]; }
; The slice length %a.1 is the length member of a in the debug info.
; CHECK: remark: checks.rs:13:28: comparison removed: i < a.length is known true on this path
; The assert itself stays; its branch has no location, so the missed remark is
; an analysis remark.
; ANALYSIS: remark: <unknown>:0:0: check not proven: could not show this comparison holds on this path
define i64 @rust_bounds_check_removed(ptr %a.0, i64 %a.1, i64 %n) !dbg !5 {
start:
    #dbg_value(i64 %a.1, !10, !DIExpression(DW_OP_LLVM_fragment, 64, 64), !20)
    #dbg_value(i64 %n, !11, !DIExpression(), !20)
  %n.gt.len = icmp ugt i64 %n, %a.1
  br i1 %n.gt.len, label %assert.fail, label %loop

assert.fail:
  call void @panic() #0
  unreachable

loop:
  %i = phi i64 [ %i.next, %in.bounds ], [ 0, %start ]
  %s = phi i64 [ %s.next, %in.bounds ], [ 0, %start ]
    #dbg_value(i64 %i, !12, !DIExpression(), !20)
  %i.lt.n = icmp ult i64 %i, %n
  br i1 %i.lt.n, label %body, label %exit

exit:
  ret i64 %s

body:
  %i.lt.len = icmp samesign ult i64 %i, %a.1, !dbg !21
  br i1 %i.lt.len, label %in.bounds, label %bounds.fail

in.bounds:
  %i.next = add nuw nsw i64 %i, 1
  %gep = getelementptr inbounds nuw [8 x i8], ptr %a.0, i64 %i
  %v = load i64, ptr %gep, align 8
  %s.next = add i64 %v, %s
  br label %loop

bounds.fail:
  call void @panic_bounds_check(i64 %i, i64 %a.1) #0
  unreachable
}

; The same loop without debug info.
; ANALYSIS: remark: <unknown>:0:0: comparison removed: its result is known true on this path
; ANALYSIS: remark: <unknown>:0:0: check not proven: could not show this comparison holds on this path
define i64 @rust_bounds_check_removed_no_names(ptr %a.0, i64 %a.1, i64 %n) {
start:
  %n.gt.len = icmp ugt i64 %n, %a.1
  br i1 %n.gt.len, label %assert.fail, label %loop

assert.fail:
  call void @panic() #0
  unreachable

loop:
  %i = phi i64 [ %i.next, %in.bounds ], [ 0, %start ]
  %i.lt.n = icmp ult i64 %i, %n
  br i1 %i.lt.n, label %body, label %exit

exit:
  ret i64 0

body:
  %i.lt.len = icmp samesign ult i64 %i, %a.1
  br i1 %i.lt.len, label %in.bounds, label %bounds.fail

in.bounds:
  %i.next = add nuw nsw i64 %i, 1
  br label %loop

bounds.fail:
  call void @panic_bounds_check(i64 %i, i64 %a.1) #0
  unreachable
}

; Rust: a[i], with nothing known about i.
; ANALYSIS: remark: <unknown>:0:0: check not proven: could not show this comparison holds on this path
define i64 @rust_bounds_check_kept(ptr %a.0, i64 %a.1, i64 %i) {
start:
  %i.lt.len = icmp ult i64 %i, %a.1
  br i1 %i.lt.len, label %in.bounds, label %bounds.fail

in.bounds:
  %gep = getelementptr inbounds nuw [8 x i8], ptr %a.0, i64 %i
  %v = load i64, ptr %gep, align 8
  ret i64 %v

bounds.fail:
  call void @panic_bounds_check(i64 %i, i64 %a.1) #0
  unreachable
}

; Swift: if x < n { return x + 1 }; return 0
; CHECK: remark: checks.swift:14:14: overflow check removed: x + 1 cannot overflow on this path
define i64 @swift_overflow_check_removed(i64 %0, i64 %1) !dbg !30 {
entry:
    #dbg_value(i64 %0, !32, !DIExpression(), !35)
  %2 = icmp slt i64 %0, %1
  br i1 %2, label %3, label %done

3:
  %4 = call { i64, i1 } @llvm.sadd.with.overflow.i64(i64 %0, i64 1), !dbg !36
  %5 = extractvalue { i64, i1 } %4, 0
  %6 = extractvalue { i64, i1 } %4, 1
  br i1 %6, label %trap, label %done

trap:
  call void @llvm.trap() #0
  unreachable

done:
  %7 = phi i64 [ 0, %entry ], [ %5, %3 ]
  ret i64 %7
}

; The same function without debug info.
; ANALYSIS: remark: <unknown>:0:0: overflow check removed: this addition cannot overflow on this path
define i64 @swift_overflow_check_removed_no_names(i64 %0, i64 %1) {
entry:
  %2 = icmp slt i64 %0, %1
  br i1 %2, label %3, label %done

3:
  %4 = call { i64, i1 } @llvm.sadd.with.overflow.i64(i64 %0, i64 1)
  %5 = extractvalue { i64, i1 } %4, 0
  %6 = extractvalue { i64, i1 } %4, 1
  br i1 %6, label %trap, label %done

trap:
  call void @llvm.trap() #0
  unreachable

done:
  %7 = phi i64 [ 0, %entry ], [ %5, %3 ]
  ret i64 %7
}

; Swift: x + 1, with nothing known about x.
; The overflow check stays: nothing bounds %0.
; ANALYSIS: remark: <unknown>:0:0: overflow check not proven: could not show this addition cannot overflow on this path
define i64 @swift_overflow_check_kept(i64 %0) {
entry:
  %1 = call { i64, i1 } @llvm.sadd.with.overflow.i64(i64 %0, i64 1)
  %2 = extractvalue { i64, i1 } %1, 0
  %3 = extractvalue { i64, i1 } %1, 1
  br i1 %3, label %trap, label %done

trap:
  call void @llvm.trap() #0
  unreachable

done:
  ret i64 %2
}

; A constant compare operand that a debug record in another function uses.
; ANALYSIS: remark: <unknown>:0:0: comparison removed: its result is known true on this path
define i1 @null_compare_operand_in_debug_record() {
  %c = icmp eq ptr null, null
  ret i1 %c
}

define void @null_in_debug_record() !dbg !40 {
    #dbg_value(ptr null, !41, !DIExpression(), !42)
  ret void
}

; A check at line 0 in an inlined library function is reported at the call
; site, with the caller's names; the library's name for %i is not used.
; CHECK: remark: checks.swift:7:5: comparison removed: i < n is known true on this path (check inside 'subscript')
define i1 @inlined_check(i64 %i, i64 %n) !dbg !50 {
entry:
    #dbg_value(i64 %i, !55, !DIExpression(), !57)
    #dbg_value(i64 %i, !53, !DIExpression(), !56)
    #dbg_value(i64 %n, !54, !DIExpression(), !56)
  %lt = icmp slt i64 %i, %n
  br i1 %lt, label %in, label %out

in:
  %again = icmp slt i64 %i, %n, !dbg !57
  ret i1 %again

out:
  ret i1 false
}

; Only the library function names %i, so the text falls back.
; ANALYSIS: remark: checks.swift:12:9: comparison removed: its result is known true on this path (check inside 'subscript')
define i1 @inlined_check_library_names_only(i64 %i, i64 %n) !dbg !61 {
entry:
    #dbg_value(i64 %i, !55, !DIExpression(), !63)
    #dbg_value(i64 %n, !62, !DIExpression(), !65)
  %lt = icmp slt i64 %i, %n
  br i1 %lt, label %in, label %out

in:
  %again = icmp slt i64 %i, %n, !dbg !63
  ret i1 %again

out:
  ret i1 false
}

; x > 10 and x < 5 cannot both hold, so %dead never runs.
; ANALYSIS: remark: <unknown>:0:0: comparison removed: its result is known false on this path
; CHECK: remark: <unknown>:0:0: comparison removed: this code cannot be reached
define i1 @contradicting_facts(i64 %x) {
entry:
  %gt.10 = icmp sgt i64 %x, 10
  br i1 %gt.10, label %big, label %out

big:
  %lt.5 = icmp slt i64 %x, 5
  br i1 %lt.5, label %dead, label %out

dead:
  %eq.7 = icmp slt i64 %x, 7
  ret i1 %eq.7

out:
  ret i1 false
}

; A check in a helper inlined into its caller names the caller's call site.
; CHECK: remark: checks.swift:31:7: comparison removed: i < n is known true on this path (inlined into 'caller' at checks.swift:40:3)
define i1 @caller(i64 %i, i64 %n) !dbg !70 {
entry:
    #dbg_value(i64 %i, !72, !DIExpression(), !74)
    #dbg_value(i64 %n, !73, !DIExpression(), !74)
  %lt = icmp slt i64 %i, %n
  br i1 %lt, label %in, label %out

in:
  %again = icmp slt i64 %i, %n, !dbg !75
  ret i1 %again

out:
  ret i1 false
}

; Swift: a < b; a < b, with a user-defined < inlined twice. Only the first
; copy's lhs and rhs describe %a and %b, so the second copy's compare names
; neither.
; ANALYSIS: remark: checks.swift:50:3: comparison removed: its result is known true on this path (inlined into 'two_inlined_copies' at checks.swift:61:3)
define i1 @two_inlined_copies(i64 %a, i64 %b) !dbg !80 {
entry:
    #dbg_value(i64 %a, !82, !DIExpression(), !86)
    #dbg_value(i64 %b, !83, !DIExpression(), !86)
  %first = icmp slt i64 %a, %b, !dbg !86
  br i1 %first, label %in, label %out

in:
  %second = icmp slt i64 %a, %b, !dbg !87
  ret i1 %second

out:
  ret i1 false
}

; Swift: var hi = n; while i < n { if i < n { ... }; hi = i }. The loop's phi
; for hi has no record of its own, so hi, which held n on entry, does not
; name n in the loop.
; ANALYSIS: remark: checks.swift:72:5: comparison removed: its result is known true on this path
define void @stale_after_loop(i64 %n) !dbg !90 {
entry:
    #dbg_value(i64 %n, !91, !DIExpression(), !93)
  br label %loop

loop:
  %i = phi i64 [ 0, %entry ], [ %i.next, %body ]
  %hi = phi i64 [ %n, %entry ], [ %i, %body ]
    #dbg_value(i64 %i, !92, !DIExpression(), !95)
  %guard = icmp ult i64 %i, %n
  br i1 %guard, label %body, label %exit

body:
  %again = icmp ult i64 %i, %n, !dbg !94
  call void @use(i1 %again)
  %i.next = add i64 %i, 1
  br label %loop

exit:
  ret void
}

declare void @use(i1)

; YAML:      --- !Passed
; YAML-NEXT: Pass:            constraint-elimination
; YAML-NEXT: Name:            ConditionReplaced
; YAML-NEXT: DebugLoc:        { File: checks.rs, Line: 13, Column: 28 }
; YAML-NEXT: Function:        rust_bounds_check_removed
; YAML-NEXT: Args:
; YAML-NEXT:   - String:          'comparison removed: '
; YAML-NEXT:   - Condition:       'i < a.length'
; YAML-NEXT:   - String:          ' is known '
; YAML-NEXT:   - Result:          'true'
; YAML-NEXT:   - String:          ' on this path'
; YAML-NEXT:   - Predicate:       ult
; YAML-NEXT:   - LHS:             phi
; YAML-NEXT:   - RHS:             a.1
; YAML-NEXT: ...

attributes #0 = { noreturn }

!llvm.dbg.cu = !{!0}
!llvm.module.flags = !{!3, !4}

!0 = distinct !DICompileUnit(language: DW_LANG_Rust, file: !1, producer: "rustc", isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!1 = !DIFile(filename: "checks.rs", directory: "/")
!2 = !DIFile(filename: "checks.swift", directory: "/")
!3 = !{i32 2, !"Debug Info Version", i32 3}
!4 = !{i32 7, !"Dwarf Version", i32 4}
!5 = distinct !DISubprogram(name: "rust_bounds_check_removed", scope: !1, file: !1, line: 9, type: !6, scopeLine: 9, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!6 = !DISubroutineType(types: !{})
!7 = !DIBasicType(name: "usize", size: 64, encoding: DW_ATE_unsigned)
!8 = !DICompositeType(tag: DW_TAG_structure_type, name: "&[u64]", file: !1, size: 128, align: 64, elements: !9)
!9 = !{!13, !14}
!10 = !DILocalVariable(name: "a", arg: 1, scope: !5, file: !1, line: 9, type: !8)
!11 = !DILocalVariable(name: "n", arg: 2, scope: !5, file: !1, line: 9, type: !7)
!12 = !DILocalVariable(name: "i", scope: !5, file: !1, line: 12, type: !7)
!13 = !DIDerivedType(tag: DW_TAG_member, name: "data_ptr", scope: !8, file: !1, baseType: !7, size: 64, align: 64)
!14 = !DIDerivedType(tag: DW_TAG_member, name: "length", scope: !8, file: !1, baseType: !7, size: 64, align: 64, offset: 64)
!20 = !DILocation(line: 9, column: 1, scope: !5)
!21 = !DILocation(line: 13, column: 28, scope: !5)
!30 = distinct !DISubprogram(name: "swift_overflow_check_removed", scope: !2, file: !2, line: 12, type: !6, scopeLine: 12, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!31 = !DIBasicType(name: "Int", size: 64, encoding: DW_ATE_signed)
!32 = !DILocalVariable(name: "x", arg: 1, scope: !30, file: !2, line: 12, type: !31)
!35 = !DILocation(line: 12, column: 1, scope: !30)
!36 = !DILocation(line: 14, column: 14, scope: !30)
!40 = distinct !DISubprogram(name: "null_in_debug_record", scope: !2, file: !2, line: 20, type: !6, scopeLine: 20, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!41 = !DILocalVariable(name: "p", scope: !40, file: !2, line: 20, type: !31)
!42 = !DILocation(line: 20, column: 1, scope: !40)
!50 = distinct !DISubprogram(name: "inlined_check", scope: !2, file: !2, line: 5, type: !6, scopeLine: 5, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!51 = distinct !DISubprogram(name: "subscript", scope: !52, file: !52, type: !6, flags: DIFlagArtificial, spFlags: DISPFlagLocalToUnit | DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!52 = !DIFile(filename: "<compiler-generated>", directory: "")
!53 = !DILocalVariable(name: "i", arg: 1, scope: !50, file: !2, line: 5, type: !31)
!54 = !DILocalVariable(name: "n", arg: 2, scope: !50, file: !2, line: 5, type: !31)
!55 = !DILocalVariable(name: "index", arg: 1, scope: !51, file: !52, type: !31)
!56 = !DILocation(line: 5, column: 1, scope: !50)
!57 = !DILocation(line: 0, scope: !51, inlinedAt: !58)
!58 = distinct !DILocation(line: 7, column: 5, scope: !50)
!61 = distinct !DISubprogram(name: "inlined_check_library_names_only", scope: !2, file: !2, line: 10, type: !6, scopeLine: 10, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!62 = !DILocalVariable(name: "n", arg: 2, scope: !61, file: !2, line: 10, type: !31)
!63 = !DILocation(line: 0, scope: !51, inlinedAt: !64)
!64 = distinct !DILocation(line: 12, column: 9, scope: !61)
!65 = !DILocation(line: 10, column: 1, scope: !61)
!70 = distinct !DISubprogram(name: "caller", scope: !2, file: !2, line: 38, type: !6, scopeLine: 38, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!71 = distinct !DISubprogram(name: "helper", scope: !2, file: !2, line: 30, type: !6, scopeLine: 30, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!72 = !DILocalVariable(name: "i", arg: 1, scope: !71, file: !2, line: 30, type: !31)
!73 = !DILocalVariable(name: "n", arg: 2, scope: !71, file: !2, line: 30, type: !31)
!74 = !DILocation(line: 30, column: 1, scope: !71, inlinedAt: !76)
!75 = !DILocation(line: 31, column: 7, scope: !71, inlinedAt: !76)
!76 = distinct !DILocation(line: 40, column: 3, scope: !70)
!80 = distinct !DISubprogram(name: "two_inlined_copies", scope: !2, file: !2, line: 59, type: !6, scopeLine: 59, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!81 = distinct !DISubprogram(name: "<", scope: !2, file: !2, line: 49, type: !6, scopeLine: 49, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!82 = !DILocalVariable(name: "lhs", arg: 1, scope: !81, file: !2, line: 49, type: !31)
!83 = !DILocalVariable(name: "rhs", arg: 2, scope: !81, file: !2, line: 49, type: !31)
!84 = distinct !DILocation(line: 60, column: 3, scope: !80)
!85 = distinct !DILocation(line: 61, column: 3, scope: !80)
!86 = !DILocation(line: 50, column: 3, scope: !81, inlinedAt: !84)
!87 = !DILocation(line: 50, column: 3, scope: !81, inlinedAt: !85)
!90 = distinct !DISubprogram(name: "stale_after_loop", scope: !2, file: !2, line: 69, type: !6, scopeLine: 69, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!91 = !DILocalVariable(name: "hi", scope: !90, file: !2, line: 70, type: !31)
!92 = !DILocalVariable(name: "i", scope: !90, file: !2, line: 71, type: !31)
!93 = !DILocation(line: 70, column: 3, scope: !90)
!94 = !DILocation(line: 72, column: 5, scope: !90)
!95 = !DILocation(line: 71, column: 3, scope: !90)
