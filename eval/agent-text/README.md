# Agent-text eval

**Status:** stopped by the repository owner before completion (2026-12-12). No prune decision comes from it.

This folder holds the blinded ablation eval of decision [0036](../../docs/decisions/0036-enforce-rules-as-code-prune-text-by-eval.md): the harness (`harness/`), tasks (`tasks/`), hidden probes (`probes/`), the claim inventory (`inventory.md`), the pre-registration (`preregistration.md`) and the labelled pilot from the old base (`results/pilot/`, excluded from any decision).

- The owner stopped the eval before the 18 runs on the rebased base finished. No more replicate or judge runs are made.
- The results of the runs that did finish were lost: they lived only in a temporary folder that was cleaned before they were committed. There is no `scorecard.md`.
- Nothing is pruned or deleted on the strength of this eval.
- The eval is to be **rerun after build wave 2**, with real build tasks in place of the tasks here. The pre-registration is then amended for the new base and tasks before the first run.
