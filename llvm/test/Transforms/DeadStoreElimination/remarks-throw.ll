; RUN: opt -passes=dse -pass-remarks-missed='^dse$' -disable-output %s 2>&1 | FileCheck %s --check-prefix=REMARK --implicit-check-not=remark
; RUN: opt -passes=dse -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes=dse -S %s | FileCheck %s --check-prefix=IR
; RUN: opt -passes=dse -pass-remarks-missed='^dse$' -S %s 2>/dev/null | FileCheck %s --check-prefix=IR

; DSE keeps a write that a later write overwrites when a call in between may
; throw, since code that catches the exception sees the write. It reports a
; call to a function that is only declared and is not a library function, and
; only when the call is the last obstacle: it does not also read the write.

; REMARK: remark: throw.c:10:6: write through 'p' not removed: call to 'may_throw' may throw; mark the function __attribute__((nothrow))
; REMARK: remark: throw.c:16:5: write to 'g' not removed: call to 'may_throw_argmem' may throw; mark the function __attribute__((nothrow))

; YAML-LABEL: --- !Missed
; YAML-NEXT:  Pass: dse
; YAML-NEXT:  Name: WriteVisibleOnThrow
; YAML-NEXT:  DebugLoc: { File: throw.c, Line: 10, Column: 6 }
; YAML-NEXT:  Function: arg_throws
; YAML-NEXT:  Args:
; YAML:       - Variable: p
; YAML:       - Callee: may_throw
; YAML:       - OverwriteLoc: 'throw.c:12:6'
; YAML-NEXT:    DebugLoc: { File: throw.c, Line: 12, Column: 6 }
; YAML:       - CallLoc: 'throw.c:11:3'
; YAML-NEXT:    DebugLoc: { File: throw.c, Line: 11, Column: 3 }
; YAML-LABEL: --- !Missed
; YAML-NEXT:  Pass: dse
; YAML-NEXT:  Name: WriteVisibleOnThrow
; YAML-NEXT:  DebugLoc: { File: throw.c, Line: 16, Column: 5 }
; YAML-NEXT:  Function: global_throws
; YAML:       - Variable: g

; IR-LABEL: define void @arg_throws(
; IR:         store i32 1, ptr %p
; IR:         call void @may_throw(
; IR:         store i32 2, ptr %p
; IR-LABEL: define void @global_throws(
; IR:         store i32 1, ptr @g
; IR:         call void @may_throw_argmem(
; IR:         store i32 2, ptr @g
; With `nothrow` on the callee, the call is not an obstacle and the first write
; goes.
; IR-LABEL: define void @arg_nothrow(
; IR-NOT:     store i32 1
; IR:         call void @nothrow(
; IR:         store i32 2, ptr %p
; Silent: a local variable is not visible to code that catches the exception;
; the call that may throw also reads the write, which `nothrow` would not fix;
; the call is through a pointer, to a function defined here or to a library
; function; nothing overwrites the write in arg_throws_then_nothing; the call is
; an invoke, which `nounwind` would turn into a call that the replay cannot
; stand in for; the call has no source line, as if the compiler had inserted it.
; IR-LABEL: define void @local_throws(
; IR-NOT:     store i32 1
; IR-LABEL: define void @passed_throws(
; IR:         store i32 1, ptr %p
; IR-LABEL: define void @indirect_throws(
; IR:         store i32 1, ptr %p
; IR-LABEL: define void @defined_callee(
; IR:         store i32 1, ptr %p
; IR-LABEL: define void @library_throws(
; IR:         store i32 1, ptr %p
; IR-LABEL: define void @reader_and_thrower(
; IR:         store i32 1, ptr %p
; IR-LABEL: define void @arg_throws_then_nothing(
; IR:         store i32 1, ptr %p
; IR-LABEL: define void @invoke_throws(
; IR:         store i32 1, ptr %p
; IR-LABEL: define void @generated_throws(
; IR:         store i32 1, ptr %p


@g = global i32 0, align 4, !dbg !0
@.str = private unnamed_addr constant [2 x i8] c"x\00", align 1, !dbg !5

; Function Attrs: nounwind
define void @arg_throws(ptr noalias noundef %p) #0 !dbg !13 {
entry:
    #dbg_value(ptr %p, !18, !DIExpression(), !19)
  store i32 1, ptr %p, align 4, !dbg !20
  call void @may_throw(), !dbg !21
  store i32 2, ptr %p, align 4, !dbg !22
  ret void, !dbg !23
}

; Function Attrs: memory(readwrite)
declare !dbg !24 void @may_throw() #1

; Function Attrs: nounwind
define void @global_throws() #0 !dbg !27 {
entry:
  store i32 1, ptr @g, align 4, !dbg !28
  call void @may_throw_argmem(), !dbg !29
  store i32 2, ptr @g, align 4, !dbg !30
  ret void, !dbg !31
}

; Function Attrs: memory(argmem: readwrite)
declare !dbg !32 void @may_throw_argmem() #2

; Function Attrs: nounwind
define void @arg_nothrow(ptr noalias noundef %p) #0 !dbg !33 {
entry:
    #dbg_value(ptr %p, !34, !DIExpression(), !35)
  store i32 1, ptr %p, align 4, !dbg !36
  call void @nothrow() #0, !dbg !37
  store i32 2, ptr %p, align 4, !dbg !38
  ret void, !dbg !39
}

; Function Attrs: nounwind
declare !dbg !40 void @nothrow() #3

; Function Attrs: nounwind
define void @local_throws() #0 !dbg !41 {
entry:
  %x = alloca i32, align 4
  call void @llvm.lifetime.start.p0(ptr %x), !dbg !42
    #dbg_declare(ptr %x, !43, !DIExpression(), !44)
  store i32 1, ptr %x, align 4, !dbg !45
  call void @may_throw(), !dbg !46
  store i32 2, ptr %x, align 4, !dbg !47
  call void @nothrow() #0, !dbg !48
  call void @use(ptr noundef %x), !dbg !49
  call void @llvm.lifetime.end.p0(ptr %x), !dbg !50
  ret void, !dbg !50
}

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.lifetime.start.p0(ptr captures(none)) #4

; Function Attrs: memory(readwrite)
declare !dbg !51 void @use(ptr noundef) #1

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.lifetime.end.p0(ptr captures(none)) #4

; Function Attrs: nounwind
define void @passed_throws(ptr noalias noundef %p) #0 !dbg !54 {
entry:
    #dbg_value(ptr %p, !55, !DIExpression(), !56)
  store i32 1, ptr %p, align 4, !dbg !57
  call void @use(ptr noundef %p), !dbg !58
  store i32 2, ptr %p, align 4, !dbg !59
  ret void, !dbg !60
}

; Function Attrs: nounwind
define void @indirect_throws(ptr noalias noundef %p, ptr noundef %f) #0 !dbg !61 {
entry:
    #dbg_value(ptr %p, !65, !DIExpression(), !66)
    #dbg_value(ptr %f, !67, !DIExpression(), !66)
  store i32 1, ptr %p, align 4, !dbg !68
  call void %f(), !dbg !69
  store i32 2, ptr %p, align 4, !dbg !70
  ret void, !dbg !71
}

; Function Attrs: nounwind
define void @maybe_throws() #1 !dbg !72 {
entry:
  %0 = load i32, ptr @g, align 4, !dbg !73
  %tobool = icmp ne i32 %0, 0, !dbg !73
  br i1 %tobool, label %if.then, label %if.end, !dbg !73

if.then:                                          ; preds = %entry
  call void @may_throw(), !dbg !75
  br label %if.end, !dbg !75

if.end:                                           ; preds = %if.then, %entry
  ret void, !dbg !76
}

; Function Attrs: nounwind
define void @defined_callee(ptr noalias noundef %p) #0 !dbg !77 {
entry:
    #dbg_value(ptr %p, !78, !DIExpression(), !79)
  store i32 1, ptr %p, align 4, !dbg !80
  call void @maybe_throws(), !dbg !81
  store i32 2, ptr %p, align 4, !dbg !82
  ret void, !dbg !83
}

; Function Attrs: nounwind
define void @library_throws(ptr noalias noundef %p) #0 !dbg !84 {
entry:
    #dbg_value(ptr %p, !85, !DIExpression(), !86)
  store i32 1, ptr %p, align 4, !dbg !87
  %call = call i32 @puts(ptr noundef @.str), !dbg !88
  store i32 2, ptr %p, align 4, !dbg !89
  ret void, !dbg !90
}

; Function Attrs: memory(readwrite)
declare !dbg !91 i32 @puts(ptr noundef) #1

; Function Attrs: nounwind
define void @reader_and_thrower(ptr noalias noundef %p) #0 !dbg !96 {
entry:
    #dbg_value(ptr %p, !97, !DIExpression(), !98)
  store i32 1, ptr %p, align 4, !dbg !99
  call void @may_throw(), !dbg !100
  %0 = load i32, ptr %p, align 4, !dbg !101
    #dbg_value(i32 %0, !102, !DIExpression(), !98)
  %add = add nsw i32 %0, 1, !dbg !103
  store i32 %add, ptr %p, align 4, !dbg !104
  ret void, !dbg !105
}

; Function Attrs: nounwind
define void @arg_throws_then_nothing(ptr noalias noundef %p) #0 !dbg !106 {
entry:
    #dbg_value(ptr %p, !107, !DIExpression(), !108)
  store i32 1, ptr %p, align 4, !dbg !109
  call void @may_throw(), !dbg !110
  ret void, !dbg !111
}

define void @invoke_throws(ptr noalias noundef %p) personality ptr @__gxx_personality_v0 !dbg !200 {
entry:
    #dbg_value(ptr %p, !201, !DIExpression(), !205)
  store i32 1, ptr %p, align 4, !dbg !202
  invoke void @may_throw()
          to label %cont unwind label %lpad, !dbg !203

cont:
  store i32 2, ptr %p, align 4, !dbg !204
  ret void

lpad:
  %lp = landingpad { ptr, i32 }
          cleanup
  resume { ptr, i32 } %lp
}

define void @generated_throws(ptr noalias noundef %p) !dbg !300 {
entry:
    #dbg_value(ptr %p, !301, !DIExpression(), !302)
  store i32 1, ptr %p, align 4, !dbg !303
  call void @may_throw(), !dbg !302
  store i32 2, ptr %p, align 4, !dbg !304
  ret void
}

declare i32 @__gxx_personality_v0(...)

attributes #0 = { nounwind }
attributes #1 = { memory(readwrite) }
attributes #2 = { memory(argmem: readwrite) }
attributes #3 = { nounwind }
attributes #4 = { nocallback nofree nosync nounwind willreturn memory(argmem: readwrite) }

!llvm.dbg.cu = !{!2}
!llvm.module.flags = !{!12}

!0 = !DIGlobalVariableExpression(var: !1, expr: !DIExpression())
!1 = distinct !DIGlobalVariable(name: "g", scope: !2, file: !3, line: 7, type: !11, isLocal: false, isDefinition: true)
!2 = distinct !DICompileUnit(language: DW_LANG_C11, file: !3, producer: "clang", isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug, globals: !4, splitDebugInlining: false, nameTableKind: Apple, sysroot: "/")
!3 = !DIFile(filename: "throw.c", directory: "/")
!4 = !{!5, !0}
!5 = !DIGlobalVariableExpression(var: !6, expr: !DIExpression())
!6 = distinct !DIGlobalVariable(scope: null, file: !3, line: 61, type: !7, isLocal: true, isDefinition: true)
!7 = !DICompositeType(tag: DW_TAG_array_type, baseType: !8, size: 16, elements: !9)
!8 = !DIBasicType(name: "char", size: 8, encoding: DW_ATE_signed_char)
!9 = !{!10}
!10 = !DISubrange(count: 2)
!11 = !DIBasicType(name: "int", size: 32, encoding: DW_ATE_signed)
!12 = !{i32 2, !"Debug Info Version", i32 3}
!13 = distinct !DISubprogram(name: "arg_throws", scope: !3, file: !3, line: 9, type: !14, scopeLine: 9, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!14 = !DISubroutineType(types: !15)
!15 = !{null, !16}
!16 = !DIDerivedType(tag: DW_TAG_restrict_type, baseType: !17)
!17 = !DIDerivedType(tag: DW_TAG_pointer_type, baseType: !11, size: 64)
!18 = !DILocalVariable(name: "p", arg: 1, scope: !13, file: !3, line: 9, type: !16)
!19 = !DILocation(line: 0, scope: !13)
!20 = !DILocation(line: 10, column: 6, scope: !13)
!21 = !DILocation(line: 11, column: 3, scope: !13)
!22 = !DILocation(line: 12, column: 6, scope: !13)
!23 = !DILocation(line: 13, column: 1, scope: !13)
!24 = !DISubprogram(name: "may_throw", scope: !3, file: !3, line: 1, type: !25, flags: DIFlagPrototyped, spFlags: DISPFlagOptimized)
!25 = !DISubroutineType(types: !26)
!26 = !{null}
!27 = distinct !DISubprogram(name: "global_throws", scope: !3, file: !3, line: 15, type: !25, scopeLine: 15, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!28 = !DILocation(line: 16, column: 5, scope: !27)
!29 = !DILocation(line: 17, column: 3, scope: !27)
!30 = !DILocation(line: 18, column: 5, scope: !27)
!31 = !DILocation(line: 19, column: 1, scope: !27)
!32 = !DISubprogram(name: "may_throw_argmem", scope: !3, file: !3, line: 2, type: !25, flags: DIFlagPrototyped, spFlags: DISPFlagOptimized)
!33 = distinct !DISubprogram(name: "arg_nothrow", scope: !3, file: !3, line: 21, type: !14, scopeLine: 21, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!34 = !DILocalVariable(name: "p", arg: 1, scope: !33, file: !3, line: 21, type: !16)
!35 = !DILocation(line: 0, scope: !33)
!36 = !DILocation(line: 22, column: 6, scope: !33)
!37 = !DILocation(line: 23, column: 3, scope: !33)
!38 = !DILocation(line: 24, column: 6, scope: !33)
!39 = !DILocation(line: 25, column: 1, scope: !33)
!40 = !DISubprogram(name: "nothrow", scope: !3, file: !3, line: 3, type: !25, flags: DIFlagPrototyped, spFlags: DISPFlagOptimized)
!41 = distinct !DISubprogram(name: "local_throws", scope: !3, file: !3, line: 27, type: !25, scopeLine: 27, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!42 = !DILocation(line: 28, column: 3, scope: !41)
!43 = !DILocalVariable(name: "x", scope: !41, file: !3, line: 28, type: !11)
!44 = !DILocation(line: 28, column: 7, scope: !41)
!45 = !DILocation(line: 29, column: 5, scope: !41)
!46 = !DILocation(line: 30, column: 3, scope: !41)
!47 = !DILocation(line: 31, column: 5, scope: !41)
!48 = !DILocation(line: 32, column: 3, scope: !41)
!49 = !DILocation(line: 33, column: 3, scope: !41)
!50 = !DILocation(line: 34, column: 1, scope: !41)
!51 = !DISubprogram(name: "use", scope: !3, file: !3, line: 4, type: !52, flags: DIFlagPrototyped, spFlags: DISPFlagOptimized)
!52 = !DISubroutineType(types: !53)
!53 = !{null, !17}
!54 = distinct !DISubprogram(name: "passed_throws", scope: !3, file: !3, line: 36, type: !14, scopeLine: 36, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!55 = !DILocalVariable(name: "p", arg: 1, scope: !54, file: !3, line: 36, type: !16)
!56 = !DILocation(line: 0, scope: !54)
!57 = !DILocation(line: 37, column: 6, scope: !54)
!58 = !DILocation(line: 38, column: 3, scope: !54)
!59 = !DILocation(line: 39, column: 6, scope: !54)
!60 = !DILocation(line: 40, column: 1, scope: !54)
!61 = distinct !DISubprogram(name: "indirect_throws", scope: !3, file: !3, line: 42, type: !62, scopeLine: 42, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!62 = !DISubroutineType(types: !63)
!63 = !{null, !16, !64}
!64 = !DIDerivedType(tag: DW_TAG_pointer_type, baseType: !25, size: 64)
!65 = !DILocalVariable(name: "p", arg: 1, scope: !61, file: !3, line: 42, type: !16)
!66 = !DILocation(line: 0, scope: !61)
!67 = !DILocalVariable(name: "f", arg: 2, scope: !61, file: !3, line: 42, type: !64)
!68 = !DILocation(line: 43, column: 6, scope: !61)
!69 = !DILocation(line: 44, column: 3, scope: !61)
!70 = !DILocation(line: 45, column: 6, scope: !61)
!71 = !DILocation(line: 46, column: 1, scope: !61)
!72 = distinct !DISubprogram(name: "maybe_throws", scope: !3, file: !3, line: 48, type: !25, scopeLine: 48, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!73 = !DILocation(line: 49, column: 7, scope: !74)
!74 = distinct !DILexicalBlock(scope: !72, file: !3, line: 49, column: 7)
!75 = !DILocation(line: 50, column: 5, scope: !74)
!76 = !DILocation(line: 51, column: 1, scope: !72)
!77 = distinct !DISubprogram(name: "defined_callee", scope: !3, file: !3, line: 53, type: !14, scopeLine: 53, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!78 = !DILocalVariable(name: "p", arg: 1, scope: !77, file: !3, line: 53, type: !16)
!79 = !DILocation(line: 0, scope: !77)
!80 = !DILocation(line: 54, column: 6, scope: !77)
!81 = !DILocation(line: 55, column: 3, scope: !77)
!82 = !DILocation(line: 56, column: 6, scope: !77)
!83 = !DILocation(line: 57, column: 1, scope: !77)
!84 = distinct !DISubprogram(name: "library_throws", scope: !3, file: !3, line: 59, type: !14, scopeLine: 59, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!85 = !DILocalVariable(name: "p", arg: 1, scope: !84, file: !3, line: 59, type: !16)
!86 = !DILocation(line: 0, scope: !84)
!87 = !DILocation(line: 60, column: 6, scope: !84)
!88 = !DILocation(line: 61, column: 3, scope: !84)
!89 = !DILocation(line: 62, column: 6, scope: !84)
!90 = !DILocation(line: 63, column: 1, scope: !84)
!91 = !DISubprogram(name: "puts", scope: !3, file: !3, line: 5, type: !92, flags: DIFlagPrototyped, spFlags: DISPFlagOptimized)
!92 = !DISubroutineType(types: !93)
!93 = !{!11, !94}
!94 = !DIDerivedType(tag: DW_TAG_pointer_type, baseType: !95, size: 64)
!95 = !DIDerivedType(tag: DW_TAG_const_type, baseType: !8)
!96 = distinct !DISubprogram(name: "reader_and_thrower", scope: !3, file: !3, line: 65, type: !14, scopeLine: 65, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!97 = !DILocalVariable(name: "p", arg: 1, scope: !96, file: !3, line: 65, type: !16)
!98 = !DILocation(line: 0, scope: !96)
!99 = !DILocation(line: 66, column: 6, scope: !96)
!100 = !DILocation(line: 67, column: 3, scope: !96)
!101 = !DILocation(line: 68, column: 11, scope: !96)
!102 = !DILocalVariable(name: "v", scope: !96, file: !3, line: 68, type: !11)
!103 = !DILocation(line: 69, column: 10, scope: !96)
!104 = !DILocation(line: 69, column: 6, scope: !96)
!105 = !DILocation(line: 70, column: 1, scope: !96)
!106 = distinct !DISubprogram(name: "arg_throws_then_nothing", scope: !3, file: !3, line: 72, type: !14, scopeLine: 72, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!107 = !DILocalVariable(name: "p", arg: 1, scope: !106, file: !3, line: 72, type: !16)
!108 = !DILocation(line: 0, scope: !106)
!109 = !DILocation(line: 73, column: 6, scope: !106)
!110 = !DILocation(line: 74, column: 3, scope: !106)
!111 = !DILocation(line: 75, column: 1, scope: !106)
!200 = distinct !DISubprogram(name: "invoke_throws", scope: !3, file: !3, line: 77, type: !14, scopeLine: 77, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!201 = !DILocalVariable(name: "p", arg: 1, scope: !200, file: !3, line: 77, type: !16)
!202 = !DILocation(line: 79, column: 6, scope: !200)
!203 = !DILocation(line: 80, column: 3, scope: !200)
!204 = !DILocation(line: 81, column: 6, scope: !200)
!205 = !DILocation(line: 0, scope: !200)
!300 = distinct !DISubprogram(name: "generated_throws", scope: !3, file: !3, line: 90, type: !14, scopeLine: 90, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!301 = !DILocalVariable(name: "p", arg: 1, scope: !300, file: !3, line: 90, type: !16)
!302 = !DILocation(line: 0, scope: !300)
!303 = !DILocation(line: 91, column: 6, scope: !300)
!304 = !DILocation(line: 93, column: 6, scope: !300)
