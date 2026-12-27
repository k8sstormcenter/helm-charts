# One rule source with thin overlays — Proposal

**Status**: proposal, no code. Staged: templates first, rules second.

## Problem

Several `default-rules` sets are hand-kept and drift apart: the bob-daemon chart, the SOC chart, and the shoot extension's own learn-only rule file. A 33-rule comparison of the bob and SOC sets found 30 identical and 3 divergent:

- **R0002** — bob: by-program, no flags, `enabled: false`; SOC: path plus write flags, `enabled: true`.
- **R0006** — bob: `cp.was_path_opened_with_suffix_by` (per program); SOC: `cp.was_path_opened_with_suffix` (no program).
- **R1030** — bob: excludes 8 benign io_uring opcodes; SOC: fires on every operation (`true`).

R0002 and R0006 are accidental drift (they should converge — on the per-program-with-flags form, enabled). R1030 is a legitimate policy difference (SOC wants every opcode for kill-chain completeness; bob wants a tuned, quieter set). The drift is silent — it is only found by comparing the files by hand.

## Proposal

One canonical rule source plus thin per-distribution overlays.

- **Canonical source** — each rule body once: id, expression (or named variants), message, severity, MITRE, `profileDependency`, `uniqueId`, tags.
- **Named variants** — where a rule legitimately differs, the canonical source carries both forms under names (e.g. R0002: `by-program-with-flags` vs `by-flags`; R1030: `tuned-opcodes` vs `all-opcodes`). A distribution picks a name; it never re-writes a body.
- **Overlay** (one per distribution: bob, SOC, extension) — a small declarative file that only: (a) enables/disables rules, (b) selects a named variant, (c) sets parameters (the R1030 opcode list), (d) scopes bindings and namespaces (the extension's learn-only namespaces and `denyAllAlertsOnOpens`). No rule bodies live in overlays.
- **Generation** — a generator under `hack/` (sibling to `rulelint`) renders each chart's `default-rules.yaml` from canonical + overlay at build time. The charts stop hand-keeping `default-rules.yaml`.
- **Drift guard** — the binding/rule consistency test added in the rulelint (#20) extends to assert `generated == canonical + overlay`, so any hand-edit or divergence fails CI.

## Two possible homes

1. **sbob-go** owns the canonical bodies and variants (it already owns the rule-id `Catalogue`) and generates each set; or
2. **one chart** owns `default-rules.yaml` and the others consume it as a dependency (what #23 begins for the templates) plus a values overlay.

## Staging — templates first

1. **Templates.** The SOC chart and the extension consume the bob-daemon chart as a dependency instead of their own template copies. #23 is step one here (about 3,600 lines less in the extension).
2. **Rules.** Introduce the canonical source and the overlays; migrate the bob, SOC and extension rule sets onto overlays; wire the generator and the drift guard. The extension's separate learn-only rule file becomes an overlay (learn-only namespaces + `denyAllAlertsOnOpens`), not a third copy.

## Triage to do first

Classify every current divergence as intentional (→ named variant or parameter) or accidental (→ converge to one body). Known today: R0002 and R0006 converge on the per-program-with-flags form, enabled; R1030 becomes a parameterised opcode list.

## Effort

Medium-large, staged. Step one is the direction #23 already takes. Step two is the generator, the overlay schema and the migration; the drift guard reuses the rulelint test harness.
