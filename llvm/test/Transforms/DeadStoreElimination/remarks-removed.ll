; RUN: opt -passes=dse -pass-remarks='^dse$' -disable-output %s 2>&1 | FileCheck %s --implicit-check-not=remark
; RUN: opt -passes=dse -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes=dse -S %s | FileCheck %s --check-prefix=IR
; RUN: opt -passes=dse -pass-remarks='^dse$' -S %s 2>/dev/null | FileCheck %s --check-prefix=IR

; DSE says which writes it removes, named after its statistics: a write that
; another overwrites (NumFastStores), a write that nothing reads before the
; function returns (NumFastStores) and a write of the value already there
; (NumRedundantStores). A write with no source line gets no remark.

; CHECK: remark: rm.c:5:6: write through 'p' removed: overwritten
; CHECK: remark: rm.c:12:6: write through 'p' removed: stores the value already there
; CHECK: remark: rm.c:19:5: write to 'x' removed: never read before the function returns

; YAML-LABEL: --- !Passed
; YAML-NEXT:  Pass: dse
; YAML-NEXT:  Name: FastStores
; YAML-NEXT:  DebugLoc: { File: rm.c, Line: 5, Column: 6 }
; YAML-NEXT:  Function: overwritten
; YAML-NEXT:  Args:
; YAML:       - Variable: p
; YAML:       - OverwriteLoc: 'rm.c:6:6'
; YAML-NEXT:    DebugLoc: { File: rm.c, Line: 6, Column: 6 }
; YAML-LABEL: --- !Passed
; YAML-NEXT:  Pass: dse
; YAML-NEXT:  Name: RedundantStores
; YAML-NEXT:  DebugLoc: { File: rm.c, Line: 12, Column: 6 }
; YAML-NEXT:  Function: redundant
; YAML-LABEL: --- !Passed
; YAML-NEXT:  Pass: dse
; YAML-NEXT:  Name: FastStores
; YAML-NEXT:  DebugLoc: { File: rm.c, Line: 19, Column: 5 }
; YAML-NEXT:  Function: unread

; IR-LABEL: define void @overwritten(
; IR-NOT:     store i32 1
; IR:         store i32 2, ptr %p
; IR-LABEL: define void @redundant(
; IR-NOT:     store
; IR-LABEL: define void @unread(
; IR-NOT:     store
; A write with no source line is removed without a remark.
; IR-LABEL: define void @no_line(
; IR-NOT:     store i32 1
; IR:         store i32 2, ptr %p

define void @overwritten(ptr noundef %p) !dbg !10 {
    #dbg_value(ptr %p, !15, !DIExpression(), !16)
  store i32 1, ptr %p, align 4, !dbg !11
  store i32 2, ptr %p, align 4, !dbg !12
  ret void, !dbg !13
}

define void @redundant(ptr noundef %p) !dbg !20 {
    #dbg_value(ptr %p, !25, !DIExpression(), !26)
  %v = load i32, ptr %p, align 4
  store i32 %v, ptr %p, align 4, !dbg !21
  ret void, !dbg !22
}

define void @unread() !dbg !30 {
  %x = alloca i32, align 4
    #dbg_declare(ptr %x, !35, !DIExpression(), !36)
  store i32 1, ptr %x, align 4, !dbg !37
  ret void, !dbg !38
}

define void @no_line(ptr noundef %p) !dbg !40 {
  store i32 1, ptr %p, align 4
  store i32 2, ptr %p, align 4, !dbg !41
  ret void, !dbg !41
}

!llvm.dbg.cu = !{!0}
!llvm.module.flags = !{!1}

!0 = distinct !DICompileUnit(language: DW_LANG_C11, file: !2, producer: "clang", isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!1 = !{i32 2, !"Debug Info Version", i32 3}
!2 = !DIFile(filename: "rm.c", directory: "/")
!3 = !DISubroutineType(types: !4)
!4 = !{null, !5}
!5 = !DIDerivedType(tag: DW_TAG_pointer_type, baseType: !6, size: 64)
!6 = !DIBasicType(name: "int", size: 32, encoding: DW_ATE_signed)
!7 = !DISubroutineType(types: !8)
!8 = !{null}
!10 = distinct !DISubprogram(name: "overwritten", scope: !2, file: !2, line: 4, type: !3, scopeLine: 4, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!11 = !DILocation(line: 5, column: 6, scope: !10)
!12 = !DILocation(line: 6, column: 6, scope: !10)
!13 = !DILocation(line: 7, column: 1, scope: !10)
!15 = !DILocalVariable(name: "p", arg: 1, scope: !10, file: !2, line: 4, type: !5)
!16 = !DILocation(line: 0, scope: !10)
!20 = distinct !DISubprogram(name: "redundant", scope: !2, file: !2, line: 10, type: !3, scopeLine: 10, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!21 = !DILocation(line: 12, column: 6, scope: !20)
!22 = !DILocation(line: 13, column: 1, scope: !20)
!25 = !DILocalVariable(name: "p", arg: 1, scope: !20, file: !2, line: 10, type: !5)
!26 = !DILocation(line: 0, scope: !20)
!30 = distinct !DISubprogram(name: "unread", scope: !2, file: !2, line: 16, type: !7, scopeLine: 16, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!35 = !DILocalVariable(name: "x", scope: !30, file: !2, line: 17, type: !6)
!36 = !DILocation(line: 17, column: 7, scope: !30)
!37 = !DILocation(line: 19, column: 5, scope: !30)
!38 = !DILocation(line: 20, column: 1, scope: !30)
!40 = distinct !DISubprogram(name: "no_line", scope: !2, file: !2, line: 22, type: !3, scopeLine: 22, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!41 = !DILocation(line: 24, column: 6, scope: !40)
