; RUN: opt -passes=jump-threading -pass-remarks-missed=jump-threading -disable-output %s 2>&1 | FileCheck %s --check-prefix=REMARK --implicit-check-not=remark
; RUN: opt -passes=jump-threading -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes=jump-threading -S %s | FileCheck %s --check-prefixes=KEPT,IR
; RUN: opt -passes=jump-threading -pass-remarks-missed=jump-threading -S %s 2>/dev/null | FileCheck %s --check-prefixes=KEPT,IR
; RUN: opt -passes=jump-threading -jump-threading-threshold=7 -S %s | FileCheck %s --check-prefix=KEPT
; RUN: opt -passes=jump-threading -jump-threading-threshold=8 -S %s | FileCheck %s --check-prefix=RAISED

; REMARK: remark: fill.c:6:21: branch not threaded: too costly to copy (Cost=8, Threshold=6); -jump-threading-threshold=8 would allow it
; REMARK: remark: fill.c:12:3: branch not threaded: too costly to copy (Cost=8, Threshold=6); -jump-threading-threshold=8 would allow it
; REMARK: remark: {{.*}}branch not copied into its predecessor: too costly to copy (Cost=8, Threshold=6); -jump-threading-threshold=8 would allow it
; REMARK: remark: {{.*}}guard not removed from a path that implies it: too costly to copy (Cost=8, Threshold=6); -jump-threading-threshold=8 would allow it
; REMARK: remark: {{.*}}branch not threaded: too costly to copy (Cost=4, Threshold=3); -jump-threading-threshold=4 would allow it
; REMARK: remark: {{.*}}branch not threaded: too costly to copy (Cost=8, Threshold=6); -jump-threading-threshold=8 would allow it

; YAML-LABEL: --- !Missed
; YAML-NEXT:  Pass: jump-threading
; YAML-NEXT:  Name: DuplicationCost
; YAML-NEXT:  DebugLoc: { File: fill.c, Line: 6, Column: 21 }
; YAML-NEXT:  Function: thread_edge
; YAML-NEXT:  Args:
; YAML-NEXT:    - String: branch not threaded
; YAML-NEXT:    - String: ': too costly to copy (Cost='
; YAML-NEXT:    - Cost: '8'
; YAML-NEXT:    - String: ', Threshold='
; YAML-NEXT:    - Threshold: '6'
; YAML-NEXT:    - String: '); -jump-threading-threshold='
; YAML-NEXT:    - Needed: '8'
; YAML-NEXT:    - String: ' would allow it'
; YAML-NEXT:    - String: '; cost is about 1 per instruction, 4 per call'
; YAML-NEXT:  ...
; YAML-LABEL: --- !Missed
; YAML-NEXT:  Pass: jump-threading
; YAML-NEXT:  Name: DuplicationCost
; YAML-NEXT:  DebugLoc: { File: fill.c, Line: 12, Column: 3 }
; YAML-NEXT:  Function: thread_two_blocks
; YAML:         - Cost: '8'
; YAML:         - Threshold: '6'
; YAML-LABEL: --- !Missed
; YAML-NEXT:  Pass: jump-threading
; YAML-NEXT:  Name: DuplicationCost
; YAML-NEXT:  Function: copy_branch
; YAML:         - Cost: '8'
; YAML-LABEL: --- !Missed
; YAML-NEXT:  Pass: jump-threading
; YAML-NEXT:  Name: DuplicationCost
; YAML-NEXT:  Function: move_guard
; YAML:         - Cost: '8'
; YAML-LABEL: --- !Missed
; YAML-NEXT:  Pass: jump-threading
; YAML-NEXT:  Name: DuplicationCost
; YAML-NEXT:  Function: minsize
; YAML:         - Cost: '4'
; YAML:         - Threshold: '3'
; YAML:         - Needed: '4'
; YAML:         - String: '; cost is about 1 per instruction, 4 per call; the threshold is the default for minsize functions'
; YAML-LABEL: --- !Missed
; YAML-NEXT:  Pass: jump-threading
; YAML-NEXT:  Name: DuplicationCost
; YAML-NEXT:  Function: once_per_run
; YAML-NOT:   --- !Missed

declare i32 @atoi(ptr)
declare ptr @malloc(i64)
declare void @f()
declare void @g()
declare void @use(i32)
declare void @nodup() noduplicate
declare void @llvm.experimental.guard(i1, ...)

; Reduced from:
;   int n = (argc == 2) ? atoi(argv[1]) : 1000;
;   double *a = malloc((n + 1) * sizeof(double));
;   for (int i = 1; i <= n; i++)
define ptr @thread_edge(i32 %argc, ptr %argv) !dbg !5 {
; KEPT-LABEL: @thread_edge(
; KEPT:       br i1 %cmp, label %cond.true, label %cond.end
; KEPT:       br i1 %empty, label %exit, label %loop
; RAISED-LABEL: @thread_edge(
; RAISED:       cond.end.thread:
; RAISED-NEXT:    call ptr @malloc(i64 8008)
; RAISED-NEXT:    br label %loop
entry:
  %cmp = icmp eq i32 %argc, 2
  br i1 %cmp, label %cond.true, label %cond.end

cond.true:
  %arg = load ptr, ptr %argv
  %call = call i32 @atoi(ptr %arg)
  br label %cond.end

cond.end:
  %n = phi i32 [ %call, %cond.true ], [ 1000, %entry ]
  %add = add i32 %n, 1
  %conv = sext i32 %add to i64
  %size = shl i64 %conv, 3
  %a = call ptr @malloc(i64 %size)
  %empty = icmp slt i32 %n, 1, !dbg !9
  br i1 %empty, label %exit, label %loop, !dbg !8

loop:
  call void @f()
  br label %exit

exit:
  ret ptr %a
}

; The condition is on another line than the branch, so the remark is on the
; branch.
define void @thread_two_blocks(i32 %c1, i32 %c2, ptr %p) !dbg !10 {
; KEPT-LABEL: @thread_two_blocks(
; KEPT-NOT:     .thread
; KEPT:       ret void
; RAISED-LABEL: @thread_two_blocks(
; RAISED:       pred.thread:
entry:
  %tobool = icmp eq i32 %c1, 0
  br i1 %tobool, label %pred, label %side

side:
  call void @f()
  br label %pred

pred:
  %ptr = phi ptr [ null, %side ], [ %p, %entry ]
  call void @g()
  %tobool1 = icmp eq i32 %c2, 0
  br i1 %tobool1, label %bb, label %other

bb:
  %isnull = icmp eq ptr %ptr, null, !dbg !11
  %k = zext i1 %isnull to i32
  %k1 = add i32 %k, 1
  br i1 %isnull, label %yes, label %no, !dbg !12

other:
  call void @f()
  br label %exit

yes:
  call void @f()
  br label %exit

no:
  call void @use(i32 %k1)
  br label %exit

exit:
  ret void
}

define void @copy_branch(i1 %c, i1 %x, i1 %y) {
; KEPT-LABEL: @copy_branch(
; KEPT:       br i1 %p, label %t, label %e
; RAISED-LABEL: @copy_branch(
; RAISED:         br i1 %x, label %t, label %e
; RAISED:         br i1 %y, label %t, label %e
entry:
  br i1 %c, label %a, label %b

a:
  call void @f()
  br label %m

b:
  call void @g()
  br label %m

m:
  %p = phi i1 [ %x, %a ], [ %y, %b ]
  call void @f()
  call void @g()
  br i1 %p, label %t, label %e

t:
  call void @f()
  br label %exit

e:
  call void @g()
  br label %exit

exit:
  ret void
}

define void @move_guard(i32 %v) {
; KEPT-LABEL: @move_guard(
; KEPT:       merge:
; KEPT:         call void (i1, ...) @llvm.experimental.guard
; RAISED-LABEL: @move_guard(
; RAISED:       t.split:
; RAISED-NOT:     @llvm.experimental.guard
; RAISED:         br label %merge
; RAISED:       e.split:
; RAISED:         call void (i1, ...) @llvm.experimental.guard
entry:
  %cond = icmp slt i32 %v, 10
  br i1 %cond, label %t, label %e

t:
  call void @f()
  br label %merge

e:
  call void @g()
  br label %merge

merge:
  %w = xor i32 %v, 1
  call void @use(i32 %w)
  %guard.cond = icmp slt i32 %v, 20
  call void (i1, ...) @llvm.experimental.guard(i1 %guard.cond) [ "deopt"() ]
  ret void
}

define i1 @minsize(i1 %c, i32 %x) minsize {
; IR-LABEL: @minsize(
; IR:         br i1 %p, label %t, label %e
; RAISED-LABEL: @minsize(
; RAISED-NOT:   br i1 %p,
; RAISED:       ret i1
entry:
  br i1 %c, label %a, label %b

a:
  br label %m

b:
  br label %m

m:
  %p = phi i1 [ true, %a ], [ false, %b ]
  call void @f()
  br i1 %p, label %t, label %e

t:
  ret i1 true

e:
  ret i1 false
}

; Threading the first branch makes the pass sweep the function again, and the
; second branch is refused in both sweeps.
define i32 @once_per_run(i1 %c, i1 %d) {
; KEPT-LABEL: @once_per_run(
; KEPT:       br i1 %q, label %t2, label %e2
entry:
  br i1 %c, label %a, label %b

a:
  br label %m

b:
  br label %m

m:
  %p = phi i1 [ true, %a ], [ false, %b ]
  br i1 %p, label %n.pre, label %e

n.pre:
  br i1 %d, label %x, label %y

x:
  br label %n

y:
  br label %n

n:
  %q = phi i1 [ true, %x ], [ false, %y ]
  call void @f()
  call void @g()
  br i1 %q, label %t2, label %e2

t2:
  ret i32 1

e2:
  ret i32 2

e:
  ret i32 0
}

; The first sweep refuses to thread %n, then folds the branch in %d, which
; leaves %n one predecessor. The next sweep folds the branch in %n.
define i32 @resolved_later() {
; KEPT-LABEL: @resolved_later(
; KEPT-NOT:     br i1
; KEPT:       ret i32
entry:
  br label %d

n:
  %p = phi i1 [ true, %a ], [ false, %b ]
  call void @f()
  call void @g()
  br i1 %p, label %t, label %e

a:
  br label %n

b:
  br label %n

d:
  %k = icmp eq i32 1, 2
  br i1 %k, label %b, label %a

t:
  ret i32 1

e:
  ret i32 0
}

; Both the cost and a noduplicate call refuse the threading, so neither is
; enough alone.
define i1 @cost_and_noduplicate(i1 %c) {
; KEPT-LABEL: @cost_and_noduplicate(
; KEPT:       br i1 %p, label %t, label %e
entry:
  br i1 %c, label %a, label %b

a:
  br label %m

b:
  br label %m

m:
  %p = phi i1 [ true, %a ], [ false, %b ]
  call void @f()
  call void @nodup()
  br i1 %p, label %t, label %e

t:
  ret i1 true

e:
  ret i1 false
}

!llvm.dbg.cu = !{!0}
!llvm.module.flags = !{!2, !3}

!0 = distinct !DICompileUnit(language: DW_LANG_C11, file: !1, emissionKind: LineTablesOnly)
!1 = !DIFile(filename: "fill.c", directory: "/")
!2 = !{i32 2, !"Debug Info Version", i32 3}
!3 = !{i32 7, !"Dwarf Version", i32 5}
!5 = distinct !DISubprogram(name: "thread_edge", scope: !1, file: !1, line: 3, type: !6, scopeLine: 3, spFlags: DISPFlagDefinition, unit: !0)
!6 = !DISubroutineType(types: !7)
!7 = !{}
!8 = !DILocation(line: 6, column: 3, scope: !5)
!9 = !DILocation(line: 6, column: 21, scope: !5)
!10 = distinct !DISubprogram(name: "thread_two_blocks", scope: !1, file: !1, line: 10, type: !6, scopeLine: 10, spFlags: DISPFlagDefinition, unit: !0)
!11 = !DILocation(line: 11, column: 9, scope: !10)
!12 = !DILocation(line: 12, column: 3, scope: !10)
