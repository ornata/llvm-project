; RUN: opt -passes=sroa -pass-remarks-missed='^sroa$' -disable-output %s 2>&1 | FileCheck %s --check-prefix=REMARK --implicit-check-not=remark
; RUN: opt -passes=sroa -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes=sroa -S %s | FileCheck %s --check-prefix=IR
; RUN: opt -passes=sroa -pass-remarks-missed='^sroa$' -S %s 2>/dev/null | FileCheck %s --check-prefix=IR

; REMARK: remark: t.c:4:7: 'x' not promoted to a register: 'ext' may keep or write through its address (Arg=1); pass the address of a copy
; REMARK: remark: t.c:14:7: 'x' not promoted to a register: 'ext_readonly' may keep its address (Arg=1); pass the address of a copy
; REMARK: remark: t.c:24:7: 'x' not promoted to a register: 'ext_nocapture' may write through its address (Arg=2); pass the address of a copy
; REMARK: remark: t.c:20:3: 'y' not promoted to a register: 'ext' may keep or write through its address (Arg=1); pass the address of a copy (inlined from 'helper')
; REMARK: remark: t.c:54:7: 'x' not promoted to a register: 'ext_half_lever' may write through its address (Arg=1); pass the address of a copy
; REMARK: remark: t.c:134:7: 'z' not promoted to a register: 'ext' may keep or write through its address (Arg=1); pass the address of a copy
; REMARK: remark: t.c:144:7: 'c' not promoted to a register: 'ext_const_param' may keep or write through its address (Arg=1); pass the address of a copy


; YAML-LABEL: Name: AddressPassedToCall
; YAML-NEXT:  DebugLoc: { File: t.c, Line: 4, Column: 7 }
; YAML-NEXT:  Function: call_declared
; YAML:       - Variable: x
; YAML:       - Callee: ext
; YAML:       - ArgNo: '1'
; YAML:       - CallLoc: 't.c:5:3'
; YAML-NEXT:      DebugLoc: { File: t.c, Line: 5, Column: 3 }
; YAML:       - NeedsCapturesNone: ''
; YAML:       - NeedsReadonly: ''
; YAML-LABEL: Name: AddressPassedToCall
; YAML-NEXT:  DebugLoc: { File: t.c, Line: 14, Column: 7 }
; YAML-NEXT:  Function: call_readonly
; YAML:       - NeedsCapturesNone: ''
; YAML-NOT:   NeedsReadonly
; YAML-LABEL: Name: AddressPassedToCall
; YAML-NEXT:  DebugLoc: { File: t.c, Line: 24, Column: 7 }
; YAML-NEXT:  Function: call_nocapture
; YAML:       - ArgNo: '2'
; YAML:       - NeedsReadonly: ''
; YAML-NOT:   NeedsCapturesNone
; YAML-LABEL: Name: AddressPassedToCall
; YAML-NEXT:  DebugLoc: { File: t.c, Line: 20, Column: 3 }
; YAML-NEXT:  Function: call_inlined
; YAML:       - Variable: y
; YAML:       - Inlined: helper
; YAML:       - InlinedLoc: 't.c:7:5'





declare void @ext(ptr)
declare void @ext_readonly(ptr readonly)
declare void @ext_nocapture(ptr, ptr captures(none))
declare void @ext_lever(ptr captures(none) readonly)
declare void @ext_half_lever(ptr captures(none))
declare void @ext_clang_lever(ptr captures(address) readonly)
declare void @ext_varargs(ptr, ...)
declare i64 @llvm.objectsize.i64.p0(ptr, i1, i1, i1)
declare !dbg !200 void @ext_const_param(ptr)
declare !dbg !210 void @ext_mutable_param(ptr)

define i32 @defined_callee(ptr %p) {
  %v = load i32, ptr %p
  ret i32 %v
}

; The callee may keep the pointer and write through it.
define i32 @call_declared() !dbg !10 {
; IR-LABEL: @call_declared(
; IR:         load i32
entry:
  %x = alloca i32, align 4
    #dbg_declare(ptr %x, !16, !DIExpression(), !17)
  store i32 5, ptr %x, align 4, !dbg !17
  call void @ext(ptr %x), !dbg !18
  %v = load i32, ptr %x, align 4, !dbg !19
  ret i32 %v, !dbg !19
}

define i32 @call_readonly() !dbg !20 {
entry:
  %x = alloca i32, align 4
    #dbg_declare(ptr %x, !26, !DIExpression(), !27)
  store i32 5, ptr %x, align 4, !dbg !27
  call void @ext_readonly(ptr %x), !dbg !28
  %v = load i32, ptr %x, align 4, !dbg !29
  ret i32 %v, !dbg !29
}

define i32 @call_nocapture(ptr %q) !dbg !30 {
entry:
  %x = alloca i32, align 4
    #dbg_declare(ptr %x, !36, !DIExpression(), !37)
  store i32 5, ptr %x, align 4, !dbg !37
  call void @ext_nocapture(ptr %q, ptr %x), !dbg !38
  %v = load i32, ptr %x, align 4, !dbg !39
  ret i32 %v, !dbg !39
}

; The variable is declared in code inlined from helper.
define i32 @call_inlined() !dbg !40 {
entry:
  %y = alloca i32, align 4
    #dbg_declare(ptr %y, !46, !DIExpression(), !47)
  store i32 5, ptr %y, align 4, !dbg !47
  call void @ext(ptr %y), !dbg !48
  %v = load i32, ptr %y, align 4, !dbg !49
  ret i32 %v, !dbg !49
}

; With both attributes the stored value is used: the load is gone.
define i32 @lever() !dbg !50 {
; IR-LABEL: @lever(
; IR-NOT:     load
; IR:         ret i32 5
entry:
  %x = alloca i32, align 4
    #dbg_declare(ptr %x, !56, !DIExpression(), !57)
  store i32 5, ptr %x, align 4, !dbg !57
  call void @ext_lever(ptr %x), !dbg !58
  %v = load i32, ptr %x, align 4, !dbg !59
  ret i32 %v, !dbg !59
}

; The attribute that clang's noescape gives is enough.
define i32 @lever_clang() !dbg !60 {
; IR-LABEL: @lever_clang(
; IR-NOT:     load
; IR:         ret i32 5
entry:
  %x = alloca i32, align 4
    #dbg_declare(ptr %x, !66, !DIExpression(), !67)
  store i32 5, ptr %x, align 4, !dbg !67
  call void @ext_clang_lever(ptr %x), !dbg !68
  %v = load i32, ptr %x, align 4, !dbg !69
  ret i32 %v, !dbg !69
}

; One step short of the lever: the callee may still write.
define i32 @half_lever() !dbg !70 {
; IR-LABEL: @half_lever(
; IR:         load i32
entry:
  %x = alloca i32, align 4
    #dbg_declare(ptr %x, !76, !DIExpression(), !77)
  store i32 5, ptr %x, align 4, !dbg !77
  call void @ext_half_lever(ptr %x), !dbg !78
  %v = load i32, ptr %x, align 4, !dbg !79
  ret i32 %v, !dbg !79
}

; Silent: a defined callee.
define i32 @silent_defined() !dbg !80 {
entry:
  %x = alloca i32, align 4
    #dbg_declare(ptr %x, !86, !DIExpression(), !87)
  store i32 5, ptr %x, align 4, !dbg !87
  %r = call i32 @defined_callee(ptr %x), !dbg !88
  %v = load i32, ptr %x, align 4, !dbg !89
  %s = add i32 %v, %r
  ret i32 %s, !dbg !89
}

; Silent: a variadic argument cannot carry attributes.
define i32 @silent_varargs() !dbg !90 {
entry:
  %x = alloca i32, align 4
    #dbg_declare(ptr %x, !96, !DIExpression(), !97)
  store i32 5, ptr %x, align 4, !dbg !97
  call void (ptr, ...) @ext_varargs(ptr null, ptr %x), !dbg !98
  %v = load i32, ptr %x, align 4, !dbg !99
  ret i32 %v, !dbg !99
}

; Silent: nothing is read after the call, so the callee likely sets it.
define i32 @silent_output_parameter() !dbg !100 {
entry:
  %x = alloca i32, align 4
    #dbg_declare(ptr %x, !106, !DIExpression(), !107)
  call void @ext(ptr %x), !dbg !108
  %v = load i32, ptr %x, align 4, !dbg !109
  ret i32 %v, !dbg !109
}

; Silent: nothing is stored before the call.
define void @silent_no_load() !dbg !110 {
entry:
  %x = alloca i32, align 4
    #dbg_declare(ptr %x, !116, !DIExpression(), !117)
  store i32 5, ptr %x, align 4, !dbg !117
  call void @ext(ptr %x), !dbg !118
  ret void, !dbg !118
}

; Silent: a second call also needs the lever.
define i32 @silent_two_calls() !dbg !120 {
entry:
  %x = alloca i32, align 4
    #dbg_declare(ptr %x, !126, !DIExpression(), !127)
  store i32 5, ptr %x, align 4, !dbg !127
  call void @ext(ptr %x), !dbg !128
  call void @ext_readonly(ptr %x), !dbg !128
  %v = load i32, ptr %x, align 4, !dbg !129
  ret i32 %v, !dbg !129
}

; Silent: the pointer is also stored to memory.
define i32 @silent_stored_address(ptr %p) !dbg !130 {
entry:
  %x = alloca i32, align 4
    #dbg_declare(ptr %x, !136, !DIExpression(), !137)
  store i32 5, ptr %x, align 4, !dbg !137
  store ptr %x, ptr %p, align 8, !dbg !138
  call void @ext(ptr %x), !dbg !138
  %v = load i32, ptr %x, align 4, !dbg !139
  ret i32 %v, !dbg !139
}

; The variable is named by a value record that says it is what the alloca
; points to, as Swift emits.
define i32 @call_value_record() !dbg !150 {
entry:
  %x = alloca i32, align 4
    #dbg_value(ptr %x, !156, !DIExpression(DW_OP_deref), !157)
  store i32 5, ptr %x, align 4, !dbg !157
  call void @ext(ptr %x), !dbg !158
  %v = load i32, ptr %x, align 4, !dbg !159
  ret i32 %v, !dbg !159
}

; The parameter is a pointer to const, so the callee likely only reads it.
define i32 @call_const_param() !dbg !160 {
entry:
  %x = alloca i32, align 4
    #dbg_declare(ptr %x, !166, !DIExpression(), !167)
  store i32 5, ptr %x, align 4, !dbg !167
  call void @ext_const_param(ptr %x), !dbg !168
  %v = load i32, ptr %x, align 4, !dbg !169
  ret i32 %v, !dbg !169
}

; Silent: the parameter is a pointer to non-const, which the callee likely sets.
define i32 @silent_mutable_param() !dbg !170 {
entry:
  %x = alloca i32, align 4
    #dbg_declare(ptr %x, !176, !DIExpression(), !177)
  store i32 5, ptr %x, align 4, !dbg !177
  call void @ext_mutable_param(ptr %x), !dbg !178
  %v = load i32, ptr %x, align 4, !dbg !179
  ret i32 %v, !dbg !179
}

; Passing a copy, as the remark says, lets SROA use the stored value.
define i32 @copy_lever() !dbg !180 {
; IR-LABEL: @copy_lever(
; IR-NOT:     load i32, ptr %x
; IR:         ret i32 5
entry:
  %x = alloca i32, align 4
  %copy = alloca i32, align 4
    #dbg_declare(ptr %x, !186, !DIExpression(), !187)
  store i32 5, ptr %x, align 4, !dbg !187
  %value = load i32, ptr %x, align 4, !dbg !188
  store i32 %value, ptr %copy, align 4, !dbg !188
  call void @ext(ptr %copy), !dbg !188
  %v = load i32, ptr %x, align 4, !dbg !189
  ret i32 %v, !dbg !189
}

; Silent: `T tmp = x` does not copy an array.
define i32 @silent_array() !dbg !220 {
entry:
  %a = alloca [1 x i32], align 4
    #dbg_declare(ptr %a, !226, !DIExpression(), !227)
  store i32 5, ptr %a, align 4, !dbg !227
  call void @ext_const_param(ptr %a), !dbg !228
  %v = load i32, ptr %a, align 4, !dbg !229
  ret i32 %v, !dbg !229
}

; Silent: copying a class with a non-trivial copy is not what the remark means.
define i32 @silent_non_trivial_class() !dbg !230 {
entry:
  %o = alloca i32, align 4
    #dbg_declare(ptr %o, !236, !DIExpression(), !237)
  store i32 5, ptr %o, align 4, !dbg !237
  call void @ext_const_param(ptr %o), !dbg !238
  %v = load i32, ptr %o, align 4, !dbg !239
  ret i32 %v, !dbg !239
}

; Silent: no source variable.
define i32 @silent_no_variable() {
entry:
  %x = alloca i32, align 4
  store i32 5, ptr %x, align 4
  call void @ext(ptr %x)
  %v = load i32, ptr %x, align 4
  ret i32 %v
}

; Silent: an intrinsic call has no parameter to annotate.
define i64 @silent_intrinsic() !dbg !140 {
entry:
  %x = alloca i32, align 4
    #dbg_declare(ptr %x, !146, !DIExpression(), !147)
  store i32 5, ptr %x, align 4, !dbg !147
  %s = call i64 @llvm.objectsize.i64.p0(ptr %x, i1 false, i1 true, i1 false), !dbg !148
  %v = load i32, ptr %x, align 4, !dbg !149
  %e = zext i32 %v to i64
  %r = add i64 %e, %s
  ret i64 %r, !dbg !149
}

!llvm.dbg.cu = !{!0}
!llvm.module.flags = !{!3}
!0 = distinct !DICompileUnit(language: DW_LANG_C11, file: !1, producer: "clang", isOptimized: false, runtimeVersion: 0, emissionKind: FullDebug)
!1 = !DIFile(filename: "t.c", directory: "/tmp")
!3 = !{i32 2, !"Debug Info Version", i32 3}
!5 = !DIBasicType(name: "int", size: 32, encoding: DW_ATE_signed)
!6 = !DISubroutineType(types: !7)
!7 = !{!5}
!10 = distinct !DISubprogram(name: "call_declared", scope: !1, file: !1, line: 3, type: !6, spFlags: DISPFlagDefinition, unit: !0)
!16 = !DILocalVariable(name: "x", scope: !10, file: !1, line: 4, type: !5)
!17 = !DILocation(line: 4, column: 7, scope: !10)
!18 = !DILocation(line: 5, column: 3, scope: !10)
!19 = !DILocation(line: 6, column: 10, scope: !10)
!20 = distinct !DISubprogram(name: "call_readonly", scope: !1, file: !1, line: 13, type: !6, spFlags: DISPFlagDefinition, unit: !0)
!26 = !DILocalVariable(name: "x", scope: !20, file: !1, line: 14, type: !5)
!27 = !DILocation(line: 14, column: 7, scope: !20)
!28 = !DILocation(line: 15, column: 3, scope: !20)
!29 = !DILocation(line: 16, column: 10, scope: !20)
!30 = distinct !DISubprogram(name: "call_nocapture", scope: !1, file: !1, line: 23, type: !6, spFlags: DISPFlagDefinition, unit: !0)
!36 = !DILocalVariable(name: "x", scope: !30, file: !1, line: 24, type: !5)
!37 = !DILocation(line: 24, column: 7, scope: !30)
!38 = !DILocation(line: 25, column: 3, scope: !30)
!39 = !DILocation(line: 26, column: 10, scope: !30)
!40 = distinct !DISubprogram(name: "call_inlined", scope: !1, file: !1, line: 19, type: !6, spFlags: DISPFlagDefinition, unit: !0)
!41 = distinct !DISubprogram(name: "helper<int>", scope: !1, file: !1, line: 6, type: !6, spFlags: DISPFlagDefinition, unit: !0)
!42 = !DILocation(line: 20, column: 3, scope: !40)
!46 = !DILocalVariable(name: "y", scope: !41, file: !1, line: 7, type: !5)
!47 = !DILocation(line: 7, column: 5, scope: !41, inlinedAt: !42)
!48 = !DILocation(line: 8, column: 5, scope: !41, inlinedAt: !42)
!49 = !DILocation(line: 9, column: 5, scope: !41, inlinedAt: !42)
!50 = distinct !DISubprogram(name: "lever", scope: !1, file: !1, line: 33, type: !6, spFlags: DISPFlagDefinition, unit: !0)
!56 = !DILocalVariable(name: "x", scope: !50, file: !1, line: 34, type: !5)
!57 = !DILocation(line: 34, column: 7, scope: !50)
!58 = !DILocation(line: 35, column: 3, scope: !50)
!59 = !DILocation(line: 36, column: 10, scope: !50)
!60 = distinct !DISubprogram(name: "lever_clang", scope: !1, file: !1, line: 43, type: !6, spFlags: DISPFlagDefinition, unit: !0)
!66 = !DILocalVariable(name: "x", scope: !60, file: !1, line: 44, type: !5)
!67 = !DILocation(line: 44, column: 7, scope: !60)
!68 = !DILocation(line: 45, column: 3, scope: !60)
!69 = !DILocation(line: 46, column: 10, scope: !60)
!70 = distinct !DISubprogram(name: "half_lever", scope: !1, file: !1, line: 53, type: !6, spFlags: DISPFlagDefinition, unit: !0)
!76 = !DILocalVariable(name: "x", scope: !70, file: !1, line: 54, type: !5)
!77 = !DILocation(line: 54, column: 7, scope: !70)
!78 = !DILocation(line: 55, column: 3, scope: !70)
!79 = !DILocation(line: 56, column: 10, scope: !70)
!80 = distinct !DISubprogram(name: "silent_defined", scope: !1, file: !1, line: 63, type: !6, spFlags: DISPFlagDefinition, unit: !0)
!86 = !DILocalVariable(name: "x", scope: !80, file: !1, line: 64, type: !5)
!87 = !DILocation(line: 64, column: 7, scope: !80)
!88 = !DILocation(line: 65, column: 3, scope: !80)
!89 = !DILocation(line: 66, column: 10, scope: !80)
!90 = distinct !DISubprogram(name: "silent_varargs", scope: !1, file: !1, line: 73, type: !6, spFlags: DISPFlagDefinition, unit: !0)
!96 = !DILocalVariable(name: "x", scope: !90, file: !1, line: 74, type: !5)
!97 = !DILocation(line: 74, column: 7, scope: !90)
!98 = !DILocation(line: 75, column: 3, scope: !90)
!99 = !DILocation(line: 76, column: 10, scope: !90)
!100 = distinct !DISubprogram(name: "silent_output_parameter", scope: !1, file: !1, line: 83, type: !6, spFlags: DISPFlagDefinition, unit: !0)
!106 = !DILocalVariable(name: "x", scope: !100, file: !1, line: 84, type: !5)
!107 = !DILocation(line: 84, column: 7, scope: !100)
!108 = !DILocation(line: 85, column: 3, scope: !100)
!109 = !DILocation(line: 86, column: 10, scope: !100)
!110 = distinct !DISubprogram(name: "silent_no_load", scope: !1, file: !1, line: 93, type: !6, spFlags: DISPFlagDefinition, unit: !0)
!116 = !DILocalVariable(name: "x", scope: !110, file: !1, line: 94, type: !5)
!117 = !DILocation(line: 94, column: 7, scope: !110)
!118 = !DILocation(line: 95, column: 3, scope: !110)
!120 = distinct !DISubprogram(name: "silent_two_calls", scope: !1, file: !1, line: 103, type: !6, spFlags: DISPFlagDefinition, unit: !0)
!126 = !DILocalVariable(name: "x", scope: !120, file: !1, line: 104, type: !5)
!127 = !DILocation(line: 104, column: 7, scope: !120)
!128 = !DILocation(line: 105, column: 3, scope: !120)
!129 = !DILocation(line: 106, column: 10, scope: !120)
!130 = distinct !DISubprogram(name: "silent_stored_address", scope: !1, file: !1, line: 113, type: !6, spFlags: DISPFlagDefinition, unit: !0)
!136 = !DILocalVariable(name: "x", scope: !130, file: !1, line: 114, type: !5)
!137 = !DILocation(line: 114, column: 7, scope: !130)
!138 = !DILocation(line: 115, column: 3, scope: !130)
!139 = !DILocation(line: 116, column: 10, scope: !130)
!140 = distinct !DISubprogram(name: "silent_intrinsic", scope: !1, file: !1, line: 123, type: !6, spFlags: DISPFlagDefinition, unit: !0)
!146 = !DILocalVariable(name: "x", scope: !140, file: !1, line: 124, type: !5)
!147 = !DILocation(line: 124, column: 7, scope: !140)
!148 = !DILocation(line: 125, column: 3, scope: !140)
!149 = !DILocation(line: 126, column: 10, scope: !140)
!150 = distinct !DISubprogram(name: "call_value_record", scope: !1, file: !1, line: 133, type: !6, spFlags: DISPFlagDefinition, unit: !0)
!156 = !DILocalVariable(name: "z", scope: !150, file: !1, line: 134, type: !5)
!157 = !DILocation(line: 134, column: 7, scope: !150)
!158 = !DILocation(line: 135, column: 3, scope: !150)
!159 = !DILocation(line: 136, column: 10, scope: !150)
!160 = distinct !DISubprogram(name: "call_const_param", scope: !1, file: !1, line: 143, type: !6, spFlags: DISPFlagDefinition, unit: !0)
!166 = !DILocalVariable(name: "c", scope: !160, file: !1, line: 144, type: !5)
!167 = !DILocation(line: 144, column: 7, scope: !160)
!168 = !DILocation(line: 145, column: 3, scope: !160)
!169 = !DILocation(line: 146, column: 10, scope: !160)
!170 = distinct !DISubprogram(name: "silent_mutable_param", scope: !1, file: !1, line: 153, type: !6, spFlags: DISPFlagDefinition, unit: !0)
!176 = !DILocalVariable(name: "m", scope: !170, file: !1, line: 154, type: !5)
!177 = !DILocation(line: 154, column: 7, scope: !170)
!178 = !DILocation(line: 155, column: 3, scope: !170)
!179 = !DILocation(line: 156, column: 10, scope: !170)
!180 = distinct !DISubprogram(name: "copy_lever", scope: !1, file: !1, line: 163, type: !6, spFlags: DISPFlagDefinition, unit: !0)
!186 = !DILocalVariable(name: "x", scope: !180, file: !1, line: 164, type: !5)
!187 = !DILocation(line: 164, column: 7, scope: !180)
!188 = !DILocation(line: 165, column: 3, scope: !180)
!189 = !DILocation(line: 166, column: 10, scope: !180)
!200 = !DISubprogram(name: "ext_const_param", scope: !1, file: !1, line: 1, type: !201, spFlags: 0)
!201 = !DISubroutineType(types: !202)
!202 = !{null, !203}
!203 = !DIDerivedType(tag: DW_TAG_pointer_type, baseType: !204, size: 64)
!204 = !DIDerivedType(tag: DW_TAG_const_type, baseType: !5)
!210 = !DISubprogram(name: "ext_mutable_param", scope: !1, file: !1, line: 2, type: !211, spFlags: 0)
!211 = !DISubroutineType(types: !212)
!212 = !{null, !213}
!213 = !DIDerivedType(tag: DW_TAG_pointer_type, baseType: !5, size: 64)
!220 = distinct !DISubprogram(name: "silent_array", scope: !1, file: !1, line: 173, type: !6, spFlags: DISPFlagDefinition, unit: !0)
!221 = !DICompositeType(tag: DW_TAG_array_type, baseType: !5, size: 32, elements: !222)
!222 = !{!223}
!223 = !DISubrange(count: 1)
!226 = !DILocalVariable(name: "a", scope: !220, file: !1, line: 174, type: !221)
!227 = !DILocation(line: 174, column: 7, scope: !220)
!228 = !DILocation(line: 175, column: 3, scope: !220)
!229 = !DILocation(line: 176, column: 10, scope: !220)
!230 = distinct !DISubprogram(name: "silent_non_trivial_class", scope: !1, file: !1, line: 183, type: !6, spFlags: DISPFlagDefinition, unit: !0)
!231 = !DICompositeType(tag: DW_TAG_class_type, name: "Owner", file: !1, line: 180, size: 32, flags: DIFlagNonTrivial, elements: !232)
!232 = !{}
!236 = !DILocalVariable(name: "o", scope: !230, file: !1, line: 184, type: !231)
!237 = !DILocation(line: 184, column: 7, scope: !230)
!238 = !DILocation(line: 185, column: 3, scope: !230)
!239 = !DILocation(line: 186, column: 10, scope: !230)
