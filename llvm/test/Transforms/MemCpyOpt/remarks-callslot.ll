; RUN: opt -passes=memcpyopt -pass-remarks-missed=memcpyopt -disable-output %s 2>&1 | FileCheck %s --check-prefix=REMARK --implicit-check-not=remark
; RUN: opt -passes=memcpyopt -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes=memcpyopt -S %s | FileCheck %s --check-prefix=IR
; RUN: opt -passes=memcpyopt -pass-remarks-missed=memcpyopt -S %s 2>/dev/null | FileCheck %s --check-prefix=IR

target datalayout = "e-i64:64-f80:128-n8:16:32:64-S128"

; REMARK: remark: callslot.c:12:8: copy of 'may_throw' result into '*out' not removed: 'may_throw' may throw (Bytes=64); mark 'may_throw' __attribute__((nothrow))
; REMARK: remark: callslot.c:22:8: copy of 'slow' result not removed: 'slow' may not return (Bytes=64); define 'slow' in this file or use LTO
; REMARK: remark: callslot.c:32:8: copy of 'keep' result not removed: 'keep' may capture its result (Bytes=64); define 'keep' in this file or use LTO
; REMARK: remark: callslot.c:42:8: copy of 'touchy' result not removed: 'touchy' may touch other memory (Bytes=64); define 'touchy' in this file or use LTO
; REMARK: remark: callslot.c:82:8: copy of 'may_throw' result not removed: 'may_throw' may throw (Bytes=64); mark 'may_throw' noexcept
; REMARK: remark: callslot.c:92:8: copy of 'slow' result not removed: 'slow' may not return (Bytes=64); define 'slow' in this crate
; REMARK: remark: callslot.c:102:8: copy of 'fill' result not removed: the destination may be under-aligned (Bytes=64); frontend did not mark the destination align(16)
; REMARK: remark: callslot.c:141:5: copy of 'may_throw' result not removed: 'may_throw' may throw (Bytes=64); mark 'may_throw' __attribute__((nothrow)) (inlined from 'helper')
; REMARK: remark: callslot.c:112:8: copy of 'keep' result not removed: 'keep' may capture its result (Bytes=64); 'keep' is only declared here
; REMARK: remark: callslot.c:902:8: copy of 'slow_defined' result not removed: 'slow_defined' may not return (Bytes=64); frontend did not mark it willreturn
; REMARK: remark: callslot.c:122:8: copy of 'may_throw' result not removed: 'may_throw' may throw (Bytes=64); 'may_throw' is only declared here
; REMARK: remark: callslot.c:142:8: copy of 'bare' result into '*out' not removed: the destination may not be writable or be read on unwind (Bytes=64); frontend could mark 'out' writable dead_on_unwind
; REMARK: remark: callslot.c:152:8: copy of 'bare' result into '*out' not removed: the destination may be read on unwind (Bytes=64); frontend could mark 'out' dead_on_unwind
; REMARK: remark: callslot.c:162:8: copy of 'bare' result not removed: 'bare' may throw or not return (Bytes=64); 'bare' is only declared here
; REMARK: remark: callslot.c:172:8: copy of 'bare' result not removed: the destination may not be writable or be read on unwind (Bytes=64); frontend could mark it writable dead_on_unwind
; REMARK: remark: callslot.c:178:8: copy of 'bare' result not removed: 'bare' may throw or not return (Bytes=64); 'bare' is only declared here


; YAML-LABEL: Name: ResultCopyKept
; YAML-NEXT:  DebugLoc: { File: callslot.c, Line: 12, Column: 8 }
; YAML-NEXT:  Function: unwind
; YAML:       - Callee: may_throw
; YAML:       - Dest: out
; YAML:       - Bytes: '64'
; YAML:       - NoUnwind: 'true'
; YAML-LABEL: Name: ResultCopyKept
; YAML-NEXT:  DebugLoc: { File: callslot.c, Line: 22, Column: 8 }
; YAML-NEXT:  Function: deref
; YAML:       - WillReturn: 'true'
; YAML-LABEL: Name: ResultCopyKept
; YAML-NEXT:  DebugLoc: { File: callslot.c, Line: 32, Column: 8 }
; YAML-NEXT:  Function: captured
; YAML:       - Callee: keep
; YAML:       - NoCapture: '1'
; YAML-LABEL: Name: ResultCopyKept
; YAML-NEXT:  DebugLoc: { File: callslot.c, Line: 42, Column: 8 }
; YAML-NEXT:  Function: modref
; YAML:       - ArgMemOnly: 'true'
; YAML-LABEL: Name: ResultCopyKept
; YAML-NEXT:  DebugLoc: { File: callslot.c, Line: 82, Column: 8 }
; YAML-NEXT:  Function: cxx_unwind
; YAML-LABEL: Name: ResultCopyKept
; YAML-NEXT:  DebugLoc: { File: callslot.c, Line: 92, Column: 8 }
; YAML-NEXT:  Function: rust_deref
; YAML-LABEL: Name: ResultCopyKept
; YAML-NEXT:  DebugLoc: { File: callslot.c, Line: 102, Column: 8 }
; YAML-NEXT:  Function: rust_align
; YAML:       - DestAlign: '16'
; YAML-LABEL: Name: ResultCopyKept
; YAML-NEXT:  DebugLoc: { File: callslot.c, Line: 141, Column: 5 }
; YAML-NEXT:  Function: inlined
; YAML:       - Inlined: helper
; YAML:       - InlinedLoc: 'callslot.c:12:8'
; YAML-LABEL: Name: ResultCopyKept
; YAML-NEXT:  DebugLoc: { File: callslot.c, Line: 112, Column: 8 }
; YAML-NEXT:  Function: swift_captured
; YAML-LABEL: Name: ResultCopyKept
; YAML-NEXT:  DebugLoc: { File: callslot.c, Line: 902, Column: 8 }
; YAML-NEXT:  Function: swift_defined_callee
; YAML-LABEL: Name: ResultCopyKept
; YAML-NEXT:  DebugLoc: { File: callslot.c, Line: 122, Column: 8 }
; YAML-NEXT:  Function: other_unwind
; YAML-LABEL: Name: ResultCopyKept
; YAML-NEXT:  DebugLoc: { File: callslot.c, Line: 142, Column: 8 }
; YAML-NEXT:  Function: swift_inout
; YAML:       - Dest: out
; YAML:       - NoUnwind: 'true'
; YAML:       - WillReturn: 'true'
; YAML:       - DestWritable: '64'
; YAML:       - DestDeadOnUnwind: 'true'
; YAML-LABEL: Name: ResultCopyKept
; YAML-NEXT:  DebugLoc: { File: callslot.c, Line: 152, Column: 8 }
; YAML-NEXT:  Function: swift_inout_writable_only
; YAML:       - NoUnwind: 'true'
; YAML:       - DestDeadOnUnwind: 'true'
; YAML-LABEL: Name: ResultCopyKept
; YAML-NEXT:  DebugLoc: { File: callslot.c, Line: 162, Column: 8 }
; YAML-NEXT:  Function: swift_loaded_dest
; YAML-NOT:   DestWritable
; YAML:       - NoUnwind: 'true'
; YAML-LABEL: Name: ResultCopyKept
; YAML-NEXT:  DebugLoc: { File: callslot.c, Line: 172, Column: 8 }
; YAML-NEXT:  Function: swift_inout_between
; YAML:       - DestWritable: '64'
; YAML:       - DestDeadOnUnwind: 'true'
; YAML-NOT:   NoUnwind
; YAML-LABEL: Name: ResultCopyKept
; YAML-NEXT:  DebugLoc: { File: callslot.c, Line: 178, Column: 8 }
; YAML-NEXT:  Function: swift_inout_freed
; YAML-NOT:   DestWritable
; YAML:       - NoUnwind: 'true'

declare void @may_throw(ptr nocapture writable sret([8 x i64]) align 8, i32) willreturn memory(argmem: readwrite)
declare void @no_throw(ptr nocapture writable sret([8 x i64]) align 8, i32) nounwind willreturn memory(argmem: readwrite)
declare void @bare(ptr nocapture writable sret([8 x i64]) align 8, i32) memory(argmem: readwrite)
declare void @slow(ptr nocapture writable sret([8 x i64]) align 8, i32) nounwind memory(argmem: readwrite)
declare void @keep(ptr writable sret([8 x i64]) align 8, i32) nounwind willreturn memory(argmem: readwrite)
declare void @touchy(ptr nocapture writable sret([8 x i64]) align 8, i32) nounwind willreturn
declare void @fill(ptr nocapture writable sret([8 x i64]) align 16, i32) nounwind willreturn memory(argmem: readwrite)
declare void @opaque() memory(none)
declare i32 @sscanf(ptr, ptr, ...)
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

; In C++ the caller or the callee can be `noexcept`.
; IR-LABEL: @cxx_unwind(
; IR:         call void @llvm.memcpy
define void @cxx_unwind(ptr noalias nocapture writable dereferenceable(64) align 8 %out, i32 %x) !dbg !80 {
  %tmp = alloca [8 x i64], align 8
  call void @may_throw(ptr sret([8 x i64]) align 8 %tmp, i32 %x), !dbg !81
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 8 %tmp, i64 64, i1 false), !dbg !82
  ret void
}

; Rust has no attribute for this, but a definition of the callee would do.
; IR-LABEL: @rust_deref(
; IR:         call void @llvm.memcpy
define void @rust_deref(ptr %out, i32 %x) !dbg !90 {
  %tmp = alloca [8 x i64], align 8
  call void @slow(ptr sret([8 x i64]) align 8 %tmp, i32 %x), !dbg !91
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 8 %tmp, i64 64, i1 false), !dbg !92
  ret void
}

; Nothing in Rust states the alignment of the destination.
; IR-LABEL: @rust_align(
; IR:         call void @llvm.memcpy
define void @rust_align(ptr noalias nocapture writable dereferenceable(64) %out, i32 %x) !dbg !100 {
  %tmp = alloca [8 x i64], align 16
  call void @fill(ptr sret([8 x i64]) align 16 %tmp, i32 %x), !dbg !101
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 16 %tmp, i64 64, i1 false), !dbg !102
  ret void
}

; The copy comes from a function inlined at line 141: the remark is there, and
; names the function.
; IR-LABEL: @inlined(
; IR:         call void @llvm.memcpy
define void @inlined(ptr noalias nocapture writable dereferenceable(64) align 8 %out, i32 %x) !dbg !190 {
  %tmp = alloca [8 x i64], align 8
  call void @may_throw(ptr sret([8 x i64]) align 8 %tmp, i32 %x), !dbg !194
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 8 %tmp, i64 64, i1 false), !dbg !195
  ret void
}

; Swift has no source attribute for any of these.
; IR-LABEL: @swift_captured(
; IR:         call void @llvm.memcpy
define void @swift_captured(ptr noalias nocapture writable dereferenceable(64) align 8 %out, i32 %x) !dbg !110 {
  %tmp = alloca [8 x i64], align 8
  call void @keep(ptr sret([8 x i64]) align 8 %tmp, i32 %x), !dbg !111
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 8 %tmp, i64 64, i1 false), !dbg !112
  call void @other()
  ret void
}

; A Swift callee that is only declared has nothing that the frontend could have
; marked ("is only declared here", above); one with a body in the module does,
; so the remark says the frontend did not mark it.
define void @slow_defined(ptr nocapture writable sret([8 x i64]) align 8, i32) nounwind memory(argmem: readwrite) {
  ret void
}

; IR-LABEL: @swift_defined_callee(
; IR:         call void @llvm.memcpy
define void @swift_defined_callee(ptr %out, i32 %x) !dbg !900 {
  %tmp = alloca [8 x i64], align 8
  call void @slow_defined(ptr sret([8 x i64]) align 8 %tmp, i32 %x), !dbg !901
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 8 %tmp, i64 64, i1 false), !dbg !902
  ret void
}

; A language the remark knows nothing about.
; IR-LABEL: @other_unwind(
; IR:         call void @llvm.memcpy
define void @other_unwind(ptr noalias nocapture writable dereferenceable(64) align 8 %out, i32 %x) !dbg !120 {
  %tmp = alloca [8 x i64], align 8
  call void @may_throw(ptr sret([8 x i64]) align 8 %tmp, i32 %x), !dbg !121
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 8 %tmp, i64 64, i1 false), !dbg !122
  ret void
}

; The destination is a parameter, so either facts about the callee or about
; the parameter let the call write it. The frontend can mark the parameter.
; IR-LABEL: @swift_inout(
; IR:         call void @llvm.memcpy
define void @swift_inout(ptr noalias nocapture dereferenceable(64) align 8 %out, i32 %x) !dbg !140 {
    #dbg_value(ptr %out, !141, !DIExpression(), !142)
  %tmp = alloca [8 x i64], align 8
  call void @bare(ptr sret([8 x i64]) align 8 %tmp, i32 %x), !dbg !143
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 8 %tmp, i64 64, i1 false), !dbg !144
  ret void
}

; The parameter is writable and not read if the callee throws: the copy goes.
; IR-LABEL: @swift_inout_dest_raised(
; IR-NOT:     llvm.memcpy
define void @swift_inout_dest_raised(ptr noalias nocapture writable dead_on_unwind dereferenceable(64) align 8 %out, i32 %x) !dbg !145 {
  %tmp = alloca [8 x i64], align 8
  call void @bare(ptr sret([8 x i64]) align 8 %tmp, i32 %x), !dbg !146
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 8 %tmp, i64 64, i1 false), !dbg !147
  ret void
}

; One step short: writable alone does not hide the destination from an unwind.
; IR-LABEL: @swift_inout_writable_only(
; IR:         call void @llvm.memcpy
define void @swift_inout_writable_only(ptr noalias nocapture writable dereferenceable(64) align 8 %out, i32 %x) !dbg !150 {
    #dbg_value(ptr %out, !151, !DIExpression(), !152)
  %tmp = alloca [8 x i64], align 8
  call void @bare(ptr sret([8 x i64]) align 8 %tmp, i32 %x), !dbg !153
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 8 %tmp, i64 64, i1 false), !dbg !154
  ret void
}

; The callee cannot throw and always returns: the copy goes.
; IR-LABEL: @swift_inout_callee_raised(
; IR-NOT:     llvm.memcpy
define void @swift_inout_callee_raised(ptr noalias nocapture dereferenceable(64) align 8 %out, i32 %x) !dbg !155 {
  %tmp = alloca [8 x i64], align 8
  call void @no_throw(ptr sret([8 x i64]) align 8 %tmp, i32 %x), !dbg !156
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 8 %tmp, i64 64, i1 false), !dbg !157
  ret void
}

; The destination is not a parameter: only the callee can change this.
; IR-LABEL: @swift_loaded_dest(
; IR:         call void @llvm.memcpy
define void @swift_loaded_dest(ptr %pp, i32 %x) !dbg !160 {
  %out = load ptr, ptr %pp, align 8
  %tmp = alloca [8 x i64], align 8
  call void @bare(ptr sret([8 x i64]) align 8 %tmp, i32 %x), !dbg !161
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 8 %tmp, i64 64, i1 false), !dbg !162
  ret void
}

; Another call may throw and not return: only the parameter's attributes help.
; IR-LABEL: @swift_inout_between(
; IR:         call void @llvm.memcpy
define void @swift_inout_between(ptr noalias nocapture dereferenceable(64) align 8 %out, i32 %x) !dbg !170 {
  %tmp = alloca [8 x i64], align 8
  call void @bare(ptr sret([8 x i64]) align 8 %tmp, i32 %x), !dbg !171
  call void @other()
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 8 %tmp, i64 64, i1 false), !dbg !172
  ret void
}

; IR-LABEL: @swift_inout_between_raised(
; IR-NOT:     llvm.memcpy
define void @swift_inout_between_raised(ptr noalias nocapture writable dead_on_unwind dereferenceable(64) align 8 %out, i32 %x) !dbg !173 {
  %tmp = alloca [8 x i64], align 8
  call void @bare(ptr sret([8 x i64]) align 8 %tmp, i32 %x), !dbg !174
  call void @other()
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 8 %tmp, i64 64, i1 false), !dbg !175
  ret void
}

; Another call may free the parameter first: only the callee can change this.
; IR-LABEL: @swift_inout_freed(
; IR:         call void @llvm.memcpy
define void @swift_inout_freed(ptr noalias nocapture dereferenceable(64) align 8 %out, i32 %x) !dbg !176 {
  %tmp = alloca [8 x i64], align 8
  call void @other()
  call void @bare(ptr sret([8 x i64]) align 8 %tmp, i32 %x), !dbg !177
  call void @llvm.memcpy.p0.p0.i64(ptr align 8 %out, ptr align 8 %tmp, i64 64, i1 false), !dbg !178
  ret void
}

; C has no source attribute for the alignment of the destination.

; A library function: no source change makes its definition visible.
; IR-LABEL: @silent_libfunc(
; IR:         load double
define void @silent_libfunc(ptr noalias nocapture writable dereferenceable(8) align 8 %out, ptr %str, ptr %fmt) !dbg !130 {
  %tmp = alloca double, align 8
  %r = call i32 (ptr, ptr, ...) @sscanf(ptr %str, ptr %fmt, ptr %tmp), !dbg !131
  %v = load double, ptr %tmp, align 8
  store double %v, ptr %out, align 8, !dbg !132
  ret void
}

!llvm.dbg.cu = !{!0, !200, !201, !202, !203}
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
!200 = distinct !DICompileUnit(language: DW_LANG_C_plus_plus_14, file: !1, producer: "test", isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!201 = distinct !DICompileUnit(language: DW_LANG_Rust, file: !1, producer: "test", isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!202 = distinct !DICompileUnit(language: DW_LANG_Swift, file: !1, producer: "test", isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!203 = distinct !DICompileUnit(language: DW_LANG_Fortran95, file: !1, producer: "test", isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!80 = distinct !DISubprogram(name: "cxx_unwind", scope: !1, file: !1, line: 80, type: !5, spFlags: DISPFlagDefinition, unit: !200)
!81 = !DILocation(line: 81, column: 3, scope: !80)
!82 = !DILocation(line: 82, column: 8, scope: !80)
!90 = distinct !DISubprogram(name: "rust_deref", scope: !1, file: !1, line: 90, type: !5, spFlags: DISPFlagDefinition, unit: !201)
!91 = !DILocation(line: 91, column: 3, scope: !90)
!92 = !DILocation(line: 92, column: 8, scope: !90)
!100 = distinct !DISubprogram(name: "rust_align", scope: !1, file: !1, line: 100, type: !5, spFlags: DISPFlagDefinition, unit: !201)
!101 = !DILocation(line: 101, column: 3, scope: !100)
!102 = !DILocation(line: 102, column: 8, scope: !100)
!110 = distinct !DISubprogram(name: "swift_captured", scope: !1, file: !1, line: 110, type: !5, spFlags: DISPFlagDefinition, unit: !202)
!111 = !DILocation(line: 111, column: 3, scope: !110)
!112 = !DILocation(line: 112, column: 8, scope: !110)
!120 = distinct !DISubprogram(name: "other_unwind", scope: !1, file: !1, line: 120, type: !5, spFlags: DISPFlagDefinition, unit: !203)
!121 = !DILocation(line: 121, column: 3, scope: !120)
!122 = !DILocation(line: 122, column: 8, scope: !120)
!130 = distinct !DISubprogram(name: "silent_libfunc", scope: !1, file: !1, line: 130, type: !5, spFlags: DISPFlagDefinition, unit: !0)
!140 = distinct !DISubprogram(name: "swift_inout", scope: !1, file: !1, line: 140, type: !5, spFlags: DISPFlagDefinition, unit: !202)
!141 = !DILocalVariable(name: "out", arg: 1, scope: !140, file: !1, line: 140, type: !8)
!142 = !DILocation(line: 140, column: 1, scope: !140)
!143 = !DILocation(line: 141, column: 3, scope: !140)
!144 = !DILocation(line: 142, column: 8, scope: !140)
!145 = distinct !DISubprogram(name: "swift_inout_dest_raised", scope: !1, file: !1, line: 145, type: !5, spFlags: DISPFlagDefinition, unit: !202)
!146 = !DILocation(line: 146, column: 3, scope: !145)
!147 = !DILocation(line: 147, column: 8, scope: !145)
!150 = distinct !DISubprogram(name: "swift_inout_writable_only", scope: !1, file: !1, line: 150, type: !5, spFlags: DISPFlagDefinition, unit: !202)
!151 = !DILocalVariable(name: "out", arg: 1, scope: !150, file: !1, line: 150, type: !8)
!152 = !DILocation(line: 150, column: 1, scope: !150)
!153 = !DILocation(line: 151, column: 3, scope: !150)
!154 = !DILocation(line: 152, column: 8, scope: !150)
!155 = distinct !DISubprogram(name: "swift_inout_callee_raised", scope: !1, file: !1, line: 155, type: !5, spFlags: DISPFlagDefinition, unit: !202)
!156 = !DILocation(line: 156, column: 3, scope: !155)
!157 = !DILocation(line: 157, column: 8, scope: !155)
!160 = distinct !DISubprogram(name: "swift_loaded_dest", scope: !1, file: !1, line: 160, type: !5, spFlags: DISPFlagDefinition, unit: !202)
!161 = !DILocation(line: 161, column: 3, scope: !160)
!162 = !DILocation(line: 162, column: 8, scope: !160)
!170 = distinct !DISubprogram(name: "swift_inout_between", scope: !1, file: !1, line: 170, type: !5, spFlags: DISPFlagDefinition, unit: !202)
!171 = !DILocation(line: 171, column: 3, scope: !170)
!172 = !DILocation(line: 172, column: 8, scope: !170)
!173 = distinct !DISubprogram(name: "swift_inout_between_raised", scope: !1, file: !1, line: 173, type: !5, spFlags: DISPFlagDefinition, unit: !202)
!174 = !DILocation(line: 174, column: 3, scope: !173)
!175 = !DILocation(line: 175, column: 8, scope: !173)
!176 = distinct !DISubprogram(name: "swift_inout_freed", scope: !1, file: !1, line: 176, type: !5, spFlags: DISPFlagDefinition, unit: !202)
!177 = !DILocation(line: 177, column: 3, scope: !176)
!178 = !DILocation(line: 178, column: 8, scope: !176)
!131 = !DILocation(line: 131, column: 3, scope: !130)
!132 = !DILocation(line: 132, column: 8, scope: !130)
!190 = distinct !DISubprogram(name: "caller", scope: !1, file: !1, line: 140, type: !5, spFlags: DISPFlagDefinition, unit: !0)
!191 = distinct !DISubprogram(name: "helper<int>", scope: !1, file: !1, line: 10, type: !5, spFlags: DISPFlagDefinition, unit: !0)
!193 = !DILocation(line: 141, column: 5, scope: !190)
!194 = !DILocation(line: 11, column: 3, scope: !191, inlinedAt: !193)
!195 = !DILocation(line: 12, column: 8, scope: !191, inlinedAt: !193)
!900 = distinct !DISubprogram(name: "swift_defined_callee", scope: !1, file: !1, line: 900, type: !5, spFlags: DISPFlagDefinition, unit: !202)
!901 = !DILocation(line: 901, column: 3, scope: !900)
!902 = !DILocation(line: 902, column: 8, scope: !900)
