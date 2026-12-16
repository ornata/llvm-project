; RUN: opt -passes=function-attrs -pass-remarks=function-attrs -disable-output %s 2>&1 | FileCheck %s --check-prefix=REMARK --implicit-check-not=remark
; RUN: opt -passes=function-attrs -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes=function-attrs -S %s | FileCheck %s --check-prefix=IR
; RUN: opt -passes=function-attrs -pass-remarks=function-attrs -S %s 2>/dev/null | FileCheck %s --check-prefix=IR

; REMARK: remark: remarks.c:10:0: 'pure_function' marked nounwind
; REMARK: remark: remarks.c:10:0: 'pure_function' marked willreturn
; REMARK: remark: remarks.c:20:0: 'calls_marked' marked nounwind
; REMARK: remark: remarks.c:20:0: 'calls_marked' marked willreturn
; REMARK: remark: <unknown>:0:0: 'no_debug_info' marked nounwind
; REMARK: remark: <unknown>:0:0: 'no_debug_info' marked willreturn

; YAML-LABEL: --- !Passed
; YAML-NEXT:  Pass: function-attrs
; YAML-NEXT:  Name: NoUnwind
; YAML-NEXT:  DebugLoc: { File: remarks.c, Line: 10, Column: 0 }
; YAML-NEXT:  Function: pure_function
; YAML:       - Function: pure_function
; YAML-LABEL: --- !Passed
; YAML-NEXT:  Pass: function-attrs
; YAML-NEXT:  Name: WillReturn
; YAML-NEXT:  DebugLoc: { File: remarks.c, Line: 10, Column: 0 }
; YAML-NEXT:  Function: pure_function

declare void @marked() nounwind willreturn
declare void @unmarked()

; IR: Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(none)
; IR-NEXT: define i32 @pure_function(
define i32 @pure_function(i32 %x) !dbg !10 {
  %r = add i32 %x, 1, !dbg !11
  ret i32 %r, !dbg !11
}

define void @calls_marked() !dbg !12 {
  call void @marked(), !dbg !13
  ret void, !dbg !13
}

define i32 @no_debug_info(i32 %x) {
  ret i32 %x
}

; Already marked, so there is nothing to report.
define void @already_marked() nounwind willreturn !dbg !14 {
  ret void, !dbg !15
}

; Not inferred, so there is no passed remark.
define void @calls_unmarked() !dbg !16 {
  call void @unmarked(), !dbg !17
  ret void, !dbg !17
}

!llvm.dbg.cu = !{!0}
!llvm.module.flags = !{!2}

!0 = distinct !DICompileUnit(language: DW_LANG_C11, file: !1, isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!1 = !DIFile(filename: "remarks.c", directory: "/")
!2 = !{i32 2, !"Debug Info Version", i32 3}
!3 = !DISubroutineType(types: !{})
!10 = distinct !DISubprogram(name: "pure_function", scope: !1, file: !1, line: 10, type: !3, scopeLine: 10, spFlags: DISPFlagDefinition, unit: !0)
!11 = !DILocation(line: 11, column: 3, scope: !10)
!12 = distinct !DISubprogram(name: "calls_marked", scope: !1, file: !1, line: 20, type: !3, scopeLine: 20, spFlags: DISPFlagDefinition, unit: !0)
!13 = !DILocation(line: 21, column: 3, scope: !12)
!14 = distinct !DISubprogram(name: "already_marked", scope: !1, file: !1, line: 30, type: !3, scopeLine: 30, spFlags: DISPFlagDefinition, unit: !0)
!15 = !DILocation(line: 31, column: 3, scope: !14)
!16 = distinct !DISubprogram(name: "calls_unmarked", scope: !1, file: !1, line: 40, type: !3, scopeLine: 40, spFlags: DISPFlagDefinition, unit: !0)
!17 = !DILocation(line: 41, column: 3, scope: !16)
