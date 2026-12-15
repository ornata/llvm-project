; RUN: opt -passes=jump-threading -pass-remarks-missed=jump-threading -disable-output %s 2>&1 | FileCheck %s --check-prefix=REMARK --implicit-check-not=remark
; RUN: opt -passes=jump-threading -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes=jump-threading -S %s | FileCheck %s --check-prefix=IR
; RUN: opt -passes=jump-threading -pass-remarks-missed=jump-threading -S %s 2>/dev/null | FileCheck %s --check-prefix=IR

; REMARK: remark: calls.c:4:7: branch not threaded: would copy call to 'barrier' marked noduplicate
; REMARK: remark: {{.*}}branch not threaded: would copy call to 'sync' marked convergent

; YAML-LABEL: --- !Missed
; YAML-NEXT:  Pass: jump-threading
; YAML-NEXT:  Name: CallNotDuplicable
; YAML-NEXT:  DebugLoc: { File: calls.c, Line: 4, Column: 7 }
; YAML-NEXT:  Function: noduplicate
; YAML-NEXT:  Args:
; YAML-NEXT:    - String: branch not threaded
; YAML-NEXT:    - String: ': would copy call to '''
; YAML-NEXT:    - Callee: barrier
; YAML-NEXT:    - String: ''' marked '
; YAML-NEXT:    - Attribute: noduplicate
; YAML-NEXT:    - String: '; copying the '
; YAML-NEXT:    - Inst: call
; YAML-NEXT:      DebugLoc: { File: calls.c, Line: 3, Column: 5 }
; YAML-NEXT:  ...
; YAML-LABEL: --- !Missed
; YAML-NEXT:  Pass: jump-threading
; YAML-NEXT:  Name: CallNotDuplicable
; YAML-NEXT:  Function: convergent
; YAML:         - Callee: sync
; YAML:         - Attribute: convergent
; YAML-NOT:   --- !Missed

declare void @barrier() noduplicate
declare void @sync() convergent
declare void @plain()
declare i1 @llvm.is.constant.i32(i32)
declare token @llvm.call.preallocated.setup(i32)
declare ptr @llvm.call.preallocated.arg(token, i32)
declare void @take(ptr preallocated(i32))

define i1 @noduplicate(i1 %c) !dbg !5 {
; IR-LABEL: @noduplicate(
; IR:         br i1 %p, label %t, label %e
entry:
  br i1 %c, label %a, label %b

a:
  br label %m

b:
  br label %m

m:
  %p = phi i1 [ true, %a ], [ false, %b ]
  call void @barrier(), !dbg !9
  br i1 %p, label %t, label %e, !dbg !8

t:
  ret i1 true

e:
  ret i1 false
}

define i1 @convergent(i1 %c) {
; IR-LABEL: @convergent(
; IR:         br i1 %p, label %t, label %e
entry:
  br i1 %c, label %a, label %b

a:
  br label %m

b:
  br label %m

m:
  %p = phi i1 [ true, %a ], [ false, %b ]
  call void @sync()
  br i1 %p, label %t, label %e

t:
  ret i1 true

e:
  ret i1 false
}

; Without the attribute, the same block is threaded.
define i1 @no_attribute(i1 %c) {
; IR-LABEL: @no_attribute(
; IR-NOT:     br i1 %p,
; IR:         ret i1
entry:
  br i1 %c, label %a, label %b

a:
  br label %m

b:
  br label %m

m:
  %p = phi i1 [ true, %a ], [ false, %b ]
  call void @plain()
  br i1 %p, label %t, label %e

t:
  ret i1 true

e:
  ret i1 false
}

; The attribute is on the call site of an indirect call, with no callee to
; name.
define i1 @indirect(i1 %c, ptr %fn) {
; IR-LABEL: @indirect(
; IR:         br i1 %p, label %t, label %e
entry:
  br i1 %c, label %a, label %b

a:
  br label %m

b:
  br label %m

m:
  %p = phi i1 [ true, %a ], [ false, %b ]
  call void %fn() noduplicate
  br i1 %p, label %t, label %e

t:
  ret i1 true

e:
  ret i1 false
}

; A convergent intrinsic has no attribute in the source.
define i1 @intrinsic(i1 %c, i32 %x) {
; IR-LABEL: @intrinsic(
; IR:         br i1 %p, label %t, label %e
entry:
  br i1 %c, label %a, label %b

a:
  br label %m

b:
  br label %m

m:
  %p = phi i1 [ true, %a ], [ false, %b ]
  %k = call i1 @llvm.is.constant.i32(i32 %x)
  br i1 %p, label %t, label %e

t:
  ret i1 %k

e:
  ret i1 false
}

; Two calls refuse the threading, so neither attribute is enough alone.
define i1 @two_calls(i1 %c) {
; IR-LABEL: @two_calls(
; IR:         br i1 %p, label %t, label %e
entry:
  br i1 %c, label %a, label %b

a:
  br label %m

b:
  br label %m

m:
  %p = phi i1 [ true, %a ], [ false, %b ]
  call void @barrier()
  call void @sync()
  br i1 %p, label %t, label %e

t:
  ret i1 true

e:
  ret i1 false
}

; A token used outside its block is part of the IR, not of the source.
define i1 @token(i1 %c) {
; IR-LABEL: @token(
; IR:         br i1 %p, label %t, label %e
entry:
  br i1 %c, label %a, label %b

a:
  br label %m

b:
  br label %m

m:
  %p = phi i1 [ true, %a ], [ false, %b ]
  %tok = call token @llvm.call.preallocated.setup(i32 1)
  br i1 %p, label %t, label %e

t:
  %arg = call ptr @llvm.call.preallocated.arg(token %tok, i32 0) preallocated(i32)
  call void @take(ptr preallocated(i32) %arg) ["preallocated"(token %tok)]
  ret i1 true

e:
  ret i1 false
}

!llvm.dbg.cu = !{!0}
!llvm.module.flags = !{!2}

!0 = distinct !DICompileUnit(language: DW_LANG_C11, file: !1, emissionKind: LineTablesOnly)
!1 = !DIFile(filename: "calls.c", directory: "/")
!2 = !{i32 2, !"Debug Info Version", i32 3}
!5 = distinct !DISubprogram(name: "noduplicate", scope: !1, file: !1, line: 1, type: !6, scopeLine: 1, spFlags: DISPFlagDefinition, unit: !0)
!6 = !DISubroutineType(types: !7)
!7 = !{}
!8 = !DILocation(line: 4, column: 7, scope: !5)
!9 = !DILocation(line: 3, column: 5, scope: !5)
