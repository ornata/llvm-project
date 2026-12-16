; RUN: opt -passes=memcpyopt -pass-remarks-missed=memcpyopt -disable-output %s 2>&1 | FileCheck %s --check-prefix=REMARK --implicit-check-not=remark
; RUN: opt -passes=memcpyopt -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes=memcpyopt -S %s | FileCheck %s --check-prefix=IR
; RUN: opt -passes=memcpyopt -pass-remarks-missed=memcpyopt -S %s 2>/dev/null | FileCheck %s --check-prefix=IR

target datalayout = "e-i64:64-f80:128-n8:16:32:64-S128"

@sink = global ptr null

; REMARK: remark: immut.c:12:3: copy of '*src' passed to 'reader' not removed (Bytes=64, Arg=1); argument not known to be captures(none)
; REMARK: remark: immut.c:22:3: copy passed to 'unaliased' not removed (Bytes=64, Arg=1); argument not known to be noalias

; YAML-LABEL: Name: ArgumentCopyKept
; YAML-NEXT:  DebugLoc: { File: immut.c, Line: 12, Column: 3 }
; YAML-NEXT:  Function: captured
; YAML:       - Source: src
; YAML:       - Callee: reader
; YAML:       - Bytes: '64'
; YAML:       - ArgNo: '1'
; YAML-LABEL: Name: ArgumentCopyKept
; YAML-NEXT:  DebugLoc: { File: immut.c, Line: 22, Column: 3 }
; YAML-NEXT:  Function: aliased

declare void @reader(ptr readonly) memory(argmem: read)
declare void @reader_nocapture(ptr readonly captures(none)) memory(argmem: read)
declare void @unaliased(ptr readonly captures(none))
declare void @unaliased_noalias(ptr noalias readonly captures(none))
declare void @llvm.memcpy.p0.p0.i64(ptr noalias nocapture writeonly, ptr noalias nocapture readonly, i64, i1 immarg)

; IR-LABEL: @captured(
; IR:         call void @reader(ptr %tmp)
define void @captured(ptr noalias readonly align 8 %src) !dbg !10 {
    #dbg_value(ptr %src, !11, !DIExpression(), !12)
  %tmp = alloca [8 x i64], align 8
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %tmp, ptr align 8 %src, i64 64, i1 false), !dbg !12
  call void @reader(ptr %tmp), !dbg !13
  ret void
}

; IR-LABEL: @captured_raised(
; IR:         call void @reader_nocapture(ptr %src)
define void @captured_raised(ptr noalias readonly align 8 %src) !dbg !14 {
  %tmp = alloca [8 x i64], align 8
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %tmp, ptr align 8 %src, i64 64, i1 false), !dbg !15
  call void @reader_nocapture(ptr %tmp), !dbg !16
  ret void
}

; IR-LABEL: @aliased(
; IR:         call void @unaliased(ptr %tmp)
define void @aliased(ptr noalias readonly align 8 %src) !dbg !20 {
  %tmp = alloca [8 x i64], align 8
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %tmp, ptr align 8 %src, i64 64, i1 false), !dbg !21
  store ptr %tmp, ptr @sink, align 8
  call void @unaliased(ptr %tmp), !dbg !22
  ret void
}

; IR-LABEL: @aliased_raised(
; IR:         call void @unaliased_noalias(ptr %src)
define void @aliased_raised(ptr noalias readonly align 8 %src) !dbg !23 {
  %tmp = alloca [8 x i64], align 8
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %tmp, ptr align 8 %src, i64 64, i1 false), !dbg !24
  store ptr %tmp, ptr @sink, align 8
  call void @unaliased_noalias(ptr %tmp), !dbg !25
  ret void
}

; The source is written between the copy and the call: no attribute helps.
; IR-LABEL: @silent_written(
; IR:         call void @reader(ptr %tmp)
define void @silent_written(ptr noalias align 8 %src) !dbg !30 {
  %tmp = alloca [8 x i64], align 8
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %tmp, ptr align 8 %src, i64 64, i1 false), !dbg !31
  store i64 0, ptr %src, align 8
  call void @reader(ptr %tmp), !dbg !32
  ret void
}

; The temporary is bigger than the copy: no attribute helps.
; IR-LABEL: @silent_partial(
; IR:         call void @reader(ptr %tmp)
define void @silent_partial(ptr noalias readonly align 8 %src) !dbg !40 {
  %tmp = alloca [16 x i64], align 8
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %tmp, ptr align 8 %src, i64 64, i1 false), !dbg !41
  call void @reader(ptr %tmp), !dbg !42
  ret void
}

!llvm.dbg.cu = !{!0}
!llvm.module.flags = !{!3, !4}

!0 = distinct !DICompileUnit(language: DW_LANG_C11, file: !1, producer: "test", isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!1 = !DIFile(filename: "immut.c", directory: "/")
!3 = !{i32 2, !"Dwarf Version", i32 5}
!4 = !{i32 2, !"Debug Info Version", i32 3}
!5 = !DISubroutineType(types: !6)
!6 = !{null}
!7 = !DIBasicType(name: "long", size: 64, encoding: DW_ATE_signed)
!8 = !DIDerivedType(tag: DW_TAG_pointer_type, baseType: !7, size: 64)
!10 = distinct !DISubprogram(name: "captured", scope: !1, file: !1, line: 10, type: !5, spFlags: DISPFlagDefinition, unit: !0)
!11 = !DILocalVariable(name: "src", arg: 1, scope: !10, file: !1, line: 10, type: !8)
!12 = !DILocation(line: 11, column: 3, scope: !10)
!13 = !DILocation(line: 12, column: 3, scope: !10)
!14 = distinct !DISubprogram(name: "captured_raised", scope: !1, file: !1, line: 14, type: !5, spFlags: DISPFlagDefinition, unit: !0)
!15 = !DILocation(line: 15, column: 3, scope: !14)
!16 = !DILocation(line: 16, column: 3, scope: !14)
!20 = distinct !DISubprogram(name: "aliased", scope: !1, file: !1, line: 20, type: !5, spFlags: DISPFlagDefinition, unit: !0)
!21 = !DILocation(line: 21, column: 3, scope: !20)
!22 = !DILocation(line: 22, column: 3, scope: !20)
!23 = distinct !DISubprogram(name: "aliased_raised", scope: !1, file: !1, line: 23, type: !5, spFlags: DISPFlagDefinition, unit: !0)
!24 = !DILocation(line: 24, column: 3, scope: !23)
!25 = !DILocation(line: 25, column: 3, scope: !23)
!30 = distinct !DISubprogram(name: "silent_written", scope: !1, file: !1, line: 30, type: !5, spFlags: DISPFlagDefinition, unit: !0)
!31 = !DILocation(line: 31, column: 3, scope: !30)
!32 = !DILocation(line: 32, column: 3, scope: !30)
!40 = distinct !DISubprogram(name: "silent_partial", scope: !1, file: !1, line: 40, type: !5, spFlags: DISPFlagDefinition, unit: !0)
!41 = !DILocation(line: 41, column: 3, scope: !40)
!42 = !DILocation(line: 42, column: 3, scope: !40)
