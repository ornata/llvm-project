; RUN: opt -passes=dse -dse-memoryssa-scanlimit=1 -pass-remarks-missed='^dse$' -disable-output %s 2>&1 | FileCheck %s --check-prefix=REMARK --implicit-check-not=remark
; RUN: opt -passes=dse -dse-memoryssa-scanlimit=1 -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes=dse -dse-memoryssa-scanlimit=1 -S %s | FileCheck %s --check-prefix=KEPT
; RUN: opt -passes=dse -dse-memoryssa-scanlimit=1 -pass-remarks-missed='^dse$' -S %s 2>/dev/null | FileCheck %s --check-prefix=KEPT
; RUN: opt -passes=dse -dse-memoryssa-scanlimit=2 -S %s | FileCheck %s --check-prefix=RAISED
; RUN: opt -passes=dse -pass-remarks-missed='^dse$' -disable-output %s 2>&1 | count 0

; DSE keeps a write that a later write overwrites when it gives up checking
; whether anything reads the write in between. It says so only if a higher
; limit lets it remove the write, and says which.

; REMARK: remark: scan.c:4:6: write through 'p' not removed: scan limit reached (Limit=1); -dse-memoryssa-scanlimit=2 would allow it

; YAML-LABEL: --- !Missed
; YAML-NEXT:  Pass: dse
; YAML-NEXT:  Name: WriteScanLimit
; YAML-NEXT:  DebugLoc: { File: scan.c, Line: 4, Column: 6 }
; YAML-NEXT:  Function: scan
; YAML-NEXT:  Args:
; YAML:       - Variable: p
; YAML:       - Limit: '1'
; YAML:       - Needed: '2'
; YAML:       - OverwriteLoc: 'scan.c:8:6'
; YAML-NEXT:    DebugLoc: { File: scan.c, Line: 8, Column: 6 }

; KEPT-LABEL: define void @scan(
; KEPT:         store i32 1, ptr %p
; KEPT:         store i32 2, ptr %p
; RAISED-LABEL: define void @scan(
; RAISED-NOT:   store i32 1
; RAISED:       store i32 2, ptr %p

; Silent: the write is read on the other branch, so a higher limit would not
; remove it.
; KEPT-LABEL: define void @read_elsewhere(
; KEPT:         store i32 1, ptr %p
; RAISED-LABEL: define void @read_elsewhere(
; RAISED:       store i32 1, ptr %p

declare void @use(ptr)

define void @scan(ptr noalias noundef %p, ptr noalias noundef %q) !dbg !10 {
entry:
    #dbg_value(ptr %p, !15, !DIExpression(), !16)
  store i32 1, ptr %p, align 4, !dbg !17
  store i32 0, ptr %q, align 4
  store i32 0, ptr %q, align 4
  store i32 0, ptr %q, align 4
  store i32 2, ptr %p, align 4, !dbg !18
  ret void, !dbg !19
}

define void @read_elsewhere(ptr noalias noundef %p, ptr noalias noundef %q, i1 %c) !dbg !20 {
entry:
    #dbg_value(ptr %p, !24, !DIExpression(), !25)
  store i32 1, ptr %p, align 4, !dbg !26
  store i32 0, ptr %q, align 4
  store i32 0, ptr %q, align 4
  br i1 %c, label %then, label %else, !dbg !27

then:
  store i32 2, ptr %p, align 4, !dbg !28
  ret void

else:
  call void @use(ptr %p), !dbg !29
  ret void
}

!llvm.dbg.cu = !{!0}
!llvm.module.flags = !{!3}

!0 = distinct !DICompileUnit(language: DW_LANG_C11, file: !1, producer: "clang", isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!1 = !DIFile(filename: "scan.c", directory: "/")
!3 = !{i32 2, !"Debug Info Version", i32 3}
!10 = distinct !DISubprogram(name: "scan", scope: !1, file: !1, line: 3, type: !11, scopeLine: 3, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!11 = !DISubroutineType(types: !12)
!12 = !{null, !13, !13}
!13 = !DIDerivedType(tag: DW_TAG_pointer_type, baseType: !14, size: 64)
!14 = !DIBasicType(name: "int", size: 32, encoding: DW_ATE_signed)
!15 = !DILocalVariable(name: "p", arg: 1, scope: !10, file: !1, line: 3, type: !13)
!16 = !DILocation(line: 0, scope: !10)
!17 = !DILocation(line: 4, column: 6, scope: !10)
!18 = !DILocation(line: 8, column: 6, scope: !10)
!19 = !DILocation(line: 9, column: 1, scope: !10)
!20 = distinct !DISubprogram(name: "read_elsewhere", scope: !1, file: !1, line: 11, type: !21, scopeLine: 11, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!21 = !DISubroutineType(types: !22)
!22 = !{null, !13, !13, !23}
!23 = !DIBasicType(name: "_Bool", size: 8, encoding: DW_ATE_boolean)
!24 = !DILocalVariable(name: "p", arg: 1, scope: !20, file: !1, line: 11, type: !13)
!25 = !DILocation(line: 0, scope: !20)
!26 = !DILocation(line: 12, column: 6, scope: !20)
!27 = !DILocation(line: 14, column: 7, scope: !20)
!28 = !DILocation(line: 15, column: 8, scope: !20)
!29 = !DILocation(line: 17, column: 8, scope: !20)
