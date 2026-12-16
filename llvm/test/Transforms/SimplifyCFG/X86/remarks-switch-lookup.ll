; RUN: opt -passes='simplifycfg<switch-to-lookup>' -pass-remarks-missed=simplifycfg -disable-output %s 2>&1 | FileCheck %s --check-prefix=REMARK --implicit-check-not=remark
; RUN: opt -passes='simplifycfg<switch-to-lookup>' -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes='simplifycfg<switch-to-lookup>' -S %s | FileCheck %s --check-prefix=IR
; RUN: opt -passes='simplifycfg<switch-to-arithmetic>' -pass-remarks-missed=simplifycfg -disable-output %s 2>&1 | FileCheck %s --check-prefix=EARLY --allow-empty

target triple = "x86_64-unknown-linux-gnu"

; REMARK: remark: {{.*}}switch lookup table not built: too sparse (NumCases=4, TableSize=31, MinDensity=40%); optimizing for size raises it
; REMARK: remark: {{.*}}switch lookup table not built: "no-jump-tables" attribute or the target forbids it
; REMARK: remark: {{.*}}switch lookup table not built: result type not legal for the target
; REMARK: remark: {{.*}}switch lookup table not built: a result constant cannot be stored in one

; YAML-LABEL: Name: SwitchNotDense
; YAML-NEXT:  Function: sparse_optsize
; YAML:       - NumCases: '4'
; YAML:       - TableSize: '31'
; YAML:       - MinDensityPercent: '40'
; YAML-LABEL: Name: SwitchTableDisabled
; YAML-NEXT:  Function: dense_no_jump_tables
; YAML-LABEL: Name: SwitchTableType
; YAML-NEXT:  Function: wide_results
; YAML-LABEL: Name: SwitchTableConstant
; YAML-NEXT:  Function: thread_local_results

; EARLY-NOT: remark

@t0 = thread_local global i32 0
@t1 = thread_local global i32 1
@t2 = thread_local global i32 2
@t3 = thread_local global i32 3

; IR-LABEL: @sparse(
; IR:         load i8, ptr %switch.gep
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

; IR-LABEL: @sparse_optsize(
; IR:         switch i32 %x
define i32 @sparse_optsize(i32 %x) optsize {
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

; IR-LABEL: @dense_no_jump_tables(
; IR:         switch i32 %x
define i32 @dense_no_jump_tables(i32 %x) "no-jump-tables"="true" {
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
  %r = phi i32 [ 700, %c0 ], [ 300, %c1 ], [ 900, %c2 ], [ 400, %c3 ], [ 0, %default ]
  ret i32 %r
}

; IR-LABEL: @wide_results(
; IR:         switch i32 %x
define i128 @wide_results(i32 %x) {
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
  %r = phi i128 [ 700, %c0 ], [ 300, %c1 ], [ 900, %c2 ], [ 400, %c3 ], [ 0, %default ]
  ret i128 %r
}

; IR-LABEL: @thread_local_results(
; IR:         switch i32 %x
define ptr @thread_local_results(i32 %x) {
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
  %r = phi ptr [ @t0, %c0 ], [ @t1, %c1 ], [ @t2, %c2 ], [ @t3, %c3 ], [ null, %default ]
  ret ptr %r
}
