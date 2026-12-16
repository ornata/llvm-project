; RUN: opt -passes='simplifycfg<switch-to-lookup>' -pass-remarks=simplifycfg -pass-remarks-missed=simplifycfg -disable-output %s 2>&1 | FileCheck %s --implicit-check-not=remark

target triple = "x86_64-unknown-linux-gnu"

declare void @f()

; CHECK: remark: {{.*}}block speculated into its predecessor
define i32 @triangle(i1 %c, i32 %x) {
entry:
  br i1 %c, label %then, label %end

then:
  %a = add i32 %x, 1
  br label %end

end:
  %r = phi i32 [ 0, %entry ], [ %a, %then ]
  ret i32 %r
}

; CHECK: remark: {{.*}}block speculated into its predecessor
define void @store_only(i1 %c, ptr %p, i32 %v) {
entry:
  store i32 0, ptr %p
  br i1 %c, label %then, label %end

then:
  store i32 %v, ptr %p
  br label %end

end:
  ret void
}

; The udiv costs more than speculativelyExecuteBB allows, and the
; two-entry fold that follows folds it.
; CHECK: remark: {{.*}}if folded into selects
define i32 @triangle_two_entry_fold(i1 %c, i32 %x) {
entry:
  br i1 %c, label %then, label %end

then:
  %d = udiv i32 %x, 7
  br label %end

end:
  %r = phi i32 [ 0, %entry ], [ %d, %then ]
  ret i32 %r
}

; CHECK: remark: {{.*}}if folded into selects
define i32 @diamond(i1 %c, i32 %x, i32 %y) {
entry:
  br i1 %c, label %a, label %b

a:
  %xa = add i32 %x, 1
  br label %end

b:
  %yb = add i32 %y, 2
  br label %end

end:
  %r = phi i32 [ %xa, %a ], [ %yb, %b ]
  ret i32 %r
}

; CHECK: remark: {{.*}}switch turned into a lookup table (TableSize=31)
define i32 @sparse(i32 %x) {
entry:
  switch i32 %x, label %default [
    i32 0, label %c0
    i32 10, label %c10
    i32 20, label %c20
    i32 30, label %c30
  ]
c0:
  br label %end
c10:
  br label %end
c20:
  br label %end
c30:
  br label %end
default:
  br label %end
end:
  %r = phi i32 [ 7, %c0 ], [ 3, %c10 ], [ 9, %c20 ], [ 4, %c30 ], [ 0, %default ]
  ret i32 %r
}

; The switch is too sparse for a table in an optsize function until its case
; values are divided by 8, so no missed remark comes before the table.
; CHECK: remark: {{.*}}switch turned into a lookup table (TableSize=4)
define i32 @sparse_until_range_reduced(i32 %x) optsize {
entry:
  switch i32 %x, label %default [
    i32 0, label %c0
    i32 8, label %c8
    i32 16, label %c16
    i32 24, label %c24
  ]
c0:
  br label %end
c8:
  br label %end
c16:
  br label %end
c24:
  br label %end
default:
  br label %end
end:
  %r = phi i32 [ 7, %c0 ], [ 3, %c8 ], [ 9, %c16 ], [ 4, %c24 ], [ 0, %default ]
  ret i32 %r
}

; CHECK: remark: {{.*}}switch turned into a bitmap
; The range check that guards the bitmap is then folded into a select.
; CHECK: remark: {{.*}}if folded into selects
define i8 @bitmap(i32 %x) {
entry:
  switch i32 %x, label %default [
    i32 0, label %c0
    i32 1, label %c1
    i32 2, label %c2
    i32 3, label %c3
  ]
c0:
  br label %end
c1:
  br label %end
c2:
  br label %end
c3:
  br label %end
default:
  br label %end
end:
  %r = phi i8 [ 7, %c0 ], [ 3, %c1 ], [ 9, %c2 ], [ 4, %c3 ], [ 0, %default ]
  ret i8 %r
}

; CHECK: remark: {{.*}}switch turned into arithmetic or a constant
; The range check that guards the arithmetic is then folded into a select.
; CHECK: remark: {{.*}}if folded into selects
define i32 @linear(i32 %x) {
entry:
  switch i32 %x, label %default [
    i32 0, label %c0
    i32 1, label %c1
    i32 2, label %c2
    i32 3, label %c3
  ]
c0:
  br label %end
c1:
  br label %end
c2:
  br label %end
c3:
  br label %end
default:
  br label %end
end:
  %r = phi i32 [ 10, %c0 ], [ 20, %c1 ], [ 30, %c2 ], [ 40, %c3 ], [ 0, %default ]
  ret i32 %r
}
