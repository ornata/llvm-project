; RUN: opt -passes=memcpyopt -pass-remarks-missed=memcpyopt -disable-output %s 2>&1 | FileCheck %s --check-prefix=REMARK --implicit-check-not=remark
; RUN: opt -passes=memcpyopt -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes=memcpyopt -S %s | FileCheck %s --check-prefix=IR
; RUN: opt -passes=memcpyopt -pass-remarks-missed=memcpyopt -S %s 2>/dev/null | FileCheck %s --check-prefix=IR

target datalayout = "e-i64:64-f80:128-n8:16:32:64-S128"

; REMARK: remark: callslot.c:12:8: copy of 'may_throw' result into '*out' not removed (Bytes=64); 'may_throw' not known to be nounwind
; REMARK: remark: callslot.c:22:8: copy of 'slow' result not removed (Bytes=64); 'slow' not known to be willreturn
; REMARK: remark: callslot.c:32:8: copy of 'keep' result not removed (Bytes=64); argument 1 of 'keep' not known to be captures(none)
; REMARK: remark: callslot.c:42:8: copy of 'touchy' result not removed (Bytes=64); 'touchy' not known to be memory(argmem: readwrite)
; REMARK: remark: callslot.c:52:8: copy of 'fill' result not removed (Bytes=64); destination not known to be align(16)

; YAML-LABEL: Name: ResultCopyKept
; YAML-NEXT:  DebugLoc: { File: callslot.c, Line: 12, Column: 8 }
; YAML-NEXT:  Function: unwind
; YAML:       - Callee: may_throw
; YAML:       - Dest: out
; YAML:       - Bytes: '64'
; YAML-LABEL: Name: ResultCopyKept
; YAML-NEXT:  DebugLoc: { File: callslot.c, Line: 22, Column: 8 }
; YAML-NEXT:  Function: deref
; YAML-LABEL: Name: ResultCopyKept
; YAML-NEXT:  DebugLoc: { File: callslot.c, Line: 32, Column: 8 }
; YAML-NEXT:  Function: captured
; YAML:       - Callee: keep
; YAML:       - ArgNo: '1'
; YAML-LABEL: Name: ResultCopyKept
; YAML-NEXT:  DebugLoc: { File: callslot.c, Line: 42, Column: 8 }
; YAML-NEXT:  Function: modref
; YAML-LABEL: Name: ResultCopyKept
; YAML-NEXT:  DebugLoc: { File: callslot.c, Line: 52, Column: 8 }
; YAML-NEXT:  Function: align
; YAML:       - Align: '16'

declare void @may_throw(ptr nocapture writable sret([8 x i64]) align 8, i32) willreturn memory(argmem: readwrite)
declare void @no_throw(ptr nocapture writable sret([8 x i64]) align 8, i32) nounwind willreturn memory(argmem: readwrite)
declare void @slow(ptr nocapture writable sret([8 x i64]) align 8, i32) nounwind memory(argmem: readwrite)
declare void @keep(ptr writable sret([8 x i64]) align 8, i32) nounwind willreturn memory(argmem: readwrite)
declare void @touchy(ptr nocapture writable sret([8 x i64]) align 8, i32) nounwind willreturn
declare void @fill(ptr nocapture writable sret([8 x i64]) align 16, i32) nounwind willreturn memory(argmem: readwrite)
declare void @opaque() memory(none)
declare void @other()
declare void @llvm.memcpy.p0.p0.i64(ptr noalias nocapture writeonly, ptr noalias nocapture readonly, i64, i1 immarg)

; IR-LABEL: @unwind(
; IR:         call void @llvm.memcpy
define void @unwind(ptr noalias nocapture writable dereferenceable(64) align 8 %out, i32 %x) !dbg !10 {
    #dbg_value(ptr %out, !11, !DIExpression(), !12)
  %tmp = alloca [8 x i64], align 8
  call void @may_throw(ptr sret([8 x i64]) align 8 %tmp, i32 %x), !dbg !13
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 8 %tmp, i64 64, i1 false), !dbg !14
  ret void
}

; The callee cannot throw: the copy goes away.
; IR-LABEL: @unwind_raised(
; IR-NOT:     llvm.memcpy
define void @unwind_raised(ptr noalias nocapture writable dereferenceable(64) align 8 %out, i32 %x) !dbg !15 {
  %tmp = alloca [8 x i64], align 8
  call void @no_throw(ptr sret([8 x i64]) align 8 %tmp, i32 %x), !dbg !16
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 8 %tmp, i64 64, i1 false), !dbg !17
  ret void
}

; IR-LABEL: @deref(
; IR:         call void @llvm.memcpy
define void @deref(ptr %out, i32 %x) !dbg !20 {
  %tmp = alloca [8 x i64], align 8
  call void @slow(ptr sret([8 x i64]) align 8 %tmp, i32 %x), !dbg !21
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 8 %tmp, i64 64, i1 false), !dbg !22
  ret void
}

; IR-LABEL: @deref_raised(
; IR-NOT:     llvm.memcpy
define void @deref_raised(ptr %out, i32 %x) !dbg !23 {
  %tmp = alloca [8 x i64], align 8
  call void @no_throw(ptr sret([8 x i64]) align 8 %tmp, i32 %x), !dbg !24
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 8 %tmp, i64 64, i1 false), !dbg !25
  ret void
}

; IR-LABEL: @captured(
; IR:         call void @llvm.memcpy
define void @captured(ptr noalias nocapture writable dereferenceable(64) align 8 %out, i32 %x) !dbg !30 {
  %tmp = alloca [8 x i64], align 8
  call void @keep(ptr sret([8 x i64]) align 8 %tmp, i32 %x), !dbg !31
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 8 %tmp, i64 64, i1 false), !dbg !32
  call void @other()
  ret void
}

; IR-LABEL: @captured_raised(
; IR-NOT:     llvm.memcpy
define void @captured_raised(ptr noalias nocapture writable dereferenceable(64) align 8 %out, i32 %x) !dbg !33 {
  %tmp = alloca [8 x i64], align 8
  call void @no_throw(ptr sret([8 x i64]) align 8 %tmp, i32 %x), !dbg !34
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 8 %tmp, i64 64, i1 false), !dbg !35
  call void @other()
  ret void
}

; IR-LABEL: @modref(
; IR:         call void @llvm.memcpy
define void @modref(ptr %out, i32 %x) !dbg !40 {
  %tmp = alloca [8 x i64], align 8
  call void @touchy(ptr sret([8 x i64]) align 8 %tmp, i32 %x), !dbg !41
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 8 %tmp, i64 64, i1 false), !dbg !42
  ret void
}

; IR-LABEL: @modref_raised(
; IR-NOT:     llvm.memcpy
define void @modref_raised(ptr %out, i32 %x) !dbg !43 {
  %tmp = alloca [8 x i64], align 8
  call void @no_throw(ptr sret([8 x i64]) align 8 %tmp, i32 %x), !dbg !44
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 8 %tmp, i64 64, i1 false), !dbg !45
  ret void
}

; IR-LABEL: @align(
; IR:         call void @llvm.memcpy
define void @align(ptr noalias nocapture writable dereferenceable(64) %out, i32 %x) !dbg !50 {
  %tmp = alloca [8 x i64], align 16
  call void @fill(ptr sret([8 x i64]) align 16 %tmp, i32 %x), !dbg !51
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 16 %tmp, i64 64, i1 false), !dbg !52
  ret void
}

; IR-LABEL: @align_raised(
; IR-NOT:     llvm.memcpy
define void @align_raised(ptr noalias nocapture writable dereferenceable(64) align 16 %out, i32 %x) !dbg !53 {
  %tmp = alloca [8 x i64], align 16
  call void @fill(ptr sret([8 x i64]) align 16 %tmp, i32 %x), !dbg !54
  call void @llvm.memcpy.p0.p0.i64(ptr align 16 %out, ptr align 16 %tmp, i64 64, i1 false), !dbg !55
  ret void
}

; Another instruction that may not return sits between the call and the copy,
; and the destination is not an argument: no attribute helps.
; IR-LABEL: @silent_between(
; IR:         call void @llvm.memcpy
define void @silent_between(ptr %pp, i32 %x) !dbg !60 {
  %out = load ptr, ptr %pp, align 8
  %tmp = alloca [8 x i64], align 8
  call void @slow(ptr sret([8 x i64]) align 8 %tmp, i32 %x), !dbg !61
  call void @opaque(), !dbg !61
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 8 %tmp, i64 64, i1 false), !dbg !62
  ret void
}

; The temporary is read again after the copy: nothing about the callee matters.
; IR-LABEL: @silent_reused(
; IR:         call void @llvm.memcpy
define i64 @silent_reused(ptr noalias nocapture writable dereferenceable(64) align 8 %out, i32 %x) !dbg !70 {
  %tmp = alloca [8 x i64], align 8
  call void @may_throw(ptr sret([8 x i64]) align 8 %tmp, i32 %x), !dbg !71
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 8 %tmp, i64 64, i1 false), !dbg !72
  %v = load i64, ptr %tmp, align 8
  ret i64 %v
}

!llvm.dbg.cu = !{!0}
!llvm.module.flags = !{!3, !4}

!0 = distinct !DICompileUnit(language: DW_LANG_C11, file: !1, producer: "test", isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!1 = !DIFile(filename: "callslot.c", directory: "/")
!3 = !{i32 2, !"Dwarf Version", i32 5}
!4 = !{i32 2, !"Debug Info Version", i32 3}
!5 = !DISubroutineType(types: !6)
!6 = !{null}
!7 = !DIBasicType(name: "long", size: 64, encoding: DW_ATE_signed)
!8 = !DIDerivedType(tag: DW_TAG_pointer_type, baseType: !7, size: 64)
!10 = distinct !DISubprogram(name: "unwind", scope: !1, file: !1, line: 10, type: !5, spFlags: DISPFlagDefinition, unit: !0)
!11 = !DILocalVariable(name: "out", arg: 1, scope: !10, file: !1, line: 10, type: !8)
!12 = !DILocation(line: 10, column: 1, scope: !10)
!13 = !DILocation(line: 11, column: 3, scope: !10)
!14 = !DILocation(line: 12, column: 8, scope: !10)
!15 = distinct !DISubprogram(name: "unwind_raised", scope: !1, file: !1, line: 15, type: !5, spFlags: DISPFlagDefinition, unit: !0)
!16 = !DILocation(line: 16, column: 3, scope: !15)
!17 = !DILocation(line: 17, column: 8, scope: !15)
!20 = distinct !DISubprogram(name: "deref", scope: !1, file: !1, line: 20, type: !5, spFlags: DISPFlagDefinition, unit: !0)
!21 = !DILocation(line: 21, column: 3, scope: !20)
!22 = !DILocation(line: 22, column: 8, scope: !20)
!23 = distinct !DISubprogram(name: "deref_raised", scope: !1, file: !1, line: 23, type: !5, spFlags: DISPFlagDefinition, unit: !0)
!24 = !DILocation(line: 24, column: 3, scope: !23)
!25 = !DILocation(line: 25, column: 8, scope: !23)
!30 = distinct !DISubprogram(name: "captured", scope: !1, file: !1, line: 30, type: !5, spFlags: DISPFlagDefinition, unit: !0)
!31 = !DILocation(line: 31, column: 3, scope: !30)
!32 = !DILocation(line: 32, column: 8, scope: !30)
!33 = distinct !DISubprogram(name: "captured_raised", scope: !1, file: !1, line: 33, type: !5, spFlags: DISPFlagDefinition, unit: !0)
!34 = !DILocation(line: 34, column: 3, scope: !33)
!35 = !DILocation(line: 35, column: 8, scope: !33)
!40 = distinct !DISubprogram(name: "modref", scope: !1, file: !1, line: 40, type: !5, spFlags: DISPFlagDefinition, unit: !0)
!41 = !DILocation(line: 41, column: 3, scope: !40)
!42 = !DILocation(line: 42, column: 8, scope: !40)
!43 = distinct !DISubprogram(name: "modref_raised", scope: !1, file: !1, line: 43, type: !5, spFlags: DISPFlagDefinition, unit: !0)
!44 = !DILocation(line: 44, column: 3, scope: !43)
!45 = !DILocation(line: 45, column: 8, scope: !43)
!50 = distinct !DISubprogram(name: "align", scope: !1, file: !1, line: 50, type: !5, spFlags: DISPFlagDefinition, unit: !0)
!51 = !DILocation(line: 51, column: 3, scope: !50)
!52 = !DILocation(line: 52, column: 8, scope: !50)
!53 = distinct !DISubprogram(name: "align_raised", scope: !1, file: !1, line: 53, type: !5, spFlags: DISPFlagDefinition, unit: !0)
!54 = !DILocation(line: 54, column: 3, scope: !53)
!55 = !DILocation(line: 55, column: 8, scope: !53)
!60 = distinct !DISubprogram(name: "silent_between", scope: !1, file: !1, line: 60, type: !5, spFlags: DISPFlagDefinition, unit: !0)
!61 = !DILocation(line: 61, column: 3, scope: !60)
!62 = !DILocation(line: 62, column: 8, scope: !60)
!70 = distinct !DISubprogram(name: "silent_reused", scope: !1, file: !1, line: 70, type: !5, spFlags: DISPFlagDefinition, unit: !0)
!71 = !DILocation(line: 71, column: 3, scope: !70)
!72 = !DILocation(line: 72, column: 8, scope: !70)
