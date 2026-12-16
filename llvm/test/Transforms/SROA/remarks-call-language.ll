; RUN: opt -passes=sroa -pass-remarks-missed='^sroa$' -disable-output %s 2>&1 | FileCheck %s --implicit-check-not=remark
; RUN: sed 's/DW_LANG_Rust/DW_LANG_Swift/; s/lang.rs/lang.swift/g' %s | opt -passes=sroa -pass-remarks-missed='^sroa$' -disable-output 2>&1 | FileCheck %s --check-prefix=SWIFT --implicit-check-not=remark
; RUN: sed 's/DW_LANG_Rust/DW_LANG_C11/; s/lang.rs/lang.c/g' %s | opt -passes=sroa -pass-remarks-missed='^sroa$' -disable-output 2>&1 | FileCheck %s --check-prefix=C --implicit-check-not=remark

; The copy is written in the language of the variable.
; CHECK: remark: lang.rs:4:7: 'x' not promoted to a register: 'ext' may keep or write through its address (Arg=1); pass a reference to a copy
; SWIFT: remark: lang.swift:4:7: 'x' not promoted to a register: 'ext' may keep or write through its address (Arg=1); pass a copy
; C: remark: lang.c:4:7: 'x' not promoted to a register: 'ext' may keep or write through its address (Arg=1); pass the address of a copy

declare void @ext(ptr)

define i32 @language() !dbg !10 {
entry:
  %x = alloca i32, align 4
    #dbg_declare(ptr %x, !16, !DIExpression(), !17)
  store i32 5, ptr %x, align 4, !dbg !17
  call void @ext(ptr %x), !dbg !18
  %v = load i32, ptr %x, align 4, !dbg !19
  ret i32 %v, !dbg !19
}

!llvm.dbg.cu = !{!0}
!llvm.module.flags = !{!3}
!0 = distinct !DICompileUnit(language: DW_LANG_Rust, file: !1, producer: "rustc", isOptimized: false, runtimeVersion: 0, emissionKind: FullDebug)
!1 = !DIFile(filename: "lang.rs", directory: "/tmp")
!3 = !{i32 2, !"Debug Info Version", i32 3}
!5 = !DIBasicType(name: "int", size: 32, encoding: DW_ATE_signed)
!6 = !DISubroutineType(types: !7)
!7 = !{!5}
!10 = distinct !DISubprogram(name: "language", scope: !1, file: !1, line: 3, type: !6, spFlags: DISPFlagDefinition, unit: !0)
!16 = !DILocalVariable(name: "x", scope: !10, file: !1, line: 4, type: !5)
!17 = !DILocation(line: 4, column: 7, scope: !10)
!18 = !DILocation(line: 5, column: 3, scope: !10)
!19 = !DILocation(line: 6, column: 10, scope: !10)
