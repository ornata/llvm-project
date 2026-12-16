; RUN: opt -passes=correlated-propagation -pass-remarks-missed=correlated-value-propagation -disable-output %s 2>&1 | FileCheck %s --check-prefix=REMARK --implicit-check-not=remark
; RUN: opt -passes=correlated-propagation -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes=correlated-propagation -S %s | FileCheck %s --check-prefix=IR
; RUN: opt -passes=correlated-propagation -pass-remarks-missed=correlated-value-propagation -S %s 2>/dev/null | FileCheck %s --check-prefix=IR

; RUN: opt -passes='correlated-propagation<no-check-remarks>' -pass-remarks-missed=correlated-value-propagation -disable-output %s 2>&1 | count 0
; RUN: opt -passes='correlated-propagation<no-check-remarks>' -print-pipeline-passes -disable-output %s | FileCheck %s --check-prefix=PIPE
; RUN: opt -passes='default<O2>' -print-pipeline-passes -disable-output %s | FileCheck %s --check-prefix=O2

; PIPE: correlated-propagation<no-check-remarks>
; The first run in the pipeline leaves checks for ConstraintElimination, which
; follows it; the second reports them.
; O2: correlated-propagation<no-check-remarks>
; O2: constraint-elimination
; O2: correlated-propagation,

; REMARK: remark: num.rs:489:25: run-time check not removed: index 'i' is between 1 and 43; passes if it is at most 42
; REMARK: remark: <unknown>:0:0: run-time check not removed: length is between 10 and 199; passes if it is at least 100
; REMARK: remark: <unknown>:0:0: run-time check not removed: divisor is between 0 and 999; passes if it is not 0
; REMARK: remark: <unknown>:0:0: run-time check not removed: value is between -1 and 2; passes if it is at least 0
; REMARK: remark: num.rs:4259:13: run-time check not removed: value is between 2 and 99; passes if it is not 2
; REMARK: remark: num.rs:45:20: run-time check not removed: value is between 1 and 43 (inlined from 'subscript.get'); passes if it is at most 42

; YAML-LABEL: Name: CheckNotRemoved
; YAML-NEXT:  DebugLoc: { File: num.rs, Line: 489, Column: 25 }
; YAML-NEXT:  Function: write_pair
; YAML:       - Value: i
; YAML:       - KnownMin: '1'
; YAML:       - KnownMax: '43'
; YAML:       - NeededMax: '42'
; YAML-LABEL: Name: CheckNotRemoved
; YAML-NEXT:  Function: index_len
; YAML:       - KnownMin: '10'
; YAML:       - KnownMax: '199'
; YAML:       - NeededMin: '100'
; YAML-LABEL: Name: CheckNotRemoved
; YAML-NEXT:  Function: divide_by_count
; YAML:       - NeededNot: '0'
; YAML-LABEL: Name: CheckNotRemoved
; YAML-NEXT:  Function: invoke_noreturn
; YAML:       - KnownMin: '-1'
; YAML:       - KnownMax: '2'
; YAML:       - NeededMin: '0'
; YAML:       DebugLoc: { File: num.rs, Line: 45, Column: 20 }
; YAML-NEXT:  Function: line_zero_inlined
; YAML:       - Inlined: subscript.get
; YAML-NOT:   InlinedLoc

declare void @panic_bounds_check(i64, i64) cold noreturn
declare void @llvm.trap() noreturn
declare void @throw_error() cold noreturn
declare void @exit(i32) noreturn
declare i32 @__gxx_personality_v0(...)

; buf[i - 0].write(DECIMAL_PAIRS[pair * 2 + 1]);  with buf of 43 bytes
define void @write_pair(ptr %buf, i64 range(i64 1, 44) %i, i8 %d) !dbg !10 {
; IR-LABEL: @write_pair(
; IR:         br i1 %in.bounds,
entry:
    #dbg_value(i64 %i, !11, !DIExpression(), !12)
  %in.bounds = icmp ult i64 %i, 43, !dbg !13
  br i1 %in.bounds, label %write, label %panic, !dbg !13

write:
  %p = getelementptr inbounds i8, ptr %buf, i64 %i
  store i8 %d, ptr %p
  ret void

panic:
  call void @panic_bounds_check(i64 %i, i64 43)
  unreachable
}

; The same code with an i of at most 42.
define void @write_pair_in_bounds(ptr %buf, i64 range(i64 1, 43) %i, i8 %d) {
; IR-LABEL: @write_pair_in_bounds(
; IR:         br i1 true,
entry:
  %in.bounds = icmp ult i64 %i, 43
  br i1 %in.bounds, label %write, label %panic

write:
  %p = getelementptr inbounds i8, ptr %buf, i64 %i
  store i8 %d, ptr %p
  ret void

panic:
  call void @panic_bounds_check(i64 %i, i64 43)
  unreachable
}

; Most values of i fail the check, but most values of len pass it.
define void @index_len(ptr %buf, i64 range(i64 0, 100) %i, i64 range(i64 10, 200) %len) {
entry:
  %in.bounds = icmp ult i64 %i, %len
  br i1 %in.bounds, label %write, label %panic

write:
  %p = getelementptr inbounds i8, ptr %buf, i64 %i
  store i8 0, ptr %p
  ret void

panic:
  call void @panic_bounds_check(i64 %i, i64 %len)
  unreachable
}

define i64 @divide_by_count(i64 range(i64 0, 4294967296) %total, i64 range(i64 0, 1000) %count) {
entry:
  %zero = icmp eq i64 %count, 0
  br i1 %zero, label %trap, label %divide

divide:
  %q = udiv i64 %total, %count
  ret i64 %q

trap:
  call void @llvm.trap()
  unreachable
}

define void @invoke_noreturn(i32 range(i32 -1, 3) %x) personality ptr @__gxx_personality_v0 {
entry:
  %neg = icmp slt i32 %x, 0
  br i1 %neg, label %throw, label %ok

ok:
  ret void

throw:
  invoke void @throw_error()
          to label %unreachable unwind label %lpad

unreachable:
  unreachable

lpad:
  %lp = landingpad { ptr, i32 } cleanup
  resume { ptr, i32 } %lp
}

; argc holds argc - 1 at the compare, so the remark must not call %argc argc.
define void @reassigned(i32 range(i32 2, 100) %argc) !dbg !20 {
entry:
    #dbg_value(i32 %argc, !21, !DIExpression(), !22)
  %argc.dec = add nsw i32 %argc, -1
    #dbg_value(i32 %argc.dec, !21, !DIExpression(), !22)
  %two = icmp eq i32 %argc, 2, !dbg !23
  br i1 %two, label %panic, label %ok, !dbg !23

ok:
  ret void

panic:
  call void @panic_bounds_check(i64 0, i64 0)
  unreachable
}

; No remark: the other path returns.
define i32 @no_noreturn_call(i64 range(i64 1, 44) %i) {
entry:
  %in.bounds = icmp ult i64 %i, 43
  br i1 %in.bounds, label %a, label %b

a:
  ret i32 0

b:
  ret i32 1
}

; No remark: only the call site is cold, as for exit(1), so the branch may be
; the program's own error path.
define void @cold_call_site(i64 range(i64 1, 44) %i) {
entry:
  %ok = icmp ult i64 %i, 43
  br i1 %ok, label %in, label %fail

in:
  ret void

fail:
  call void @exit(i32 1) cold
  unreachable
}

; No remark: the cold function is defined here, like a usage message.
define void @usage() cold noreturn {
  call void @exit(i32 1)
  unreachable
}

define void @cold_defined(i32 range(i32 2, 100) %argc) {
entry:
  %two = icmp eq i32 %argc, 2
  br i1 %two, label %fail, label %ok

ok:
  ret void

fail:
  call void @usage()
  unreachable
}

; No remark: nothing is known about i, so the remark would restate the check.
define void @nothing_known(i64 %i) {
entry:
  %in.bounds = icmp ult i64 %i, 43
  br i1 %in.bounds, label %ok, label %panic

ok:
  ret void

panic:
  call void @panic_bounds_check(i64 %i, i64 43)
  unreachable
}

; No remark: i may hold more than half the values of its type.
define void @more_than_half(i8 range(i8 0, -1) %i) {
entry:
  %in.bounds = icmp ult i8 %i, 254
  br i1 %in.bounds, label %ok, label %panic

ok:
  ret void

panic:
  call void @llvm.trap()
  unreachable
}

; No remark: most values of i fail the check, which then does its job.
define void @mostly_fails(i64 range(i64 0, 1000) %i) {
entry:
  %in.bounds = icmp ult i64 %i, 10
  br i1 %in.bounds, label %ok, label %panic

ok:
  ret void

panic:
  call void @panic_bounds_check(i64 %i, i64 10)
  unreachable
}

; No remark: with nothing known about i, len's range was never computed.
define void @unknown_lhs(i64 %i, i64 range(i64 0, 10) %len) {
entry:
  %in.bounds = icmp ult i64 %i, %len
  br i1 %in.bounds, label %ok, label %panic

ok:
  ret void

panic:
  call void @panic_bounds_check(i64 %i, i64 %len)
  unreachable
}

; Swift's inlined subscript has no source lines: the remark names the function
; and stays at the call site, without a location inside it.
define void @line_zero_inlined(i64 range(i64 1, 44) %i) !dbg !34 {
entry:
  %in.bounds = icmp ult i64 %i, 43, !dbg !37
  br i1 %in.bounds, label %ok, label %trap

ok:
  ret void

trap:
  call void @llvm.trap()
  unreachable
}

!llvm.dbg.cu = !{!0}
!llvm.module.flags = !{!2}

!0 = distinct !DICompileUnit(language: DW_LANG_Rust, file: !1, producer: "rustc", isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!1 = !DIFile(filename: "num.rs", directory: "")
!2 = !{i32 2, !"Debug Info Version", i32 3}
!3 = !DISubroutineType(types: !{})
!4 = !DIBasicType(name: "usize", size: 64, encoding: DW_ATE_unsigned)
!10 = distinct !DISubprogram(name: "write_pair", scope: !1, file: !1, line: 480, type: !3, scopeLine: 480, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!11 = !DILocalVariable(name: "i", scope: !10, file: !1, line: 485, type: !4)
!12 = !DILocation(line: 485, column: 25, scope: !10)
!13 = !DILocation(line: 489, column: 25, scope: !10)
!20 = distinct !DISubprogram(name: "reassigned", scope: !1, file: !1, line: 4250, type: !3, scopeLine: 4250, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!21 = !DILocalVariable(name: "argc", arg: 1, scope: !20, file: !1, line: 4250, type: !4)
!22 = !DILocation(line: 4250, column: 1, scope: !20)
!23 = !DILocation(line: 4259, column: 13, scope: !20)
!30 = !DIFile(filename: "<compiler-generated>", directory: "")
!31 = distinct !DISubprogram(name: "checkSubscript", scope: !30, file: !30, type: !3, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!32 = distinct !DISubprogram(name: "subscript.get", scope: !30, file: !30, type: !3, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!34 = distinct !DISubprogram(name: "get_item", scope: !1, file: !1, line: 40, type: !3, scopeLine: 40, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!35 = !DILocation(line: 45, column: 20, scope: !34)
!36 = !DILocation(line: 0, scope: !32, inlinedAt: !35)
!37 = !DILocation(line: 0, scope: !31, inlinedAt: !36)
