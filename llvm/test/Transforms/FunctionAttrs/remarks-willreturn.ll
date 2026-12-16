; RUN: opt -passes=function-attrs -pass-remarks-missed=function-attrs -disable-output %s 2>&1 | FileCheck %s --check-prefix=REMARK --implicit-check-not=remark
; RUN: opt -passes=function-attrs -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes=function-attrs -S %s | FileCheck %s --check-prefix=IR
; RUN: opt -passes=function-attrs -pass-remarks-missed=function-attrs -S %s 2>/dev/null | FileCheck %s --check-prefix=IR

; REMARK: remark: remarks.c:10:0: 'sum_list' not marked willreturn: loop or recursion may not end; mark it __attribute__((pure))

; YAML-LABEL: Name: WillReturnLoopNotInferred
; YAML-NEXT:  DebugLoc: { File: remarks.c, Line: 10, Column: 0 }
; YAML-NEXT:  Function: sum_list
; YAML:       - Function: sum_list

declare void @external() nounwind

define i32 @sum_list(ptr %p) memory(read) nounwind !dbg !10 {
entry:
  br label %loop
loop:
  %cur = phi ptr [ %p, %entry ], [ %next, %loop ]
  %next = load ptr, ptr %cur, !dbg !11
  %done = icmp eq ptr %next, null
  br i1 %done, label %exit, label %loop
exit:
  ret i32 0
}

; The lever: a function that only reads memory and is mustprogress is marked.
; Clang gives C functions willreturn through `pure`, not through mustprogress.
; IR: Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(read{{.*}}
; IR-NEXT: define{{.*}} i32 @sum_list_progress(
define i32 @sum_list_progress(ptr %p) memory(read) mustprogress nounwind !dbg !12 {
entry:
  br label %loop
loop:
  %cur = phi ptr [ %p, %entry ], [ %next, %loop ]
  %next = load ptr, ptr %cur, !dbg !13
  %done = icmp eq ptr %next, null
  br i1 %done, label %exit, label %loop
exit:
  ret i32 0
}

; A loop in a function that writes memory has no such lever.
define void @fill(ptr %p, i32 %n) nounwind !dbg !14 {
entry:
  br label %loop
loop:
  %i = phi i32 [ 0, %entry ], [ %inc, %loop ]
  store i32 %i, ptr %p, !dbg !15
  %inc = add i32 %i, 1
  %done = icmp eq i32 %inc, %n
  br i1 %done, label %exit, label %loop
exit:
  ret void
}

; Every call uses the result, so nothing could be removed.
define i32 @result_used(ptr %p) memory(read) nounwind !dbg !26 {
entry:
  br label %loop
loop:
  %cur = phi ptr [ %p, %entry ], [ %next, %loop ]
  %next = load ptr, ptr %cur, !dbg !27
  %done = icmp eq ptr %next, null
  br i1 %done, label %exit, label %loop
exit:
  ret i32 0
}

; A function that reads no memory is not helped by `pure`.
define i32 @reads_nothing(i32 %n) memory(none) nounwind !dbg !32 {
entry:
  br label %loop
loop:
  %i = phi i32 [ 0, %entry ], [ %inc, %loop ]
  %inc = add i32 %i, 1
  %done = icmp eq i32 %inc, %n
  br i1 %done, label %exit, label %loop
exit:
  ret i32 %i
}

; A function that returns nothing cannot be declared `pure`.
define void @no_result(ptr %p) memory(read) nounwind !dbg !28 {
entry:
  br label %loop
loop:
  %cur = phi ptr [ %p, %entry ], [ %next, %loop ]
  %next = load ptr, ptr %cur, !dbg !29
  %done = icmp eq ptr %next, null
  br i1 %done, label %exit, label %loop
exit:
  ret void
}

; Nothing in the module calls this function.
define i32 @no_callers(ptr %p) memory(read) nounwind !dbg !16 {
entry:
  br label %loop
loop:
  %cur = phi ptr [ %p, %entry ], [ %next, %loop ]
  %next = load ptr, ptr %cur, !dbg !17
  %done = icmp eq ptr %next, null
  br i1 %done, label %exit, label %loop
exit:
  ret i32 0
}

; C++ functions are must-progress already; Rust and Swift have no flag.
define i32 @in_cpp(ptr %p) memory(read) nounwind !dbg !18 {
entry:
  br label %loop
loop:
  %cur = phi ptr [ %p, %entry ], [ %next, %loop ]
  %next = load ptr, ptr %cur, !dbg !19
  %done = icmp eq ptr %next, null
  br i1 %done, label %exit, label %loop
exit:
  ret i32 0
}

define i32 @in_rust(ptr %p) memory(read) nounwind !dbg !20 {
entry:
  br label %loop
loop:
  %cur = phi ptr [ %p, %entry ], [ %next, %loop ]
  %next = load ptr, ptr %cur, !dbg !21
  %done = icmp eq ptr %next, null
  br i1 %done, label %exit, label %loop
exit:
  ret i32 0
}

define i32 @no_debug_info(ptr %p) memory(read) nounwind {
entry:
  br label %loop
loop:
  %cur = phi ptr [ %p, %entry ], [ %next, %loop ]
  %next = load ptr, ptr %cur
  %done = icmp eq ptr %next, null
  br i1 %done, label %exit, label %loop
exit:
  ret i32 0
}

; A call that may not return has no such lever.
define void @calls_external() nounwind !dbg !22 {
  call void @external(), !dbg !23
  ret void, !dbg !23
}

define i32 @users(ptr %p) !dbg !24 {
  %a = call i32 @sum_list(ptr %p), !dbg !25
  %b = call i32 @sum_list_progress(ptr %p), !dbg !25
  call void @fill(ptr %p, i32 4), !dbg !25
  %c = call i32 @in_cpp(ptr %p), !dbg !25
  %d = call i32 @in_rust(ptr %p), !dbg !25
  %e = call i32 @no_debug_info(ptr %p), !dbg !25
  call void @calls_external(), !dbg !25
  %f = call i32 @result_used(ptr %p), !dbg !25
  call void @no_result(ptr %p), !dbg !25
  %g = call i32 @reads_nothing(i32 4), !dbg !25
  ret i32 %f, !dbg !25
}

!llvm.dbg.cu = !{!0, !30, !31}
!llvm.module.flags = !{!2}

!0 = distinct !DICompileUnit(language: DW_LANG_C11, file: !1, isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!1 = !DIFile(filename: "remarks.c", directory: "/")
!2 = !{i32 2, !"Debug Info Version", i32 3}
!3 = !DISubroutineType(types: !{})
!10 = distinct !DISubprogram(name: "sum_list", scope: !1, file: !1, line: 10, type: !3, scopeLine: 10, spFlags: DISPFlagDefinition, unit: !0)
!11 = !DILocation(line: 12, column: 3, scope: !10)
!12 = distinct !DISubprogram(name: "sum_list_progress", scope: !1, file: !1, line: 15, type: !3, scopeLine: 15, spFlags: DISPFlagDefinition, unit: !0)
!13 = !DILocation(line: 17, column: 3, scope: !12)
!14 = distinct !DISubprogram(name: "fill", scope: !1, file: !1, line: 18, type: !3, scopeLine: 18, spFlags: DISPFlagDefinition, unit: !0)
!15 = !DILocation(line: 19, column: 3, scope: !14)
!16 = distinct !DISubprogram(name: "no_callers", scope: !1, file: !1, line: 20, type: !3, scopeLine: 20, spFlags: DISPFlagDefinition, unit: !0)
!17 = !DILocation(line: 22, column: 3, scope: !16)
!18 = distinct !DISubprogram(name: "in_cpp", scope: !1, file: !1, line: 30, type: !3, scopeLine: 30, spFlags: DISPFlagDefinition, unit: !30)
!19 = !DILocation(line: 32, column: 3, scope: !18)
!20 = distinct !DISubprogram(name: "in_rust", scope: !1, file: !1, line: 40, type: !3, scopeLine: 40, spFlags: DISPFlagDefinition, unit: !31)
!21 = !DILocation(line: 42, column: 3, scope: !20)
!22 = distinct !DISubprogram(name: "calls_external", scope: !1, file: !1, line: 50, type: !3, scopeLine: 50, spFlags: DISPFlagDefinition, unit: !0)
!23 = !DILocation(line: 51, column: 3, scope: !22)
!24 = distinct !DISubprogram(name: "users", scope: !1, file: !1, line: 60, type: !3, scopeLine: 60, spFlags: DISPFlagDefinition, unit: !0)
!25 = !DILocation(line: 61, column: 3, scope: !24)
!26 = distinct !DISubprogram(name: "result_used", scope: !1, file: !1, line: 70, type: !3, scopeLine: 70, spFlags: DISPFlagDefinition, unit: !0)
!27 = !DILocation(line: 72, column: 3, scope: !26)
!28 = distinct !DISubprogram(name: "no_result", scope: !1, file: !1, line: 80, type: !3, scopeLine: 80, spFlags: DISPFlagDefinition, unit: !0)
!29 = !DILocation(line: 82, column: 3, scope: !28)
!32 = distinct !DISubprogram(name: "reads_nothing", scope: !1, file: !1, line: 90, type: !3, scopeLine: 90, spFlags: DISPFlagDefinition, unit: !0)
!30 = distinct !DICompileUnit(language: DW_LANG_C_plus_plus_14, file: !1, isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!31 = distinct !DICompileUnit(language: DW_LANG_Rust, file: !1, isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
