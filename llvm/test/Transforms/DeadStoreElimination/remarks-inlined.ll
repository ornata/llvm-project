; RUN: opt -passes=dse -pass-remarks-missed='^dse$' -disable-output %s 2>&1 | FileCheck %s --implicit-check-not=remark
; RUN: opt -passes=dse -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml

; A remark about inlined code is reported at the outermost call site that names
; a source line: here `outer` is inlined into `main` at a line the compiler made
; up, so the remark is at the call of `inner` in `outer`.

; CHECK: remark: a.c:20:3: write through a pointer argument not removed: call to 'unrelated' may read it; keep it in a local and store once (inlined from 'inner')

; YAML:      Name: WriteReadByCall
; YAML-NEXT: DebugLoc: { File: a.c, Line: 20, Column: 3 }
; YAML-NEXT: Function: main
; YAML:      - Inlined: inner
; YAML:      - InlinedLoc: 'a.c:3:5'

declare void @unrelated() nounwind

define void @main(ptr noundef %p) !dbg !10 {
  store i32 1, ptr %p, align 4, !dbg !20
  call void @unrelated(), !dbg !21
  store i32 2, ptr %p, align 4, !dbg !22
  ret void, !dbg !23
}

!llvm.dbg.cu = !{!0}
!llvm.module.flags = !{!1}

!0 = distinct !DICompileUnit(language: DW_LANG_C11, file: !2, producer: "clang", isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!1 = !{i32 2, !"Debug Info Version", i32 3}
!2 = !DIFile(filename: "a.c", directory: "/")
!3 = !DISubroutineType(types: !4)
!4 = !{null}
!10 = distinct !DISubprogram(name: "main", scope: !2, file: !2, line: 30, type: !3, scopeLine: 30, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!11 = distinct !DISubprogram(name: "inner<int>", scope: !2, file: !2, line: 2, type: !3, scopeLine: 2, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!12 = distinct !DISubprogram(name: "outer", scope: !2, file: !2, line: 19, type: !3, scopeLine: 19, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!13 = !DILocation(line: 0, scope: !10)
!14 = !DILocation(line: 20, column: 3, scope: !12, inlinedAt: !13)
!20 = !DILocation(line: 3, column: 5, scope: !11, inlinedAt: !14)
!21 = !DILocation(line: 5, column: 5, scope: !11, inlinedAt: !14)
!22 = !DILocation(line: 4, column: 5, scope: !11, inlinedAt: !14)
!23 = !DILocation(line: 31, column: 1, scope: !10)
