//===- CorrelatedValuePropagation.h -----------------------------*- C++ -*-===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//

#ifndef LLVM_TRANSFORMS_SCALAR_CORRELATEDVALUEPROPAGATION_H
#define LLVM_TRANSFORMS_SCALAR_CORRELATEDVALUEPROPAGATION_H

#include "llvm/IR/PassManager.h"

namespace llvm {

class Function;

struct CorrelatedValuePropagationPass
    : OptionalPassInfoMixin<CorrelatedValuePropagationPass> {
  /// Set \p ReportKeptChecks to false for a run that ConstraintElimination
  /// follows: it removes checks that this run cannot, so a missed-remark
  /// about one of them would be wrong about the final code.
  explicit CorrelatedValuePropagationPass(bool ReportKeptChecks = true)
      : ReportKeptChecks(ReportKeptChecks) {}

  LLVM_ABI PreservedAnalyses run(Function &F, FunctionAnalysisManager &AM);
  LLVM_ABI void
  printPipeline(raw_ostream &OS,
                function_ref<StringRef(StringRef)> MapClassName2PassName);

private:
  /// Whether to report each run-time check this run does not remove.
  bool ReportKeptChecks;
};

} // end namespace llvm

#endif // LLVM_TRANSFORMS_SCALAR_CORRELATEDVALUEPROPAGATION_H
