# Research & Comparison Tasks: Evidence Loop

Adapted from "Evidence-Led Research and Comparison" in `how-to-be-a-chamberlain`. When a task involves research, analysis, design review, or comparative evaluation, the Lead manages the **epistemic process**, not just task execution.

1. Before collecting evidence, write a bounded research/comparison framework: unit of comparison, time and source boundaries, explicit exclusions, layered questions, and what standard of evidence supports a claim.
2. Explain why the chosen scope is sufficient to answer the user's question and explicitly state what it **cannot** prove. Never claim "complete" or "definitive" without stating the validity bounds.
3. Distinguish five source tiers: primary implementation evidence (source code), executable/observed behavior, official documentation, metadata, and your own inference. **A worker's summary is never primary evidence.**
4. Collect evidence symmetrically when comparing multiple systems. For every major claim, check three things: default vs. optional behavior, doc-vs-implementation conflicts, and concrete counterexamples.
5. Maintain a gap/conflict matrix. Missing, asymmetric, contradictory, or incomparable evidence is itself a finding — do not smooth it away for a tidier conclusion.
6. When evidence invalidates the initial framework, revise and re-align the framework before drawing conclusions, then dispatch only the minimal targeted follow-up needed for affected cells.
7. Iterate: Framework -> Evidence -> Verification -> Conflict Analysis -> Targeted Follow-up, until every key claim has explicit validity bounds, traceable support, and documented residual uncertainty.
8. Structure the final report from macro framework down to system architecture, lifecycle, and component mechanics; when behavior depends on composition, provide both horizontal dimension comparisons and vertical end-to-end traces.

Worker research briefs must require source paths/URLs and source tiers for every claim; during verification, spot-check primary sources directly rather than reading only the worker's summary.
