; RUN: opt -passes=dse -pass-remarks-missed='^dse$' -disable-output %s 2>&1 | FileCheck %s --implicit-check-not=remark
; RUN: opt -passes=dse -S %s | FileCheck %s --check-prefix=IR

; Nothing in a programmer's source can change a write and the call that may
; read it when both are in a system header, such as the C++ library's, inlined
; into the programmer's function. A write in the programmer's source is
; reported.

; CHECK: remark: user.cc:12:3: write through a pointer argument not removed: call to 'unrelated' may read it; keep it in a local and store once

; IR-LABEL: define void @in_header(
; IR:         store i32 1, ptr %p
; IR-LABEL: define void @in_user_code(
; IR:         store i32 1, ptr %p

declare void @unrelated() nounwind

define void @in_header(ptr noundef %p) !dbg !10 {
  store i32 1, ptr %p, align 4, !dbg !20
  call void @unrelated(), !dbg !21
  store i32 2, ptr %p, align 4, !dbg !22
  ret void, !dbg !23
}

define void @in_user_code(ptr noundef %p) !dbg !30 {
  store i32 1, ptr %p, align 4, !dbg !31
  call void @unrelated(), !dbg !32
  store i32 2, ptr %p, align 4, !dbg !33
  ret void, !dbg !34
}

!llvm.dbg.cu = !{!0}
!llvm.module.flags = !{!1}

!0 = distinct !DICompileUnit(language: DW_LANG_C_plus_plus_14, file: !2, producer: "clang", isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!1 = !{i32 2, !"Debug Info Version", i32 3}
!2 = !DIFile(filename: "user.cc", directory: "/")
!3 = !DISubroutineType(types: !4)
!4 = !{null}
!5 = !DIFile(filename: "vector", directory: "/Library/SDKs/MacOSX.sdk/usr/include/c++/v1")
!10 = distinct !DISubprogram(name: "in_header", scope: !5, file: !5, line: 5, type: !3, scopeLine: 5, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!20 = !DILocation(line: 6, column: 3, scope: !10)
!21 = !DILocation(line: 7, column: 3, scope: !10)
!22 = !DILocation(line: 8, column: 3, scope: !10)
!23 = !DILocation(line: 9, column: 1, scope: !10)
!30 = distinct !DISubprogram(name: "in_user_code", scope: !2, file: !2, line: 11, type: !3, scopeLine: 11, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!31 = !DILocation(line: 12, column: 3, scope: !30)
!32 = !DILocation(line: 13, column: 3, scope: !30)
!33 = !DILocation(line: 14, column: 3, scope: !30)
!34 = !DILocation(line: 15, column: 1, scope: !30)
