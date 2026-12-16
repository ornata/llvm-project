; RUN: opt -passes=jump-threading -pass-remarks=jump-threading -disable-output %s 2>&1 | FileCheck %s --check-prefix=REMARK --implicit-check-not=remark
; RUN: opt -passes=jump-threading -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml

; REMARK: remark: passed.c:5:9: branch threaded
; REMARK: remark: {{.*}}branch copied into its predecessor
; REMARK: remark: {{.*}}branch removed: result is known
; REMARK: remark: {{.*}}branch removed: an earlier branch decides it
; REMARK: remark: {{.*}}branch removed: same result on every path into it
; REMARK: remark: {{.*}}branch removed: condition is undefined

; YAML-LABEL: --- !Passed
; YAML-NEXT:  Pass: jump-threading
; YAML-NEXT:  Name: Threaded
; YAML-NEXT:  DebugLoc: { File: passed.c, Line: 5, Column: 9 }
; YAML-NEXT:  Function: threaded
; YAML-NEXT:  Args:
; YAML-NEXT:    - String: branch threaded
; YAML-NEXT:    - String: '; skipped on paths where its result is known'
; YAML-NEXT:  ...
; YAML-LABEL: --- !Passed
; YAML-NEXT:  Pass: jump-threading
; YAML-NEXT:  Name: Duplicated
; YAML-NEXT:  Function: duplicated
; YAML-LABEL: --- !Passed
; YAML-NEXT:  Pass: jump-threading
; YAML-NEXT:  Name: Folded
; YAML-NEXT:  Function: folded_known
; YAML-LABEL: --- !Passed
; YAML-NEXT:  Pass: jump-threading
; YAML-NEXT:  Name: Folded
; YAML-NEXT:  Function: folded_implied
; YAML-LABEL: --- !Passed
; YAML-NEXT:  Pass: jump-threading
; YAML-NEXT:  Name: Folded
; YAML-NEXT:  Function: folded_same_result
; YAML-LABEL: --- !Passed
; YAML-NEXT:  Pass: jump-threading
; YAML-NEXT:  Name: Folded
; YAML-NEXT:  Function: folded_undefined
; YAML-NOT:   --- !

declare void @f()
declare void @g()

define i32 @threaded(i1 %c, i32 %x) !dbg !5 {
entry:
  br i1 %c, label %a, label %m

a:
  call void @f()
  br label %m

m:
  %v = phi i32 [ 0, %a ], [ %x, %entry ]
  %zero = icmp eq i32 %v, 0, !dbg !9
  br i1 %zero, label %t, label %e, !dbg !8

t:
  ret i32 1

e:
  ret i32 2
}

define void @duplicated(i1 %c, i1 %x, i1 %y) {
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
  br i1 %p, label %t, label %e

t:
  call void @f()
  ret void

e:
  call void @g()
  ret void
}

define i32 @folded_known() {
entry:
  br i1 true, label %t, label %e

t:
  ret i32 1

e:
  ret i32 0
}

define i32 @folded_implied(i32 %x, i32 %y) {
entry:
  %lt = icmp ult i32 %x, %y
  br i1 %lt, label %inner, label %e

inner:
  call void @f()
  %le = icmp ule i32 %x, %y
  br i1 %le, label %t, label %e

t:
  ret i32 1

e:
  ret i32 0
}

define i32 @folded_same_result(i1 %c) {
entry:
  br i1 %c, label %a, label %b

a:
  call void @f()
  br label %m

b:
  call void @g()
  br label %m

m:
  %v = phi i32 [ 1, %a ], [ 5, %b ]
  switch i32 %v, label %e [
    i32 1, label %t
    i32 5, label %t
  ]

t:
  ret i32 %v

e:
  ret i32 0
}

define i32 @folded_undefined() {
entry:
  %fr = freeze i1 poison
  br i1 %fr, label %t, label %e

t:
  ret i32 1

e:
  ret i32 0
}

!llvm.dbg.cu = !{!0}
!llvm.module.flags = !{!2}

!0 = distinct !DICompileUnit(language: DW_LANG_C11, file: !1, emissionKind: LineTablesOnly)
!1 = !DIFile(filename: "passed.c", directory: "/")
!2 = !{i32 2, !"Debug Info Version", i32 3}
!5 = distinct !DISubprogram(name: "threaded", scope: !1, file: !1, line: 1, type: !6, scopeLine: 1, spFlags: DISPFlagDefinition, unit: !0)
!6 = !DISubroutineType(types: !7)
!7 = !{}
!8 = !DILocation(line: 5, column: 3, scope: !5)
!9 = !DILocation(line: 5, column: 9, scope: !5)
