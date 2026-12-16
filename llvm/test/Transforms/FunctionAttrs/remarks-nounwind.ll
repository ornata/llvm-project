; RUN: opt -passes=function-attrs -pass-remarks-missed=function-attrs -disable-output %s 2>&1 | FileCheck %s --check-prefix=REMARK --implicit-check-not=remark
; RUN: opt -passes=function-attrs -pass-remarks-output=%t.yaml -disable-output %s
; RUN: FileCheck %s --check-prefix=YAML --input-file=%t.yaml
; RUN: opt -passes=function-attrs -S %s | FileCheck %s --check-prefix=IR
; RUN: opt -passes=function-attrs -pass-remarks-missed=function-attrs -S %s 2>/dev/null | FileCheck %s --check-prefix=IR

; REMARK: remark: remarks.cpp:500:0: 'apply' not marked nounwind: 'sort' may throw; mark it noexcept
; REMARK: remark: remarks.cpp:10:0: 'calls_thrower' not marked nounwind: 'may_throw' may throw; mark it noexcept
; REMARK: remark: remarks.cpp:20:0: 'rethrows' not marked nounwind: 'may_throw' may throw; mark it noexcept
; REMARK: remark: remarks.cpp:30:0: 'calls_inlined' not marked nounwind: 'may_throw' may throw; mark it noexcept
; REMARK: remark: remarks.cpp:40:0: 'calls_inline_fn' not marked nounwind: 'not_noexcept_inline' may throw; mark it noexcept
; REMARK: remark: remarks.cpp:250:0: 'calls_user_header' not marked nounwind: 'user_decl' may throw; mark it noexcept
; YAML-LABEL: Name: NoUnwindNotInferred
; YAML-NEXT:  DebugLoc: { File: remarks.cpp, Line: 500, Column: 0 }
; YAML-NEXT:  Function: _Z5applyIiEvT_
; YAML:       - Function: apply
; YAML:       - Callee: sort

; YAML-LABEL: Name: NoUnwindNotInferred
; YAML-NEXT:  DebugLoc: { File: remarks.cpp, Line: 10, Column: 0 }
; YAML-NEXT:  Function: calls_thrower
; YAML:       - Function: calls_thrower
; YAML:       - Callee: may_throw
; YAML-NEXT:    DebugLoc: { File: remarks.cpp, Line: 11, Column: 3 }
; YAML-LABEL: Name: NoUnwindNotInferred
; YAML-NEXT:  DebugLoc: { File: remarks.cpp, Line: 20, Column: 0 }
; YAML-NEXT:  Function: rethrows
; YAML:       - Callee: may_throw
; YAML-NEXT:    DebugLoc: { File: remarks.cpp, Line: 21, Column: 3 }
; YAML-LABEL: Name: NoUnwindNotInferred
; YAML-NEXT:  DebugLoc: { File: remarks.cpp, Line: 30, Column: 0 }
; YAML-NEXT:  Function: calls_inlined
; YAML:       - Callee: may_throw
; YAML-NEXT:    DebugLoc: { File: helper.h, Line: 5, Column: 7 }
; YAML:       - Inlined: helper
; YAML-LABEL: Name: NoUnwindNotInferred
; YAML-NEXT:  DebugLoc: { File: remarks.cpp, Line: 40, Column: 0 }
; YAML-NEXT:  Function: calls_inline_fn

declare i32 @__gxx_personality_v0(...)
declare void @may_throw()
declare void @_Z4sortIiEvPT_i(ptr, i32)

; The names in the line have no template arguments, parameters or return type:
; `void apply<int>(int)` calls `void sort<int>(int*, int)`.
define void @_Z5applyIiEvT_(i32 %x) !dbg !500 {
  call void @_Z4sortIiEvPT_i(ptr null, i32 %x), !dbg !501
  ret void, !dbg !501
}
declare void @does_not_throw() nounwind
declare !dbg !300 void @sys_fn()
declare !dbg !301 void @libcxx_fn()
declare void @_ZNSt3__13fooEv()
declare i64 @fwrite(ptr, i64, i64, ptr)
declare !dbg !302 void @user_decl()
declare void @does_not_return() noreturn
declare ptr @operator_new(i64) allockind("alloc,uninitialized")
@fp = external global ptr

define linkonce_odr void @not_noexcept_inline() {
  ret void
}

; IR: define void @calls_thrower() !dbg
define void @calls_thrower() !dbg !10 {
  call void @may_throw(), !dbg !11
  ret void, !dbg !11
}

; IR: define void @rethrows() personality
define void @rethrows() personality ptr @__gxx_personality_v0 !dbg !12 {
  invoke void @may_throw() to label %ok unwind label %lpad, !dbg !13
ok:
  ret void, !dbg !13
lpad:
  %lp = landingpad { ptr, i32 } cleanup
  resume { ptr, i32 } %lp, !dbg !13
}

; IR: define void @calls_inlined() !dbg
define void @calls_inlined() !dbg !14 {
  call void @may_throw(), !dbg !91
  ret void, !dbg !91
}

; IR: define void @calls_inline_fn() !dbg
define void @calls_inline_fn() !dbg !16 {
  call void @not_noexcept_inline(), !dbg !17
  ret void, !dbg !17
}

; The lever: with the callee marked, the caller is marked too.
; IR: define void @marked_callee() #{{[0-9]+}}
define void @marked_callee() !dbg !18 {
  call void @does_not_throw(), !dbg !19
  ret void, !dbg !19
}

; Two calls that may throw: marking one of them is not enough.
; IR: define void @two_calls() !dbg
define void @two_calls() !dbg !20 {
  call void @may_throw(), !dbg !21
  call void @may_throw(), !dbg !21
  ret void, !dbg !21
}

; A call through a function pointer has no callee to mark.
; IR: define void @indirect() !dbg
define void @indirect() !dbg !22 {
  %fp = load ptr, ptr @fp, !dbg !23
  call void %fp(), !dbg !23
  ret void, !dbg !23
}

; A callee that never returns is not marked noexcept.
; IR: define void @calls_noreturn() #{{[0-9]+}}
define void @calls_noreturn() !dbg !24 {
  call void @does_not_return(), !dbg !25
  unreachable, !dbg !25
}

; A call that is followed by unreachable code does not return.
; IR: define void @ends_in_unreachable() #{{[0-9]+}}
define void @ends_in_unreachable() !dbg !26 {
  call void @may_throw(), !dbg !27
  unreachable, !dbg !27
}

; A callee with a definition is marked itself; the remark is for its own call.
; IR: define void @calls_defined() !dbg
define void @calls_defined() !dbg !28 {
  call void @calls_thrower(), !dbg !29
  ret void, !dbg !29
}

; Another definition may replace a linkonce_odr function.
; IR: define linkonce_odr void @replaceable() !dbg
define linkonce_odr void @replaceable() !dbg !30 {
  call void @may_throw(), !dbg !31
  ret void, !dbg !31
}

; Allocating throws when memory runs out, and noexcept would not change that.
; IR: define void @allocates() !dbg
define void @allocates() !dbg !32 {
  %p = call ptr @operator_new(i64 8), !dbg !33
  ret void, !dbg !33
}

; The compiler wrote this function, not the programmer.
; IR: define void @generated() !dbg
define void @generated() !dbg !34 {
  call void @may_throw(), !dbg !35
  ret void, !dbg !35
}

; Functions that call each other are one SCC.
; IR: define void @ping() !dbg
define void @ping() !dbg !36 {
  call void @pong(), !dbg !37
  call void @may_throw(), !dbg !37
  ret void, !dbg !37
}

; IR: define void @pong() !dbg
define void @pong() !dbg !38 {
  call void @ping(), !dbg !39
  ret void, !dbg !39
}

; No caller invokes this function, so no caller has exception handling to skip.
; IR: define void @not_invoked() !dbg
define void @not_invoked() !dbg !40 {
  call void @may_throw(), !dbg !41
  ret void, !dbg !41
}

; Only C++ functions get the remark. C functions do not throw unless compiled with exceptions.
; IR: define void @in_c() !dbg
define void @in_c() !dbg !42 {
  call void @may_throw(), !dbg !43
  ret void, !dbg !43
}

; Rust and Swift have no noexcept to write.
; IR: define void @in_rust() !dbg
define void @in_rust() !dbg !44 {
  call void @may_throw(), !dbg !45
  ret void, !dbg !45
}

; IR: define void @in_swift() !dbg
define void @in_swift() !dbg !46 {
  call void @may_throw(), !dbg !47
  ret void, !dbg !47
}

; Without debug info, the language is unknown.
; IR: define void @no_debug_info() {
define void @no_debug_info() {
  call void @may_throw()
  ret void
}

; A callee declared in a system header cannot be marked by the programmer.
; IR: define void @calls_sys_header() !dbg
define void @calls_sys_header() !dbg !50 {
  call void @sys_fn(), !dbg !51
  ret void, !dbg !51
}

; Nor can one declared in the standard library headers.
; IR: define void @calls_libcxx_header() !dbg
define void @calls_libcxx_header() !dbg !52 {
  call void @libcxx_fn(), !dbg !53
  ret void, !dbg !53
}

; Without debug info for the declaration, a name in std says the same.
; IR: define void @calls_std_name() !dbg
define void @calls_std_name() !dbg !54 {
  call void @_ZNSt3__13fooEv(), !dbg !55
  ret void, !dbg !55
}

; Nor can a function the target library knows.
; IR: define void @calls_known_library_function() !dbg
define void @calls_known_library_function() !dbg !56 {
  %r = call i64 @fwrite(ptr null, i64 1, i64 1, ptr null), !dbg !57
  ret void, !dbg !57
}

; A declaration in the programmer's own header can be marked.
; IR: define void @calls_user_header() !dbg
define void @calls_user_header() !dbg !58 {
  call void @user_decl(), !dbg !59
  ret void, !dbg !59
}

define void @users() personality ptr @__gxx_personality_v0 !dbg !400 {
  invoke void @_Z5applyIiEvT_(i32 0) to label %n00 unwind label %lpad, !dbg !401
n00:
  invoke void @calls_thrower() to label %n0 unwind label %lpad, !dbg !401
n0:
  invoke void @rethrows() to label %n1 unwind label %lpad, !dbg !401
n1:
  invoke void @calls_inlined() to label %n2 unwind label %lpad, !dbg !401
n2:
  invoke void @calls_inline_fn() to label %n3 unwind label %lpad, !dbg !401
n3:
  invoke void @marked_callee() to label %n4 unwind label %lpad, !dbg !401
n4:
  invoke void @two_calls() to label %n5 unwind label %lpad, !dbg !401
n5:
  invoke void @indirect() to label %n6 unwind label %lpad, !dbg !401
n6:
  invoke void @calls_noreturn() to label %n7 unwind label %lpad, !dbg !401
n7:
  invoke void @ends_in_unreachable() to label %n8 unwind label %lpad, !dbg !401
n8:
  invoke void @calls_defined() to label %n9 unwind label %lpad, !dbg !401
n9:
  invoke void @replaceable() to label %n10 unwind label %lpad, !dbg !401
n10:
  invoke void @allocates() to label %n11 unwind label %lpad, !dbg !401
n11:
  invoke void @generated() to label %n12 unwind label %lpad, !dbg !401
n12:
  invoke void @ping() to label %n13 unwind label %lpad, !dbg !401
n13:
  invoke void @pong() to label %n14 unwind label %lpad, !dbg !401
n14:
  call void @not_invoked(), !dbg !401
  invoke void @in_c() to label %n16 unwind label %lpad, !dbg !401
n16:
  invoke void @in_rust() to label %n17 unwind label %lpad, !dbg !401
n17:
  invoke void @in_swift() to label %n18 unwind label %lpad, !dbg !401
n18:
  invoke void @no_debug_info() to label %n19 unwind label %lpad, !dbg !401
n19:
  invoke void @calls_sys_header() to label %n20 unwind label %lpad, !dbg !401
n20:
  invoke void @calls_libcxx_header() to label %n21 unwind label %lpad, !dbg !401
n21:
  invoke void @calls_std_name() to label %n22 unwind label %lpad, !dbg !401
n22:
  invoke void @calls_known_library_function() to label %n23 unwind label %lpad, !dbg !401
n23:
  invoke void @calls_user_header() to label %n24 unwind label %lpad, !dbg !401
n24:
  ret void, !dbg !401
lpad:
  %lp = landingpad { ptr, i32 } cleanup
  resume { ptr, i32 } %lp, !dbg !401
}

!llvm.dbg.cu = !{!0, !100, !101, !102}
!llvm.module.flags = !{!2}

!0 = distinct !DICompileUnit(language: DW_LANG_C_plus_plus_14, file: !1, isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!1 = !DIFile(filename: "remarks.cpp", directory: "/")
!2 = !{i32 2, !"Debug Info Version", i32 3}
!3 = !DISubroutineType(types: !{})
!4 = !DIFile(filename: "helper.h", directory: "/")
!100 = distinct !DICompileUnit(language: DW_LANG_C11, file: !1, isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!101 = distinct !DICompileUnit(language: DW_LANG_Rust, file: !1, isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!102 = distinct !DICompileUnit(language: DW_LANG_Swift, file: !1, isOptimized: true, runtimeVersion: 0, emissionKind: FullDebug)
!10 = distinct !DISubprogram(name: "calls_thrower", scope: !1, file: !1, line: 10, type: !3, scopeLine: 10, spFlags: DISPFlagDefinition, unit: !0)
!11 = !DILocation(line: 11, column: 3, scope: !10)
!12 = distinct !DISubprogram(name: "rethrows", scope: !1, file: !1, line: 20, type: !3, scopeLine: 20, spFlags: DISPFlagDefinition, unit: !0)
!13 = !DILocation(line: 21, column: 3, scope: !12)
!14 = distinct !DISubprogram(name: "calls_inlined", scope: !1, file: !1, line: 30, type: !3, scopeLine: 30, spFlags: DISPFlagDefinition, unit: !0)
!15 = !DILocation(line: 31, column: 3, scope: !14)
!16 = distinct !DISubprogram(name: "calls_inline_fn", scope: !1, file: !1, line: 40, type: !3, scopeLine: 40, spFlags: DISPFlagDefinition, unit: !0)
!17 = !DILocation(line: 41, column: 3, scope: !16)
!18 = distinct !DISubprogram(name: "marked_callee", scope: !1, file: !1, line: 50, type: !3, scopeLine: 50, spFlags: DISPFlagDefinition, unit: !0)
!19 = !DILocation(line: 51, column: 3, scope: !18)
!20 = distinct !DISubprogram(name: "two_calls", scope: !1, file: !1, line: 60, type: !3, scopeLine: 60, spFlags: DISPFlagDefinition, unit: !0)
!21 = !DILocation(line: 61, column: 3, scope: !20)
!22 = distinct !DISubprogram(name: "indirect", scope: !1, file: !1, line: 70, type: !3, scopeLine: 70, spFlags: DISPFlagDefinition, unit: !0)
!23 = !DILocation(line: 71, column: 3, scope: !22)
!24 = distinct !DISubprogram(name: "calls_noreturn", scope: !1, file: !1, line: 80, type: !3, scopeLine: 80, spFlags: DISPFlagDefinition, unit: !0)
!25 = !DILocation(line: 81, column: 3, scope: !24)
!26 = distinct !DISubprogram(name: "ends_in_unreachable", scope: !1, file: !1, line: 90, type: !3, scopeLine: 90, spFlags: DISPFlagDefinition, unit: !0)
!27 = !DILocation(line: 91, column: 3, scope: !26)
!28 = distinct !DISubprogram(name: "calls_defined", scope: !1, file: !1, line: 100, type: !3, scopeLine: 100, spFlags: DISPFlagDefinition, unit: !0)
!29 = !DILocation(line: 101, column: 3, scope: !28)
!30 = distinct !DISubprogram(name: "replaceable", scope: !1, file: !1, line: 110, type: !3, scopeLine: 110, spFlags: DISPFlagDefinition, unit: !0)
!31 = !DILocation(line: 111, column: 3, scope: !30)
!32 = distinct !DISubprogram(name: "allocates", scope: !1, file: !1, line: 120, type: !3, scopeLine: 120, spFlags: DISPFlagDefinition, unit: !0)
!33 = !DILocation(line: 121, column: 3, scope: !32)
!34 = distinct !DISubprogram(name: "generated", scope: !1, file: !1, line: 130, type: !3, scopeLine: 130, flags: DIFlagArtificial, spFlags: DISPFlagDefinition, unit: !0)
!35 = !DILocation(line: 131, column: 3, scope: !34)
!36 = distinct !DISubprogram(name: "ping", scope: !1, file: !1, line: 140, type: !3, scopeLine: 140, spFlags: DISPFlagDefinition, unit: !0)
!37 = !DILocation(line: 141, column: 3, scope: !36)
!38 = distinct !DISubprogram(name: "pong", scope: !1, file: !1, line: 150, type: !3, scopeLine: 150, spFlags: DISPFlagDefinition, unit: !0)
!39 = !DILocation(line: 151, column: 3, scope: !38)
!40 = distinct !DISubprogram(name: "not_invoked", scope: !1, file: !1, line: 160, type: !3, scopeLine: 160, spFlags: DISPFlagDefinition, unit: !0)
!41 = !DILocation(line: 161, column: 3, scope: !40)
!42 = distinct !DISubprogram(name: "in_c", scope: !1, file: !1, line: 170, type: !3, scopeLine: 170, spFlags: DISPFlagDefinition, unit: !100)
!43 = !DILocation(line: 171, column: 3, scope: !42)
!44 = distinct !DISubprogram(name: "in_rust", scope: !1, file: !1, line: 180, type: !3, scopeLine: 180, spFlags: DISPFlagDefinition, unit: !101)
!45 = !DILocation(line: 181, column: 3, scope: !44)
!46 = distinct !DISubprogram(name: "in_swift", scope: !1, file: !1, line: 190, type: !3, scopeLine: 190, spFlags: DISPFlagDefinition, unit: !102)
!47 = !DILocation(line: 191, column: 3, scope: !46)
!50 = distinct !DISubprogram(name: "calls_sys_header", scope: !1, file: !1, line: 210, type: !3, scopeLine: 210, spFlags: DISPFlagDefinition, unit: !0)
!51 = !DILocation(line: 211, column: 3, scope: !50)
!52 = distinct !DISubprogram(name: "calls_libcxx_header", scope: !1, file: !1, line: 220, type: !3, scopeLine: 220, spFlags: DISPFlagDefinition, unit: !0)
!53 = !DILocation(line: 221, column: 3, scope: !52)
!54 = distinct !DISubprogram(name: "calls_std_name", scope: !1, file: !1, line: 230, type: !3, scopeLine: 230, spFlags: DISPFlagDefinition, unit: !0)
!55 = !DILocation(line: 231, column: 3, scope: !54)
!56 = distinct !DISubprogram(name: "calls_known_library_function", scope: !1, file: !1, line: 240, type: !3, scopeLine: 240, spFlags: DISPFlagDefinition, unit: !0)
!57 = !DILocation(line: 241, column: 3, scope: !56)
!58 = distinct !DISubprogram(name: "calls_user_header", scope: !1, file: !1, line: 250, type: !3, scopeLine: 250, spFlags: DISPFlagDefinition, unit: !0)
!59 = !DILocation(line: 251, column: 3, scope: !58)
!400 = distinct !DISubprogram(name: "users", scope: !1, file: !1, line: 200, type: !3, scopeLine: 200, spFlags: DISPFlagDefinition, unit: !0)
!401 = !DILocation(line: 201, column: 3, scope: !400)
!500 = distinct !DISubprogram(name: "apply<int>", scope: !1, file: !1, line: 500, type: !3, scopeLine: 500, spFlags: DISPFlagDefinition, unit: !0)
!501 = !DILocation(line: 501, column: 3, scope: !500)
!303 = !DIFile(filename: "/Applications/Xcode.app/SDKs/MacOSX.sdk/usr/include/sys/resource.h", directory: "/")
!304 = !DIFile(filename: "/Applications/Xcode.app/SDKs/MacOSX.sdk/usr/include/c++/v1/deque", directory: "/")
!305 = !DIFile(filename: "user.h", directory: "/src")
!300 = !DISubprogram(name: "sys_fn", scope: !303, file: !303, line: 1, type: !3, spFlags: 0)
!301 = !DISubprogram(name: "libcxx_fn", scope: !304, file: !304, line: 1, type: !3, spFlags: 0)
!302 = !DISubprogram(name: "user_decl", scope: !305, file: !305, line: 1, type: !3, spFlags: 0)
!90 = distinct !DISubprogram(name: "helper", scope: !4, file: !4, line: 3, type: !3, scopeLine: 3, spFlags: DISPFlagDefinition, unit: !0)
!91 = !DILocation(line: 5, column: 7, scope: !90, inlinedAt: !92)
!92 = !DILocation(line: 31, column: 3, scope: !14)
