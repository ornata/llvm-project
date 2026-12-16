; RUN: opt -passes=memcpyopt -pass-remarks=memcpyopt -disable-output %s 2>&1 | FileCheck %s --check-prefix=REMARK --implicit-check-not=remark
; RUN: opt -passes=memcpyopt -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes=memcpyopt -S %s | FileCheck %s --check-prefix=IR
; RUN: opt -passes=memcpyopt -pass-remarks=memcpyopt -S %s 2>/dev/null | FileCheck %s --check-prefix=IR

target datalayout = "e-i64:64-f80:128-n8:16:32:64-S128"

; REMARK: remark: passed.c:12:8: copy of 'no_throw' result into '*out' removed (Bytes=64)
; REMARK: remark: passed.c:22:3: copy of '*src' passed to 'reader' removed (Bytes=64, Arg=1)
; REMARK: remark: passed.c:32:8: copy of 'no_throw8' result removed (Bytes=8)

; YAML-LABEL: --- !Passed
; YAML-NEXT:  Pass:            memcpyopt
; YAML-NEXT:  Name:            CallSlot
; YAML-NEXT:  DebugLoc:        { File: passed.c, Line: 12, Column: 8 }
; YAML-NEXT:  Function:        call_slot
; YAML:       - Callee:          no_throw
; YAML:       - Dest:            out
; YAML:       - Bytes:           '64'
; YAML-LABEL: --- !Passed
; YAML-NEXT:  Pass:            memcpyopt
; YAML-NEXT:  Name:            MemCpyInstr
; YAML-NEXT:  DebugLoc:        { File: passed.c, Line: 22, Column: 3 }
; YAML-NEXT:  Function:        immut
; YAML:       - Source:          src
; YAML:       - Callee:          reader
; YAML:       - Bytes:           '64'
; YAML:       - ArgNo:           '1'
; YAML-LABEL: --- !Passed
; YAML-NEXT:  Pass:            memcpyopt
; YAML-NEXT:  Name:            CallSlot
; YAML-NEXT:  DebugLoc:        { File: passed.c, Line: 32, Column: 8 }
; YAML-NEXT:  Function:        store_of_load

declare void @no_throw(ptr nocapture writable sret([8 x i64]) align 8, i32) nounwind willreturn memory(argmem: readwrite)
declare void @reader(ptr readonly captures(none)) memory(argmem: read)
declare void @llvm.memcpy.p0.p0.i64(ptr noalias nocapture writeonly, ptr noalias nocapture readonly, i64, i1 immarg)

; IR-LABEL: @call_slot(
; IR-NOT:     llvm.memcpy
define void @call_slot(ptr noalias nocapture writable dereferenceable(64) align 8 %out, i32 %x) !dbg !10 {
    #dbg_value(ptr %out, !11, !DIExpression(), !12)
  %tmp = alloca [8 x i64], align 8
  call void @no_throw(ptr sret([8 x i64]) align 8 %tmp, i32 %x), !dbg !13
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 8 %tmp, i64 64, i1 false), !dbg !14
  ret void
}

; IR-LABEL: @immut(
; IR:         call void @reader(ptr %src)
define void @immut(ptr noalias readonly align 8 %src) !dbg !20 {
    #dbg_value(ptr %src, !21, !DIExpression(), !22)
  %tmp = alloca [8 x i64], align 8
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %tmp, ptr align 8 %src, i64 64, i1 false), !dbg !22
  call void @reader(ptr %tmp), !dbg !23
  ret void
}

; IR-LABEL: @store_of_load(
; IR-NOT:     load i64
define void @store_of_load(ptr noalias nocapture writable dereferenceable(8) align 8 %out, i32 %x) !dbg !30 {
  %tmp = alloca i64, align 8
  call void @no_throw8(ptr sret(i64) align 8 %tmp, i32 %x), !dbg !31
  %v = load i64, ptr %tmp, align 8
  store i64 %v, ptr %out, align 8, !dbg !32
  ret void
}

declare void @no_throw8(ptr nocapture writable sret(i64) align 8, i32) nounwind willreturn memory(argmem: readwrite)

!llvm.dbg.cu = !{!0}
!llvm.module.flags = !{!3, !4}

!0 = distinct !DICompileUnit(language: DW_LANG_C11, file: !1, producer: "test", isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!1 = !DIFile(filename: "passed.c", directory: "/")
!3 = !{i32 2, !"Dwarf Version", i32 5}
!4 = !{i32 2, !"Debug Info Version", i32 3}
!5 = !DISubroutineType(types: !6)
!6 = !{null}
!7 = !DIBasicType(name: "long", size: 64, encoding: DW_ATE_signed)
!8 = !DIDerivedType(tag: DW_TAG_pointer_type, baseType: !7, size: 64)
!10 = distinct !DISubprogram(name: "call_slot", scope: !1, file: !1, line: 10, type: !5, spFlags: DISPFlagDefinition, unit: !0)
!11 = !DILocalVariable(name: "out", arg: 1, scope: !10, file: !1, line: 10, type: !8)
!12 = !DILocation(line: 10, column: 1, scope: !10)
!13 = !DILocation(line: 11, column: 3, scope: !10)
!14 = !DILocation(line: 12, column: 8, scope: !10)
!20 = distinct !DISubprogram(name: "immut", scope: !1, file: !1, line: 20, type: !5, spFlags: DISPFlagDefinition, unit: !0)
!21 = !DILocalVariable(name: "src", arg: 1, scope: !20, file: !1, line: 20, type: !8)
!22 = !DILocation(line: 21, column: 3, scope: !20)
!23 = !DILocation(line: 22, column: 3, scope: !20)
!30 = distinct !DISubprogram(name: "store_of_load", scope: !1, file: !1, line: 30, type: !5, spFlags: DISPFlagDefinition, unit: !0)
!31 = !DILocation(line: 31, column: 3, scope: !30)
!32 = !DILocation(line: 32, column: 8, scope: !30)
