; RUN: opt -passes=dse -dse-memoryssa-path-check-limit=3 -pass-remarks-missed='^dse$' -disable-output %s 2>&1 | FileCheck %s --check-prefix=REMARK --implicit-check-not=remark
; RUN: opt -passes=dse -dse-memoryssa-path-check-limit=3 -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes=dse -dse-memoryssa-path-check-limit=3 -S %s | FileCheck %s --check-prefix=KEPT
; RUN: opt -passes=dse -dse-memoryssa-path-check-limit=3 -pass-remarks-missed='^dse$' -S %s 2>/dev/null | FileCheck %s --check-prefix=KEPT
; RUN: opt -passes=dse -dse-memoryssa-path-check-limit=4 -S %s | FileCheck %s --check-prefix=RAISED
; RUN: opt -passes=dse -pass-remarks-missed='^dse$' -disable-output %s 2>&1 | count 0

; DSE keeps a write that both arms of a branch overwrite when it gives up
; checking the paths from the write to a return. It says so only if a higher
; limit lets it remove the write, and says which.

; REMARK: remark: path.c:4:6: write through 'p' not removed: path check limit reached (Limit=3); -dse-memoryssa-path-check-limit=4 would allow it

; YAML-LABEL: --- !Missed
; YAML-NEXT:  Pass: dse
; YAML-NEXT:  Name: WritePathLimit
; YAML-NEXT:  DebugLoc: { File: path.c, Line: 4, Column: 6 }
; YAML-NEXT:  Function: path
; YAML-NEXT:  Args:
; YAML:       - Variable: p
; YAML:       - Limit: '3'
; YAML:       - Needed: '4'

; KEPT-LABEL: define void @path(
; KEPT:         store i32 1, ptr %p
; KEPT:         store i32 2, ptr %p
; KEPT:         store i32 3, ptr %p
; RAISED-LABEL: define void @path(
; RAISED-NOT:   store i32 1
; RAISED:       store i32 2, ptr %p
; RAISED:       store i32 3, ptr %p

; Silent: one arm does not overwrite the write, so a higher limit would not
; remove it.
; KEPT-LABEL: define void @open(
; KEPT:         store i32 1, ptr %p
; RAISED-LABEL: define void @open(
; RAISED:       store i32 1, ptr %p

define void @path(ptr noalias noundef %p, i1 %c) !dbg !10 {
entry:
    #dbg_value(ptr %p, !15, !DIExpression(), !16)
  store i32 1, ptr %p, align 4, !dbg !17
  br i1 %c, label %then, label %else, !dbg !18

then:
  store i32 2, ptr %p, align 4, !dbg !19
  br label %exit

else:
  store i32 3, ptr %p, align 4, !dbg !20
  br label %exit

exit:
  ret void, !dbg !21
}

define void @open(ptr noalias noundef %p, i1 %c, i1 %d) !dbg !23 {
entry:
    #dbg_value(ptr %p, !27, !DIExpression(), !28)
  store i32 1, ptr %p, align 4, !dbg !29
  br i1 %c, label %then, label %rest, !dbg !30

then:
  store i32 2, ptr %p, align 4, !dbg !31
  br label %exit

rest:
  br i1 %d, label %else, label %exit

else:
  store i32 3, ptr %p, align 4, !dbg !33
  br label %exit

exit:
  ret void, !dbg !32
}

!llvm.dbg.cu = !{!0}
!llvm.module.flags = !{!3}

!0 = distinct !DICompileUnit(language: DW_LANG_C11, file: !1, producer: "clang", isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!1 = !DIFile(filename: "path.c", directory: "/")
!3 = !{i32 2, !"Debug Info Version", i32 3}
!10 = distinct !DISubprogram(name: "path", scope: !1, file: !1, line: 3, type: !11, scopeLine: 3, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!11 = !DISubroutineType(types: !12)
!12 = !{null, !13, !22}
!13 = !DIDerivedType(tag: DW_TAG_pointer_type, baseType: !14, size: 64)
!14 = !DIBasicType(name: "int", size: 32, encoding: DW_ATE_signed)
!15 = !DILocalVariable(name: "p", arg: 1, scope: !10, file: !1, line: 3, type: !13)
!16 = !DILocation(line: 0, scope: !10)
!17 = !DILocation(line: 4, column: 6, scope: !10)
!18 = !DILocation(line: 5, column: 7, scope: !10)
!19 = !DILocation(line: 6, column: 8, scope: !10)
!20 = !DILocation(line: 8, column: 8, scope: !10)
!21 = !DILocation(line: 10, column: 1, scope: !10)
!22 = !DIBasicType(name: "_Bool", size: 8, encoding: DW_ATE_boolean)
!23 = distinct !DISubprogram(name: "open", scope: !1, file: !1, line: 12, type: !24, scopeLine: 12, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!24 = !DISubroutineType(types: !25)
!25 = !{null, !13, !22, !22}
!33 = !DILocation(line: 19, column: 8, scope: !23)
!27 = !DILocalVariable(name: "p", arg: 1, scope: !23, file: !1, line: 12, type: !13)
!28 = !DILocation(line: 0, scope: !23)
!29 = !DILocation(line: 13, column: 6, scope: !23)
!30 = !DILocation(line: 14, column: 7, scope: !23)
!31 = !DILocation(line: 15, column: 8, scope: !23)
!32 = !DILocation(line: 17, column: 1, scope: !23)
