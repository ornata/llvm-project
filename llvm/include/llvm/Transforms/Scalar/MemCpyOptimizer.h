//===- MemCpyOptimizer.h - memcpy optimization ------------------*- C++ -*-===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//
//
// This pass performs various transformations related to eliminating memcpy
// calls, or transforming sets of stores into memset's.
//
//===----------------------------------------------------------------------===//

#ifndef LLVM_TRANSFORMS_SCALAR_MEMCPYOPTIMIZER_H
#define LLVM_TRANSFORMS_SCALAR_MEMCPYOPTIMIZER_H

#include "llvm/IR/BasicBlock.h"
#include "llvm/IR/PassManager.h"
#include "llvm/Support/Compiler.h"
#include <optional>

namespace llvm {

class AAResults;
class AllocaInst;
class BatchAAResults;
class AssumptionCache;
class CallBase;
class CallInst;
class DominatorTree;
class EarliestEscapeAnalysis;
class Function;
class Instruction;
class LoadInst;
class MemCpyInst;
class MemMoveInst;
class MemorySSA;
class MemorySSAUpdater;
class MemoryUseOrDef;
class MemSetInst;
class MemSetPatternInst;
class OptimizationRemarkEmitter;
class PostDominatorTree;
class StoreInst;
class TargetLibraryInfo;
class TypeSize;
class Value;

class MemCpyOptPass : public OptionalPassInfoMixin<MemCpyOptPass> {
  TargetLibraryInfo *TLI = nullptr;
  AAResults *AA = nullptr;
  AssumptionCache *AC = nullptr;
  DominatorTree *DT = nullptr;
  PostDominatorTree *PDT = nullptr;
  MemorySSA *MSSA = nullptr;
  MemorySSAUpdater *MSSAU = nullptr;
  EarliestEscapeAnalysis *EEA = nullptr;
  OptimizationRemarkEmitter *ORE = nullptr;
  bool ReportMissed = false;

public:
  MemCpyOptPass() = default;

  LLVM_ABI PreservedAnalyses run(Function &F, FunctionAnalysisManager &AM);

private:
  struct CallSlotPlan;
  struct CallSlotQuery;

  /// Whether a call can write its result into the destination of a copy, and
  /// if not, the first check that failed.
  enum class CallSlotResult {
    /// The call can write the destination, and now does.
    Applicable,
    /// Nothing known about the callee or the destination would change this.
    NotApplicable,
    /// The destination may not be writable where the copy is.
    DestNotDereferenceable,
    /// An unwind between the call and the copy could expose the destination.
    DestVisibleOnUnwind,
    /// The destination is less aligned than the source.
    DestNotAligned,
    /// The call may keep a pointer to the source.
    SrcCaptured,
    /// The call may read or write the destination.
    CallMayAccessDest,
  };

  /// Whether a call can read the source of a copy into one of its arguments
  /// directly, and if not, the first check that failed.
  enum class ImmutArgResult {
    /// The call can read the source, and now does.
    Applicable,
    /// Nothing known about the callee would change this.
    NotApplicable,
    /// The call may keep a pointer to the argument.
    ArgCaptured,
    /// The call may write the argument through another pointer.
    ArgMayBeModified,
  };

  // Helper functions
  bool runImpl(Function &F, TargetLibraryInfo *TLI, AAResults *AA,
               AssumptionCache *AC, DominatorTree *DT, PostDominatorTree *PDT,
               MemorySSA *MSSA, OptimizationRemarkEmitter *ORE);
  bool processStore(StoreInst *SI, BasicBlock::iterator &BBI);
  bool processStoreOfLoad(StoreInst *SI, LoadInst *LI, const DataLayout &DL,
                          BasicBlock::iterator &BBI);
  bool processMemSet(MemSetInst *SI, BasicBlock::iterator &BBI);
  bool processMemSetPattern(MemSetPatternInst *MSP, BasicBlock::iterator &BBI);
  bool processMemCpy(MemCpyInst *M, BasicBlock::iterator &BBI);
  bool processMemMove(MemMoveInst *M, BasicBlock::iterator &BBI);
  CallSlotResult performCallSlotOptzn(const CallSlotQuery &Query,
                                      BatchAAResults &BAA);
  static bool isCallSlotLever(CallSlotResult Result);
  static bool lacksCallSlotLever(CallSlotResult Lever, unsigned Assumed,
                                 bool Missing);
  void passedCallSlot(const CallSlotQuery &Slot);
  bool destFactsClearCallSlot(const CallSlotQuery &Replay, BatchAAResults &BAA);
  void passedImmutArgument(CallBase &CB, unsigned ArgNo, MemCpyInst *MDep);
  bool remarkCallSlotKept(const std::optional<CallSlotQuery> &Slot,
                          BatchAAResults &BAA, CallSlotResult Result);
  void rewriteCallSlot(const CallSlotPlan &Plan, Instruction *cpyLoad,
                       Instruction *cpyStore, Value *cpyDest, Value *cpySrc);
  bool processMemCpyMemCpyDependence(MemCpyInst *M, MemCpyInst *MDep,
                                     BatchAAResults &BAA);
  bool processMemSetMemCpyDependence(MemCpyInst *MemCpy, MemSetInst *MemSet,
                                     BatchAAResults &BAA);
  bool performMemCpyToMemSetOptzn(MemCpyInst *MemCpy, MemSetInst *MemSet,
                                  BatchAAResults &BAA);
  bool processByValArgument(CallBase &CB, unsigned ArgNo);
  bool processImmutArgument(CallBase &CB, unsigned ArgNo);
  ImmutArgResult checkImmutArgument(CallBase &CB, unsigned ArgNo,
                                    MemCpyInst *&MDep,
                                    unsigned AssumedLevers = 0);
  bool checkImmutArgumentCopy(CallBase &CB, Value *ImmutArg, AllocaInst *AI,
                              const std::optional<TypeSize> &AllocaSize,
                              MemCpyInst *MDep, MemoryUseOrDef *CallAccess,
                              BatchAAResults &BAA);
  static bool lacksImmutArgLever(ImmutArgResult Lever, unsigned Assumed,
                                 bool Missing);
  bool remarkImmutArgumentKept(CallBase &CB, unsigned ArgNo,
                               ImmutArgResult Result);
  Instruction *tryMergingIntoMemset(Instruction *I, Value *StartPtr,
                                    Value *ByteOrPattern);
  bool moveUp(StoreInst *SI, Instruction *P, const LoadInst *LI);
  bool performStackMoveOptzn(Instruction *Load, Instruction *Store,
                             Value *DestPtr, Value *SrcPtr, TypeSize Size,
                             BatchAAResults &BAA);
  bool isMemMoveMemSetDependency(MemMoveInst *M);

  void eraseInstruction(Instruction *I);
  bool iterateOnFunction(Function &F);
};

} // end namespace llvm

#endif // LLVM_TRANSFORMS_SCALAR_MEMCPYOPTIMIZER_H
