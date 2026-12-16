; RUN: opt -passes=dse -pass-remarks-missed='^dse$' -disable-output %s 2>&1 | FileCheck %s --implicit-check-not=remark
; RUN: opt -passes=dse -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes=dse -S %s | FileCheck %s --check-prefix=IR

; A write that the closing line of the function overwrites, as the compiler
; writes a result or an argument back there, has no overwrite to point at: the
; record says it is overwritten before the function returns. A write that a
; store on another line overwrites names that line.

; YAML-LABEL: Function: at_return
; YAML-NOT:   OverwriteLoc
; YAML:       - OverwrittenBeforeReturn: 'true'
; YAML-LABEL: Function: before_return
; YAML-NOT:   OverwrittenBeforeReturn
; YAML:       - OverwriteLoc: 'ret.c:14:6'

; CHECK: remark: ret.c:5:6: write through a pointer argument not removed: call to 'unrelated' may read it; keep it in a local and store once
; CHECK: remark: ret.c:12:6: write through a pointer argument not removed: call to 'unrelated' may read it; keep it in a local and store once

; IR-LABEL: define void @at_return(
; IR:         store i32 1, ptr %p
; IR-LABEL: define void @before_return(
; IR:         store i32 1, ptr %p

declare void @unrelated() nounwind

define void @at_return(ptr noundef %p) !dbg !10 {
  store i32 1, ptr %p, align 4, !dbg !11
  call void @unrelated(), !dbg !12
  store i32 2, ptr %p, align 4, !dbg !13
  ret void, !dbg !13
}

define void @before_return(ptr noundef %p) !dbg !20 {
  store i32 1, ptr %p, align 4, !dbg !21
  call void @unrelated(), !dbg !22
  store i32 2, ptr %p, align 4, !dbg !23
  ret void, !dbg !24
}

!llvm.dbg.cu = !{!0}
!llvm.module.flags = !{!1}

!0 = distinct !DICompileUnit(language: DW_LANG_C11, file: !2, producer: "clang", isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!1 = !{i32 2, !"Debug Info Version", i32 3}
!2 = !DIFile(filename: "ret.c", directory: "/")
!3 = !DISubroutineType(types: !4)
!4 = !{null}
!10 = distinct !DISubprogram(name: "at_return", scope: !2, file: !2, line: 4, type: !3, scopeLine: 4, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!11 = !DILocation(line: 5, column: 6, scope: !10)
!12 = !DILocation(line: 6, column: 3, scope: !10)
!13 = !DILocation(line: 8, column: 1, scope: !10)
!20 = distinct !DISubprogram(name: "before_return", scope: !2, file: !2, line: 11, type: !3, scopeLine: 11, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!21 = !DILocation(line: 12, column: 6, scope: !20)
!22 = !DILocation(line: 13, column: 3, scope: !20)
!23 = !DILocation(line: 14, column: 6, scope: !20)
!24 = !DILocation(line: 15, column: 1, scope: !20)
