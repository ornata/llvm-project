; RUN: opt -passes=dse -pass-remarks-missed='^dse$' -disable-output %s 2>&1 | FileCheck %s --check-prefix=REMARK --implicit-check-not=remark
; RUN: opt -passes=dse -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes=dse -S %s | FileCheck %s --check-prefix=IR
; RUN: opt -passes=dse -pass-remarks-missed='^dse$' -S %s 2>/dev/null | FileCheck %s --check-prefix=IR

; DSE keeps a write that a later write overwrites when a call in between may
; read it, and says which call. It reports only a write to an argument or a
; local variable that the call is not passed, since a program can keep such an
; object out of the call's reach, and a call to a function that is only
; declared and is not a library function.

; REMARK: remark: read.c:10:6: write through 'p' not removed: call to 'unrelated' may read it
; REMARK: remark: read.c:36:5: write to 'x' not removed: call to 'unrelated' may read it

; YAML-LABEL: --- !Missed
; YAML-NEXT:  Pass: dse
; YAML-NEXT:  Name: WriteReadByCall
; YAML-NEXT:  DebugLoc: { File: read.c, Line: 10, Column: 6 }
; YAML-NEXT:  Function: arg_unrelated
; YAML-NEXT:  Args:
; YAML-NEXT:    - String: write
; YAML-NEXT:    - String: ' through '''
; YAML-NEXT:    - Variable: p
; YAML-NEXT:    - String: ''''
; YAML-NEXT:    - String: ' not removed: '
; YAML-NEXT:    - String: 'call to '''
; YAML-NEXT:    - Callee: unrelated
; YAML-NEXT:    - String: ''' '
; YAML-NEXT:    - String: may read it
; YAML-NEXT:    - OverwriteLoc: 'read.c:12:6'
; YAML-NEXT:      DebugLoc: { File: read.c, Line: 12, Column: 6 }
; YAML-NEXT:    - CallLoc: 'read.c:11:3'
; YAML-NEXT:      DebugLoc: { File: read.c, Line: 11, Column: 3 }
; YAML-NEXT:  ...
; YAML-LABEL: --- !Missed
; YAML-NEXT:  Pass: dse
; YAML-NEXT:  Name: WriteReadByCall
; YAML-NEXT:  DebugLoc: { File: read.c, Line: 36, Column: 5 }
; YAML-NEXT:  Function: local_escaped
; YAML:         - String: ' to '''
; YAML-NEXT:    - Variable: x

; IR-LABEL: define void @arg_unrelated(
; IR:         store i32 1, ptr %p
; IR:         call void @unrelated(
; IR:         store i32 2, ptr %p
; With `restrict` on the argument, the call cannot read the first write.
; IR-LABEL: define void @arg_noalias(
; IR-NOT:     store i32 1
; IR:         call void @unrelated(
; IR:         store i32 2, ptr %p
; Silent: the call is passed the object, a global, a library function or a
; function defined here; the call is through a pointer; a load or a copy also
; reads the write; the later write covers only part of it; the second write to
; `x` in local_passed is not overwritten, its variable only goes out of scope;
; the call has no source line, as if the compiler had inserted it.
; IR-LABEL: define void @arg_passed(
; IR:         store i32 1, ptr %p
; IR-LABEL: define void @to_global(
; IR:         store i32 1, ptr @g
; IR-LABEL: define void @local_escaped(
; IR:         store i32 1, ptr %x
; IR:         call void @unrelated(
; IR:         store i32 2, ptr %x
; IR-LABEL: define void @local_passed(
; IR:         store i32 1, ptr %x
; IR-LABEL: define i32 @second_reader(
; IR:         store i32 1, ptr %p
; IR-LABEL: define void @memcpy_reader(
; IR:         store i32 1, ptr %p
; IR-LABEL: define void @indirect(
; IR:         store i32 1, ptr %p
; IR-LABEL: define void @partial(
; IR:         store i32 1, ptr %p
; IR-LABEL: define void @defined_callee(
; IR:         store i32 1, ptr %p
; IR-LABEL: define void @library_callee(
; IR:         store i32 1, ptr %p
; IR-LABEL: define void @generated_call(
; IR:         store i32 1, ptr %p


@g = global i32 0, align 4, !dbg !0
@.str = private unnamed_addr constant [2 x i8] c"x\00", align 1, !dbg !8

; Function Attrs: nounwind
define void @arg_unrelated(ptr noundef %p) #0 !dbg !15 {
entry:
    #dbg_value(ptr %p, !19, !DIExpression(), !20)
  store i32 1, ptr %p, align 4, !dbg !21
  call void @unrelated() #0, !dbg !22
  store i32 2, ptr %p, align 4, !dbg !23
  ret void, !dbg !24
}

; Function Attrs: nounwind
declare !dbg !25 void @unrelated() #1

; Function Attrs: nounwind
define void @arg_noalias(ptr noalias noundef %p) #0 !dbg !28 {
entry:
    #dbg_value(ptr %p, !32, !DIExpression(), !33)
  store i32 1, ptr %p, align 4, !dbg !34
  call void @unrelated() #0, !dbg !35
  store i32 2, ptr %p, align 4, !dbg !36
  ret void, !dbg !37
}

; Function Attrs: nounwind
define void @arg_passed(ptr noundef %p) #0 !dbg !38 {
entry:
    #dbg_value(ptr %p, !39, !DIExpression(), !40)
  store i32 1, ptr %p, align 4, !dbg !41
  call void @use(ptr noundef %p) #0, !dbg !42
  store i32 2, ptr %p, align 4, !dbg !43
  ret void, !dbg !44
}

; Function Attrs: nounwind
declare !dbg !45 void @use(ptr noundef) #1

; Function Attrs: nounwind
define void @to_global() #0 !dbg !46 {
entry:
  store i32 1, ptr @g, align 4, !dbg !47
  call void @unrelated() #0, !dbg !48
  store i32 2, ptr @g, align 4, !dbg !49
  ret void, !dbg !50
}

; Function Attrs: nounwind
define void @local_escaped() #0 !dbg !51 {
entry:
  %x = alloca i32, align 4
  call void @llvm.lifetime.start.p0(ptr %x), !dbg !52
    #dbg_declare(ptr %x, !53, !DIExpression(), !54)
  call void @escape(ptr noundef %x) #0, !dbg !55
  store i32 1, ptr %x, align 4, !dbg !56
  call void @unrelated() #0, !dbg !57
  store i32 2, ptr %x, align 4, !dbg !58
  call void @escape(ptr noundef %x) #0, !dbg !59
  call void @llvm.lifetime.end.p0(ptr %x), !dbg !60
  ret void, !dbg !60
}

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.lifetime.start.p0(ptr captures(none)) #2

; Function Attrs: nounwind
declare !dbg !61 void @escape(ptr noundef) #1

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.lifetime.end.p0(ptr captures(none)) #2

; Function Attrs: nounwind
define void @local_passed() #0 !dbg !62 {
entry:
  %x = alloca i32, align 4
  call void @llvm.lifetime.start.p0(ptr %x), !dbg !63
    #dbg_declare(ptr %x, !64, !DIExpression(), !65)
  store i32 1, ptr %x, align 4, !dbg !66
  call void @use(ptr noundef %x) #0, !dbg !67
  store i32 2, ptr %x, align 4, !dbg !68
  call void @use(ptr noundef %x) #0, !dbg !69
  call void @llvm.lifetime.end.p0(ptr %x), !dbg !70
  ret void, !dbg !70
}

; Function Attrs: nounwind
define void @local_loop(i32 noundef %n) #0 !dbg !71 {
entry:
  %x = alloca i32, align 4
    #dbg_value(i32 %n, !74, !DIExpression(), !75)
  call void @llvm.lifetime.start.p0(ptr %x), !dbg !76
    #dbg_declare(ptr %x, !77, !DIExpression(), !78)
  call void @escape(ptr noundef %x) #0, !dbg !79
    #dbg_value(i32 0, !80, !DIExpression(), !82)
  br label %for.cond, !dbg !83

for.cond:                                         ; preds = %for.inc, %entry
  %i.0 = phi i32 [ 0, %entry ], [ %inc, %for.inc ], !dbg !84
    #dbg_value(i32 %i.0, !80, !DIExpression(), !82)
  %cmp = icmp slt i32 %i.0, %n, !dbg !85
  br i1 %cmp, label %for.body, label %for.cond.cleanup, !dbg !87

for.cond.cleanup:                                 ; preds = %for.cond
  br label %for.end

for.body:                                         ; preds = %for.cond
  store i32 %i.0, ptr %x, align 4, !dbg !88
  call void @unrelated() #0, !dbg !90
  br label %for.inc, !dbg !91

for.inc:                                          ; preds = %for.body
  %inc = add nsw i32 %i.0, 1, !dbg !92
    #dbg_value(i32 %inc, !80, !DIExpression(), !82)
  br label %for.cond, !dbg !93, !llvm.loop !94

for.end:                                          ; preds = %for.cond.cleanup
  call void @llvm.lifetime.end.p0(ptr %x), !dbg !97
  ret void, !dbg !97
}

; Function Attrs: nounwind
define i32 @second_reader(ptr noundef %p) #0 !dbg !98 {
entry:
    #dbg_value(ptr %p, !101, !DIExpression(), !102)
  store i32 1, ptr %p, align 4, !dbg !103
  call void @unrelated() #0, !dbg !104
  %0 = load i32, ptr %p, align 4, !dbg !105
    #dbg_value(i32 %0, !106, !DIExpression(), !102)
  store i32 2, ptr %p, align 4, !dbg !107
  ret i32 %0, !dbg !108
}

; Function Attrs: nounwind
define void @memcpy_reader(ptr noundef %p, ptr noundef %q) #0 !dbg !109 {
entry:
    #dbg_value(ptr %p, !112, !DIExpression(), !113)
    #dbg_value(ptr %q, !114, !DIExpression(), !113)
  store i32 1, ptr %p, align 4, !dbg !115
  call void @llvm.memcpy.p0.p0.i64(ptr align 4 %q, ptr align 4 %p, i64 4, i1 false), !dbg !116
  store i32 2, ptr %p, align 4, !dbg !117
  ret void, !dbg !118
}

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.memcpy.p0.p0.i64(ptr noalias writeonly captures(none), ptr noalias readonly captures(none), i64, i1 immarg) #2

; Function Attrs: nounwind
define void @indirect(ptr noundef %p, ptr noundef %f) #0 !dbg !119 {
entry:
    #dbg_value(ptr %p, !123, !DIExpression(), !124)
    #dbg_value(ptr %f, !125, !DIExpression(), !124)
  store i32 1, ptr %p, align 4, !dbg !126
  call void %f(), !dbg !127
  store i32 2, ptr %p, align 4, !dbg !128
  ret void, !dbg !129
}

; Function Attrs: nounwind
define void @partial(ptr noundef %p) #0 !dbg !130 {
entry:
    #dbg_value(ptr %p, !131, !DIExpression(), !132)
  store i32 1, ptr %p, align 4, !dbg !133
  call void @unrelated() #0, !dbg !134
  store i8 2, ptr %p, align 1, !dbg !135
  ret void, !dbg !136
}

; Function Attrs: nounwind
define void @defined() #0 !dbg !137 {
entry:
  %0 = load i32, ptr @g, align 4, !dbg !138
  %add = add nsw i32 %0, 1, !dbg !138
  store i32 %add, ptr @g, align 4, !dbg !138
  ret void, !dbg !139
}

; Function Attrs: nounwind
define void @defined_callee(ptr noundef %p) #0 !dbg !140 {
entry:
    #dbg_value(ptr %p, !141, !DIExpression(), !142)
  store i32 1, ptr %p, align 4, !dbg !143
  call void @defined() #0, !dbg !144
  store i32 2, ptr %p, align 4, !dbg !145
  ret void, !dbg !146
}

; Function Attrs: nounwind
define void @library_callee(ptr noundef %p) #0 !dbg !147 {
entry:
    #dbg_value(ptr %p, !148, !DIExpression(), !149)
  store i32 1, ptr %p, align 4, !dbg !150
  %call = call i32 @puts(ptr noundef @.str), !dbg !151
  store i32 2, ptr %p, align 4, !dbg !152
  ret void, !dbg !153
}

define void @generated_call(ptr noundef %p) !dbg !300 {
entry:
    #dbg_value(ptr %p, !301, !DIExpression(), !302)
  store i32 1, ptr %p, align 4, !dbg !303
  call void @unrelated(), !dbg !302
  store i32 2, ptr %p, align 4, !dbg !304
  ret void
}

declare !dbg !154 i32 @puts(ptr noundef) #3

attributes #0 = { nounwind }
attributes #1 = { nounwind }
attributes #2 = { nocallback nofree nosync nounwind willreturn memory(argmem: readwrite) }
attributes #3 = { nounwind }

!llvm.dbg.cu = !{!2}
!llvm.module.flags = !{!14}

!0 = !DIGlobalVariableExpression(var: !1, expr: !DIExpression())
!1 = distinct !DIGlobalVariable(name: "g", scope: !2, file: !3, line: 7, type: !13, isLocal: false, isDefinition: true)
!2 = distinct !DICompileUnit(language: DW_LANG_C11, file: !3, producer: "clang", isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug, retainedTypes: !4, globals: !7, splitDebugInlining: false, nameTableKind: Apple, sysroot: "/")
!3 = !DIFile(filename: "read.c", directory: "/")
!4 = !{!5}
!5 = !DIDerivedType(tag: DW_TAG_pointer_type, baseType: !6, size: 64)
!6 = !DIBasicType(name: "char", size: 8, encoding: DW_ATE_signed_char)
!7 = !{!8, !0}
!8 = !DIGlobalVariableExpression(var: !9, expr: !DIExpression())
!9 = distinct !DIGlobalVariable(scope: null, file: !3, line: 97, type: !10, isLocal: true, isDefinition: true)
!10 = !DICompositeType(tag: DW_TAG_array_type, baseType: !6, size: 16, elements: !11)
!11 = !{!12}
!12 = !DISubrange(count: 2)
!13 = !DIBasicType(name: "int", size: 32, encoding: DW_ATE_signed)
!14 = !{i32 2, !"Debug Info Version", i32 3}
!15 = distinct !DISubprogram(name: "arg_unrelated", scope: !3, file: !3, line: 9, type: !16, scopeLine: 9, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!16 = !DISubroutineType(types: !17)
!17 = !{null, !18}
!18 = !DIDerivedType(tag: DW_TAG_pointer_type, baseType: !13, size: 64)
!19 = !DILocalVariable(name: "p", arg: 1, scope: !15, file: !3, line: 9, type: !18)
!20 = !DILocation(line: 0, scope: !15)
!21 = !DILocation(line: 10, column: 6, scope: !15)
!22 = !DILocation(line: 11, column: 3, scope: !15)
!23 = !DILocation(line: 12, column: 6, scope: !15)
!24 = !DILocation(line: 13, column: 1, scope: !15)
!25 = !DISubprogram(name: "unrelated", scope: !3, file: !3, line: 3, type: !26, flags: DIFlagPrototyped, spFlags: DISPFlagOptimized)
!26 = !DISubroutineType(types: !27)
!27 = !{null}
!28 = distinct !DISubprogram(name: "arg_noalias", scope: !3, file: !3, line: 15, type: !29, scopeLine: 15, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!29 = !DISubroutineType(types: !30)
!30 = !{null, !31}
!31 = !DIDerivedType(tag: DW_TAG_restrict_type, baseType: !18)
!32 = !DILocalVariable(name: "p", arg: 1, scope: !28, file: !3, line: 15, type: !31)
!33 = !DILocation(line: 0, scope: !28)
!34 = !DILocation(line: 16, column: 6, scope: !28)
!35 = !DILocation(line: 17, column: 3, scope: !28)
!36 = !DILocation(line: 18, column: 6, scope: !28)
!37 = !DILocation(line: 19, column: 1, scope: !28)
!38 = distinct !DISubprogram(name: "arg_passed", scope: !3, file: !3, line: 21, type: !16, scopeLine: 21, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!39 = !DILocalVariable(name: "p", arg: 1, scope: !38, file: !3, line: 21, type: !18)
!40 = !DILocation(line: 0, scope: !38)
!41 = !DILocation(line: 22, column: 6, scope: !38)
!42 = !DILocation(line: 23, column: 3, scope: !38)
!43 = !DILocation(line: 24, column: 6, scope: !38)
!44 = !DILocation(line: 25, column: 1, scope: !38)
!45 = !DISubprogram(name: "use", scope: !3, file: !3, line: 2, type: !16, flags: DIFlagPrototyped, spFlags: DISPFlagOptimized)
!46 = distinct !DISubprogram(name: "to_global", scope: !3, file: !3, line: 27, type: !26, scopeLine: 27, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!47 = !DILocation(line: 28, column: 5, scope: !46)
!48 = !DILocation(line: 29, column: 3, scope: !46)
!49 = !DILocation(line: 30, column: 5, scope: !46)
!50 = !DILocation(line: 31, column: 1, scope: !46)
!51 = distinct !DISubprogram(name: "local_escaped", scope: !3, file: !3, line: 33, type: !26, scopeLine: 33, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!52 = !DILocation(line: 34, column: 3, scope: !51)
!53 = !DILocalVariable(name: "x", scope: !51, file: !3, line: 34, type: !13)
!54 = !DILocation(line: 34, column: 7, scope: !51)
!55 = !DILocation(line: 35, column: 3, scope: !51)
!56 = !DILocation(line: 36, column: 5, scope: !51)
!57 = !DILocation(line: 37, column: 3, scope: !51)
!58 = !DILocation(line: 38, column: 5, scope: !51)
!59 = !DILocation(line: 39, column: 3, scope: !51)
!60 = !DILocation(line: 40, column: 1, scope: !51)
!61 = !DISubprogram(name: "escape", scope: !3, file: !3, line: 1, type: !16, flags: DIFlagPrototyped, spFlags: DISPFlagOptimized)
!62 = distinct !DISubprogram(name: "local_passed", scope: !3, file: !3, line: 42, type: !26, scopeLine: 42, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!63 = !DILocation(line: 43, column: 3, scope: !62)
!64 = !DILocalVariable(name: "x", scope: !62, file: !3, line: 43, type: !13)
!65 = !DILocation(line: 43, column: 7, scope: !62)
!66 = !DILocation(line: 44, column: 5, scope: !62)
!67 = !DILocation(line: 45, column: 3, scope: !62)
!68 = !DILocation(line: 46, column: 5, scope: !62)
!69 = !DILocation(line: 47, column: 3, scope: !62)
!70 = !DILocation(line: 48, column: 1, scope: !62)
!71 = distinct !DISubprogram(name: "local_loop", scope: !3, file: !3, line: 50, type: !72, scopeLine: 50, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!72 = !DISubroutineType(types: !73)
!73 = !{null, !13}
!74 = !DILocalVariable(name: "n", arg: 1, scope: !71, file: !3, line: 50, type: !13)
!75 = !DILocation(line: 0, scope: !71)
!76 = !DILocation(line: 51, column: 3, scope: !71)
!77 = !DILocalVariable(name: "x", scope: !71, file: !3, line: 51, type: !13)
!78 = !DILocation(line: 51, column: 7, scope: !71)
!79 = !DILocation(line: 52, column: 3, scope: !71)
!80 = !DILocalVariable(name: "i", scope: !81, file: !3, line: 53, type: !13)
!81 = distinct !DILexicalBlock(scope: !71, file: !3, line: 53, column: 3)
!82 = !DILocation(line: 0, scope: !81)
!83 = !DILocation(line: 53, column: 8, scope: !81)
!84 = !DILocation(line: 53, scope: !81)
!85 = !DILocation(line: 53, column: 21, scope: !86)
!86 = distinct !DILexicalBlock(scope: !81, file: !3, line: 53, column: 3)
!87 = !DILocation(line: 53, column: 3, scope: !81)
!88 = !DILocation(line: 54, column: 7, scope: !89)
!89 = distinct !DILexicalBlock(scope: !86, file: !3, line: 53, column: 31)
!90 = !DILocation(line: 55, column: 5, scope: !89)
!91 = !DILocation(line: 56, column: 3, scope: !89)
!92 = !DILocation(line: 53, column: 27, scope: !86)
!93 = !DILocation(line: 53, column: 3, scope: !86)
!94 = distinct !{!94, !87, !95, !96}
!95 = !DILocation(line: 56, column: 3, scope: !81)
!96 = !{!"llvm.loop.mustprogress"}
!97 = !DILocation(line: 57, column: 1, scope: !71)
!98 = distinct !DISubprogram(name: "second_reader", scope: !3, file: !3, line: 59, type: !99, scopeLine: 59, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!99 = !DISubroutineType(types: !100)
!100 = !{!13, !18}
!101 = !DILocalVariable(name: "p", arg: 1, scope: !98, file: !3, line: 59, type: !18)
!102 = !DILocation(line: 0, scope: !98)
!103 = !DILocation(line: 60, column: 6, scope: !98)
!104 = !DILocation(line: 61, column: 3, scope: !98)
!105 = !DILocation(line: 62, column: 11, scope: !98)
!106 = !DILocalVariable(name: "v", scope: !98, file: !3, line: 62, type: !13)
!107 = !DILocation(line: 63, column: 6, scope: !98)
!108 = !DILocation(line: 64, column: 3, scope: !98)
!109 = distinct !DISubprogram(name: "memcpy_reader", scope: !3, file: !3, line: 67, type: !110, scopeLine: 67, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!110 = !DISubroutineType(types: !111)
!111 = !{null, !18, !18}
!112 = !DILocalVariable(name: "p", arg: 1, scope: !109, file: !3, line: 67, type: !18)
!113 = !DILocation(line: 0, scope: !109)
!114 = !DILocalVariable(name: "q", arg: 2, scope: !109, file: !3, line: 67, type: !18)
!115 = !DILocation(line: 68, column: 6, scope: !109)
!116 = !DILocation(line: 69, column: 3, scope: !109)
!117 = !DILocation(line: 70, column: 6, scope: !109)
!118 = !DILocation(line: 71, column: 1, scope: !109)
!119 = distinct !DISubprogram(name: "indirect", scope: !3, file: !3, line: 73, type: !120, scopeLine: 73, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!120 = !DISubroutineType(types: !121)
!121 = !{null, !18, !122}
!122 = !DIDerivedType(tag: DW_TAG_pointer_type, baseType: !26, size: 64)
!123 = !DILocalVariable(name: "p", arg: 1, scope: !119, file: !3, line: 73, type: !18)
!124 = !DILocation(line: 0, scope: !119)
!125 = !DILocalVariable(name: "f", arg: 2, scope: !119, file: !3, line: 73, type: !122)
!126 = !DILocation(line: 74, column: 6, scope: !119)
!127 = !DILocation(line: 75, column: 3, scope: !119)
!128 = !DILocation(line: 76, column: 6, scope: !119)
!129 = !DILocation(line: 77, column: 1, scope: !119)
!130 = distinct !DISubprogram(name: "partial", scope: !3, file: !3, line: 79, type: !16, scopeLine: 79, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!131 = !DILocalVariable(name: "p", arg: 1, scope: !130, file: !3, line: 79, type: !18)
!132 = !DILocation(line: 0, scope: !130)
!133 = !DILocation(line: 80, column: 6, scope: !130)
!134 = !DILocation(line: 81, column: 3, scope: !130)
!135 = !DILocation(line: 82, column: 14, scope: !130)
!136 = !DILocation(line: 83, column: 1, scope: !130)
!137 = distinct !DISubprogram(name: "defined", scope: !3, file: !3, line: 85, type: !26, scopeLine: 85, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!138 = !DILocation(line: 86, column: 5, scope: !137)
!139 = !DILocation(line: 87, column: 1, scope: !137)
!140 = distinct !DISubprogram(name: "defined_callee", scope: !3, file: !3, line: 89, type: !16, scopeLine: 89, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!141 = !DILocalVariable(name: "p", arg: 1, scope: !140, file: !3, line: 89, type: !18)
!142 = !DILocation(line: 0, scope: !140)
!143 = !DILocation(line: 90, column: 6, scope: !140)
!144 = !DILocation(line: 91, column: 3, scope: !140)
!145 = !DILocation(line: 92, column: 6, scope: !140)
!146 = !DILocation(line: 93, column: 1, scope: !140)
!147 = distinct !DISubprogram(name: "library_callee", scope: !3, file: !3, line: 95, type: !16, scopeLine: 95, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!148 = !DILocalVariable(name: "p", arg: 1, scope: !147, file: !3, line: 95, type: !18)
!149 = !DILocation(line: 0, scope: !147)
!150 = !DILocation(line: 96, column: 6, scope: !147)
!151 = !DILocation(line: 97, column: 3, scope: !147)
!152 = !DILocation(line: 98, column: 6, scope: !147)
!153 = !DILocation(line: 99, column: 1, scope: !147)
!154 = !DISubprogram(name: "puts", scope: !3, file: !3, line: 5, type: !155, flags: DIFlagPrototyped, spFlags: DISPFlagOptimized)
!155 = !DISubroutineType(types: !156)
!156 = !{!13, !157}
!157 = !DIDerivedType(tag: DW_TAG_pointer_type, baseType: !158, size: 64)
!158 = !DIDerivedType(tag: DW_TAG_const_type, baseType: !6)
!300 = distinct !DISubprogram(name: "generated_call", scope: !3, file: !3, line: 101, type: !16, scopeLine: 101, spFlags: DISPFlagDefinition | DISPFlagOptimized, unit: !2)
!301 = !DILocalVariable(name: "p", arg: 1, scope: !300, file: !3, line: 101, type: !18)
!302 = !DILocation(line: 0, scope: !300)
!303 = !DILocation(line: 102, column: 6, scope: !300)
!304 = !DILocation(line: 104, column: 6, scope: !300)
