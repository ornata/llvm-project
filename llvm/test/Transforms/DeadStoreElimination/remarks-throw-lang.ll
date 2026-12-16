; RUN: opt -passes=dse -pass-remarks-missed='^dse$' -disable-output %s 2>&1 | FileCheck %s --implicit-check-not=remark
; RUN: opt -passes=dse -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes=dse -S %s | FileCheck %s --check-prefix=IR
; RUN: opt -passes=dse -pass-remarks-missed='^dse$' -S %s 2>/dev/null | FileCheck %s --check-prefix=IR

; What a remark about a write kept for a call that may throw says depends on the
; language of the function: what a programmer can change for C++, a panic for
; Rust, that the Swift compiler does not mark the call as unable to unwind, and
; neither for a language we know nothing about. A mangled name that debug info
; does not help read is left out.

; CHECK: remark: lang.cpp:5:6: write through a pointer argument not removed: call to 'may_throw' may throw; mark the function noexcept
; CHECK: remark: lang.rs:5:6: write through a pointer argument not removed: call to 'test::may_panic' may panic
; CHECK: remark: lang.swift:5:6: write through a pointer argument not removed: a call may unwind; frontend did not mark it nounwind
; CHECK: remark: lang.f:5:6: write through a pointer argument not removed: call to 'may_throw' may throw or panic

; YAML-LABEL: --- !Missed
; YAML-NEXT:  Pass: dse
; YAML-NEXT:  Name: WriteVisibleOnThrow
; YAML-NEXT:  DebugLoc: { File: lang.cpp, Line: 5, Column: 6 }
; YAML-NEXT:  Function: cxx
; YAML:         - Callee: may_throw
; YAML:       - CallLoc: 'lang.cpp:6:3'
; YAML-NEXT:      DebugLoc: { File: lang.cpp, Line: 6, Column: 3 }
; YAML-LABEL: --- !Missed
; YAML-NEXT:  Pass: dse
; YAML-NEXT:  Name: WriteVisibleOnThrow
; YAML-NEXT:  DebugLoc: { File: lang.rs, Line: 5, Column: 6 }
; YAML-NEXT:  Function: rust
; YAML:         - Callee: 'test::may_panic'
; YAML-LABEL: --- !Missed
; YAML-NEXT:  Pass: dse
; YAML-NEXT:  Name: WriteVisibleOnThrow
; YAML-NEXT:  DebugLoc: { File: lang.swift, Line: 5, Column: 6 }
; YAML-NEXT:  Function: swift
; YAML:         - String: a call

; IR-LABEL: define void @cxx(
; IR:         store i32 1, ptr %p
; IR-LABEL: define void @rust(
; IR:         store i32 1, ptr %p
; IR-LABEL: define void @swift(
; IR:         store i32 1, ptr %p
; IR-LABEL: define void @other(
; IR:         store i32 1, ptr %p

declare !dbg !30 void @may_throw()
declare void @_ZN4test9may_panic17h0123456789abcdefE()
declare void @"$s4test5thrownyyF"()
declare void @may_throw_other()

define void @cxx(ptr noalias noundef %p) !dbg !10 {
  store i32 1, ptr %p, align 4, !dbg !11
  call void @may_throw(), !dbg !12
  store i32 2, ptr %p, align 4, !dbg !13
  ret void
}

define void @rust(ptr noalias noundef %p) !dbg !20 {
  store i32 1, ptr %p, align 4, !dbg !21
  call void @_ZN4test9may_panic17h0123456789abcdefE(), !dbg !22
  store i32 2, ptr %p, align 4, !dbg !23
  ret void
}

define void @swift(ptr noalias noundef %p) !dbg !40 {
  store i32 1, ptr %p, align 4, !dbg !41
  call void @"$s4test5thrownyyF"(), !dbg !42
  store i32 2, ptr %p, align 4, !dbg !43
  ret void
}

define void @other(ptr noalias noundef %p) !dbg !50 {
  store i32 1, ptr %p, align 4, !dbg !51
  call void @may_throw(), !dbg !52
  store i32 2, ptr %p, align 4, !dbg !53
  ret void
}

!llvm.dbg.cu = !{!0, !1, !2, !3}
!llvm.module.flags = !{!4}

!0 = distinct !DICompileUnit(language: DW_LANG_C_plus_plus_14, file: !5, producer: "clang", isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!1 = distinct !DICompileUnit(language: DW_LANG_Rust, file: !6, producer: "rustc", isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!2 = distinct !DICompileUnit(language: DW_LANG_Swift, file: !7, producer: "swiftc", isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!3 = distinct !DICompileUnit(language: DW_LANG_Fortran90, file: !8, producer: "flang", isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!4 = !{i32 2, !"Debug Info Version", i32 3}
!5 = !DIFile(filename: "lang.cpp", directory: "/")
!6 = !DIFile(filename: "lang.rs", directory: "/")
!7 = !DIFile(filename: "lang.swift", directory: "/")
!8 = !DIFile(filename: "lang.f", directory: "/")
!9 = !DISubroutineType(types: !14)
!14 = !{null}

!10 = distinct !DISubprogram(name: "cxx", scope: !5, file: !5, line: 4, type: !9, scopeLine: 4, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !0)
!11 = !DILocation(line: 5, column: 6, scope: !10)
!12 = !DILocation(line: 6, column: 3, scope: !10)
!13 = !DILocation(line: 7, column: 6, scope: !10)
!20 = distinct !DISubprogram(name: "rust", scope: !6, file: !6, line: 4, type: !9, scopeLine: 4, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !1)
!21 = !DILocation(line: 5, column: 6, scope: !20)
!22 = !DILocation(line: 6, column: 3, scope: !20)
!23 = !DILocation(line: 7, column: 6, scope: !20)
!30 = !DISubprogram(name: "may_throw", scope: !5, file: !5, line: 1, type: !9, spFlags: DISPFlagOptimized)
!40 = distinct !DISubprogram(name: "swift", scope: !7, file: !7, line: 4, type: !9, scopeLine: 4, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!41 = !DILocation(line: 5, column: 6, scope: !40)
!42 = !DILocation(line: 6, column: 3, scope: !40)
!43 = !DILocation(line: 7, column: 6, scope: !40)
!50 = distinct !DISubprogram(name: "other", scope: !8, file: !8, line: 4, type: !9, scopeLine: 4, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !3)
!51 = !DILocation(line: 5, column: 6, scope: !50)
!52 = !DILocation(line: 6, column: 3, scope: !50)
!53 = !DILocation(line: 7, column: 6, scope: !50)
