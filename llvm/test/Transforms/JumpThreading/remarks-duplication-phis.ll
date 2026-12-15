; RUN: opt -passes=jump-threading -jump-threading-phi-threshold=2 -pass-remarks-missed=jump-threading -disable-output %s 2>&1 | FileCheck %s --check-prefix=REMARK --implicit-check-not=remark
; RUN: opt -passes=jump-threading -jump-threading-phi-threshold=2 -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes=jump-threading -jump-threading-phi-threshold=2 -S %s | FileCheck %s --check-prefix=IR
; RUN: opt -passes=jump-threading -jump-threading-phi-threshold=2 -pass-remarks-missed=jump-threading -S %s 2>/dev/null | FileCheck %s --check-prefix=IR
; RUN: opt -passes=jump-threading -jump-threading-phi-threshold=3 -S %s | FileCheck %s --check-prefix=RAISED

; REMARK: remark: phis.c:4:7: branch not threaded: block to copy merges too many values (NumPHIs=3, Threshold=2); -jump-threading-phi-threshold=3 would allow it

; YAML-LABEL: --- !Missed
; YAML-NEXT:  Pass: jump-threading
; YAML-NEXT:  Name: TooManyPHIs
; YAML-NEXT:  DebugLoc: { File: phis.c, Line: 4, Column: 7 }
; YAML-NEXT:  Function: three_phis
; YAML-NEXT:  Args:
; YAML-NEXT:    - String: branch not threaded
; YAML-NEXT:    - String: ': block to copy merges too many values (NumPHIs='
; YAML-NEXT:    - NumPHIs: '3'
; YAML-NEXT:    - String: ', Threshold='
; YAML-NEXT:    - Threshold: '2'
; YAML-NEXT:    - String: '); -jump-threading-phi-threshold='
; YAML-NEXT:    - Needed: '3'
; YAML-NEXT:    - String: ' would allow it'
; YAML-NEXT:  ...
; YAML-NOT:   --- !Missed

declare void @f()
declare void @use(i32, i32)

define void @three_phis(i1 %c, i32 %x, i32 %y) !dbg !5 {
; IR-LABEL: @three_phis(
; IR:         br i1 %p, label %t, label %e
; RAISED-LABEL: @three_phis(
; RAISED-NOT:   br i1 %p,
; RAISED:       ret void
entry:
  br i1 %c, label %a, label %b

a:
  br label %m

b:
  br label %m

m:
  %p = phi i1 [ true, %a ], [ false, %b ]
  %u = phi i32 [ %x, %a ], [ %y, %b ]
  %v = phi i32 [ %y, %a ], [ %x, %b ]
  br i1 %p, label %t, label %e, !dbg !8

t:
  call void @use(i32 %u, i32 %v)
  ret void

e:
  ret void
}

; Both the PHI nodes and the cost refuse the threading, so neither limit is
; enough alone.
define void @phis_and_cost(i1 %c, i32 %x, i32 %y) {
; IR-LABEL: @phis_and_cost(
; IR:         br i1 %p, label %t, label %e
entry:
  br i1 %c, label %a, label %b

a:
  br label %m

b:
  br label %m

m:
  %p = phi i1 [ true, %a ], [ false, %b ]
  %u = phi i32 [ %x, %a ], [ %y, %b ]
  %v = phi i32 [ %y, %a ], [ %x, %b ]
  call void @f()
  call void @f()
  br i1 %p, label %t, label %e

t:
  call void @use(i32 %u, i32 %v)
  ret void

e:
  ret void
}

!llvm.dbg.cu = !{!0}
!llvm.module.flags = !{!2}

!0 = distinct !DICompileUnit(language: DW_LANG_C11, file: !1, emissionKind: LineTablesOnly)
!1 = !DIFile(filename: "phis.c", directory: "/")
!2 = !{i32 2, !"Debug Info Version", i32 3}
!5 = distinct !DISubprogram(name: "three_phis", scope: !1, file: !1, line: 1, type: !6, scopeLine: 1, spFlags: DISPFlagDefinition, unit: !0)
!6 = !DISubroutineType(types: !7)
!7 = !{}
!8 = !DILocation(line: 4, column: 7, scope: !5)
