; RUN: opt -passes=simplifycfg -pass-remarks-missed=simplifycfg -disable-output %s 2>&1 | FileCheck %s --check-prefix=REMARK --implicit-check-not=remark
; RUN: opt -passes=simplifycfg -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes=simplifycfg -S %s | FileCheck %s --check-prefix=IR
; RUN: opt -passes=simplifycfg -pass-remarks-missed=simplifycfg -S %s 2>/dev/null | FileCheck %s --check-prefix=IR
; RUN: opt -passes=simplifycfg -phi-node-folding-threshold=4 -two-entry-phi-node-folding-threshold=8 -S %s | FileCheck %s --check-prefix=RAISED

; REMARK-COUNT-3: remark: {{.*}}load not speculated: pointer not known to be dereferenceable and aligned
; REMARK: remark: {{.*}}udiv not speculated: cost exceeds -phi-node-folding-threshold (Cost=4, Threshold=2)
; REMARK: remark: {{.*}}block not speculated: selects for its PHIs exceed -phi-node-folding-threshold (Cost=3, Budget=2)
; REMARK: remark: t.c:1:5: if not folded into selects: cost exceeds budget (Needed=8, Budget=4); -two-entry-phi-node-folding-threshold=8 would allow it
; REMARK: remark: {{.*}}udiv not speculated: cost exceeds -phi-node-folding-threshold (Cost=4, Threshold=2)

; YAML-LABEL: --- !Missed
; YAML-NEXT:  Pass: simplifycfg
; YAML-NEXT:  Name: NotSpeculatable
; YAML-NEXT:  Function: load_not_dereferenceable
; YAML-LABEL: --- !Missed
; YAML-NEXT:  Pass: simplifycfg
; YAML-NEXT:  Name: NotSpeculatable
; YAML-NEXT:  Function: load_from_call
; YAML-LABEL: --- !Missed
; YAML-NEXT:  Pass: simplifycfg
; YAML-NEXT:  Name: NotSpeculatable
; YAML-NEXT:  Function: load_three_preds
; YAML-LABEL: --- !Missed
; YAML-NEXT:  Pass: simplifycfg
; YAML-NEXT:  Name: SpeculationCost
; YAML-NEXT:  Function: udiv_three_preds
; YAML:       - Inst: udiv
; YAML:       - Cost: '4'
; YAML:       - Threshold: '2'
; YAML-LABEL: --- !Missed
; YAML-NEXT:  Pass: simplifycfg
; YAML-NEXT:  Name: SelectCost
; YAML-NEXT:  Function: selects_three_preds
; YAML:       - Cost: '3'
; YAML:       - Budget: '2'
; YAML-LABEL: --- !Missed
; YAML-NEXT:  Pass: simplifycfg
; YAML-NEXT:  Name: TwoEntryPHICost
; YAML-NEXT:  DebugLoc: { File: t.c, Line: 1, Column: 5 }
; YAML-NEXT:  Function: two_udivs
; YAML:       - Needed: '8'
; YAML:       - Budget: '4'
; YAML:       - Threshold: '8'
; YAML:       - Inst: udiv
; YAML-NEXT:    DebugLoc: { File: t.c, Line: 3, Column: 7 }
; YAML-LABEL: --- !Missed
; YAML-NEXT:  Pass: simplifycfg
; YAML-NEXT:  Name: SpeculationCost
; YAML-NEXT:  Function: once_per_run

declare void @f()
declare ptr @g()

@table = constant [4 x i32] [i32 1, i32 2, i32 3, i32 4]

; IR-LABEL: @load_global_variable_index(
; IR:         br i1 %c, label %then, label %end
define i32 @load_global_variable_index(i1 %c, i64 %i) {
entry:
  br i1 %c, label %then, label %end

then:
  %gep = getelementptr inbounds [4 x i32], ptr @table, i64 0, i64 %i
  %v = load i32, ptr %gep, align 4
  br label %end

end:
  %r = phi i32 [ 0, %entry ], [ %v, %then ]
  ret i32 %r
}

; IR-LABEL: @load_variable_index(
; IR:         br i1 %c, label %then, label %end
define i32 @load_variable_index(i1 %c, ptr dereferenceable(16) align 4 %p, i64 %i) {
entry:
  br i1 %c, label %then, label %end

then:
  %gep = getelementptr inbounds i32, ptr %p, i64 %i
  %v = load i32, ptr %gep, align 4
  br label %end

end:
  %r = phi i32 [ 0, %entry ], [ %v, %then ]
  ret i32 %r
}

; IR-LABEL: @load_not_dereferenceable(
; IR:         br i1 %c, label %then, label %end
define i32 @load_not_dereferenceable(i1 %c, ptr %p) {
entry:
  br i1 %c, label %then, label %end

then:
  %v = load i32, ptr %p, align 4
  br label %end

end:
  %r = phi i32 [ 0, %entry ], [ %v, %then ]
  ret i32 %r
}

; IR-LABEL: @load_dereferenceable(
; IR:         [[V:%.*]] = load i32, ptr %p, align 4
; IR-NEXT:    [[R:%.*]] = select i1 %c, i32 [[V]], i32 0
; IR-NEXT:    ret i32 [[R]]
define i32 @load_dereferenceable(i1 %c, ptr dereferenceable(4) align 4 %p) {
entry:
  br i1 %c, label %then, label %end

then:
  %v = load i32, ptr %p, align 4
  br label %end

end:
  %r = phi i32 [ 0, %entry ], [ %v, %then ]
  ret i32 %r
}

; IR-LABEL: @load_from_call(
; IR:         br i1 %c, label %then, label %end
define i32 @load_from_call(i1 %c) {
entry:
  %p = call ptr @g()
  br i1 %c, label %then, label %end

then:
  %v = load i32, ptr %p, align 4
  br label %end

end:
  %r = phi i32 [ 0, %entry ], [ %v, %then ]
  ret i32 %r
}

; IR-LABEL: @load_volatile(
; IR:         br i1 %c, label %then, label %end
define i32 @load_volatile(i1 %c, ptr dereferenceable(4) align 4 %p) {
entry:
  br i1 %c, label %then, label %end

then:
  %v = load volatile i32, ptr %p, align 4
  br label %end

end:
  %r = phi i32 [ 0, %entry ], [ %v, %then ]
  ret i32 %r
}

; IR-LABEL: @load_three_preds(
; IR:         br i1 %c2, label %then, label %end
define i32 @load_three_preds(i1 %c1, i1 %c2, ptr %p) {
entry:
  br i1 %c1, label %a, label %b

a:
  br i1 %c2, label %then, label %end

then:
  %v = load i32, ptr %p, align 4
  br label %end

b:
  call void @f()
  br label %end

end:
  %r = phi i32 [ %v, %then ], [ 0, %a ], [ 1, %b ]
  ret i32 %r
}

; IR-LABEL: @udiv_three_preds(
; IR:         br i1 %c2, label %then, label %end
; RAISED-LABEL: @udiv_three_preds(
; RAISED:       [[D:%.*]] = udiv i32 %x, 7
; RAISED-NEXT:  select i1 %c2, i32 [[D]], i32 0
define i32 @udiv_three_preds(i1 %c1, i1 %c2, i32 %x) {
entry:
  br i1 %c1, label %a, label %b

a:
  br i1 %c2, label %then, label %end

then:
  %d = udiv i32 %x, 7
  br label %end

b:
  call void @f()
  br label %end

end:
  %r = phi i32 [ %d, %then ], [ 0, %a ], [ 1, %b ]
  ret i32 %r
}

; IR-LABEL: @udiv_rarely_taken(
; IR:         br i1 %c2, label %then, label %end
define i32 @udiv_rarely_taken(i1 %c1, i1 %c2, i32 %x) {
entry:
  br i1 %c1, label %a, label %b

a:
  br i1 %c2, label %then, label %end, !prof !0

then:
  %d = udiv i32 %x, 7
  br label %end

b:
  call void @f()
  br label %end

end:
  %r = phi i32 [ %d, %then ], [ 0, %a ], [ 1, %b ]
  ret i32 %r
}

; IR-LABEL: @two_instructions(
; IR:         br i1 %c2, label %then, label %end
define i32 @two_instructions(i1 %c1, i1 %c2, i32 %x) {
entry:
  br i1 %c1, label %a, label %b

a:
  br i1 %c2, label %then, label %end

then:
  %y = add i32 %x, 1
  %d = udiv i32 %y, 7
  br label %end

b:
  call void @f()
  br label %end

end:
  %r = phi i32 [ %d, %then ], [ 0, %a ], [ 1, %b ]
  ret i32 %r
}

; IR-LABEL: @call_three_preds(
; IR:         br i1 %c2, label %then, label %end
define i32 @call_three_preds(i1 %c1, i1 %c2) {
entry:
  br i1 %c1, label %a, label %b

a:
  br i1 %c2, label %then, label %end

then:
  %p = call ptr @g()
  br label %end

b:
  call void @f()
  br label %end

end:
  %r = phi ptr [ %p, %then ], [ null, %a ], [ null, %b ]
  %v = ptrtoint ptr %r to i32
  ret i32 %v
}

; IR-LABEL: @selects_three_preds(
; IR:         br i1 %c2, label %then, label %end
; RAISED-LABEL: @selects_three_preds(
; RAISED:       select i1 %c2, i32 %s, i32 0
; RAISED-NEXT:  select i1 %c2, i32 2, i32 3
; RAISED-NEXT:  select i1 %c2, i32 5, i32 6
define i32 @selects_three_preds(i1 %c1, i1 %c2, i32 %x) {
entry:
  br i1 %c1, label %a, label %b

a:
  br i1 %c2, label %then, label %end

then:
  %s = add i32 %x, 1
  br label %end

b:
  call void @f()
  br label %end

end:
  %r1 = phi i32 [ %s, %then ], [ 0, %a ], [ 1, %b ]
  %r2 = phi i32 [ 2, %then ], [ 3, %a ], [ 4, %b ]
  %r3 = phi i32 [ 5, %then ], [ 6, %a ], [ 7, %b ]
  %t1 = add i32 %r1, %r2
  %t2 = add i32 %t1, %r3
  ret i32 %t2
}

; IR-LABEL: @two_udivs(
; IR:         br i1 %c, label %a, label %b
; RAISED-LABEL: @two_udivs(
; RAISED:       select i1 %c, i32 %da, i32 %db
; The remark is on the branch, not on the udiv that ran out of budget.
define i32 @two_udivs(i1 %c, i32 %x, i32 %y) !dbg !3 {
entry:
  br i1 %c, label %a, label %b, !dbg !5

a:
  %da = udiv i32 %x, 7, !dbg !6
  br label %end

b:
  %db = udiv i32 %y, 9, !dbg !7
  br label %end

end:
  %r = phi i32 [ %da, %a ], [ %db, %b ]
  ret i32 %r
}

; IR-LABEL: @two_udivs_call(
; IR:         br i1 %c, label %a, label %b
define i32 @two_udivs_call(i1 %c, i32 %x, i32 %y) {
entry:
  br i1 %c, label %a, label %b

a:
  %da = udiv i32 %x, 7
  br label %end

b:
  call void @f()
  %db = udiv i32 %y, 9
  br label %end

end:
  %r = phi i32 [ %da, %a ], [ %db, %b ]
  ret i32 %r
}

; IR-LABEL: @four_phis(
; IR:         br i1 %c, label %a, label %b
define i32 @four_phis(i1 %c, i32 %x, i32 %y) {
entry:
  br i1 %c, label %a, label %b

a:
  %ax = add i32 %x, 1
  br label %end

b:
  %by = add i32 %y, 2
  br label %end

end:
  %p1 = phi i32 [ %ax, %a ], [ %y, %b ]
  %p2 = phi i32 [ %y, %a ], [ %by, %b ]
  %p3 = phi i32 [ 1, %a ], [ %x, %b ]
  %p4 = phi i32 [ %x, %a ], [ 2, %b ]
  %t1 = add i32 %p1, %p2
  %t2 = add i32 %t1, %p3
  %t3 = add i32 %t2, %p4
  ret i32 %t3
}

; The second "if" folds in the first sweep, so the function is swept again;
; the udiv is still reported once.
; IR-LABEL: @once_per_run(
; IR:         br i1 %c2, label %then, label %end
define i32 @once_per_run(i1 %c1, i1 %c2, i1 %c3, i32 %x, i32 %y) {
entry:
  br i1 %c1, label %a, label %b

a:
  br i1 %c2, label %then, label %end

then:
  %d = udiv i32 %x, 7
  br label %end

b:
  call void @f()
  br label %end

end:
  %r = phi i32 [ %d, %then ], [ 0, %a ], [ 1, %b ]
  br i1 %c3, label %then2, label %end2

then2:
  %s = add i32 %y, 1
  br label %end2

end2:
  %q = phi i32 [ %r, %end ], [ %s, %then2 ]
  ret i32 %q
}

!0 = !{!"branch_weights", i32 1, i32 1000}

!llvm.dbg.cu = !{!1}
!llvm.module.flags = !{!8}
!1 = distinct !DICompileUnit(language: DW_LANG_C99, file: !2, emissionKind: LineTablesOnly)
!2 = !DIFile(filename: "t.c", directory: "/")
!3 = distinct !DISubprogram(name: "two_udivs", scope: !2, file: !2, line: 1, type: !4, spFlags: DISPFlagDefinition, unit: !1)
!4 = !DISubroutineType(types: !{})
!5 = !DILocation(line: 1, column: 5, scope: !3)
!6 = !DILocation(line: 2, column: 7, scope: !3)
!7 = !DILocation(line: 3, column: 7, scope: !3)
!8 = !{i32 2, !"Debug Info Version", i32 3}
