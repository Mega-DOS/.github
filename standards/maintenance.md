# Maintaining a Mega-DOS repository

Use [Issues](../docs/agents/issue-tracker.md) to agree on substantial work. Put each decision or change in the repository that owns it. An issue should explain what someone can verify when the work is complete. See [Contributing](../CONTRIBUTING.md) for credit, permissions and how to submit work.

## Publishing changes

Trusted maintainers may commit directly to `main`. Use a short-lived branch when a change needs discussion, an experiment may be discarded or several people need to try it together. Names such as `feature/66-program-loader`, `fix/serial-timeout`, `prototype/object-reader`, `research/firmware` and `release/0.1` help readers find the work. Include an issue number when useful. There is no required prefix.

Use an imperative subject. Explain the reason for consequential choices in the commit body and link related issues. Keep useful history with a merge commit or squash a series of small edits into one coherent change. Preserve the credits of everyone who contributed, including agent trailers.

The [branch ruleset](main-rules.json) protects the default branch from deletion and force pushes. It leaves ordinary pushes available. It requires no pull request, approval count, signature or status check. The review expectations below apply equally to direct commits.

## Review and evidence

| Change | Review before relying on the change |
| --- | --- |
| Routine correction or local cleanup | The author checks the diff and verifies the affected behavior or rendered text. |
| Substantial design, interface or implementation | Seek an independent review. Give the reviewer the proposed behavior, constraints and test evidence. |
| Isolation, authority, persistent storage, recovery, ABI or boot | Expect independent technical review. Exercise the failure path explicitly, record what remains intact and retain the evidence with the revision. |

An independent agent can perform technical review. Name the reviewer and record how material findings were handled. The human contributor remains responsible. When review or testing is incomplete, say so and keep unmet acceptance criteria open.

For example, if a failed link must preserve the last usable program, test both a successful replacement and a failed one. Keep the command, inputs, exit status and before-and-after identity of the file. A successful build alone cannot answer the recovery question.

[Common checks](../README.md#check-a-change) are advisory. Investigate failures and explain exceptions. Run the repository's own checks as well. Keep shared checks read-only, pin external actions and reusable workflows to reviewed commits and pass no secrets. Keep publishing in a separate, appropriately authorized job.

## One change across repositories

1. Record a native dependency for each actual blocker. Identify which repository defines the contract, which implements it and which consumes it. Agree on landing order before breaking an interface.
2. Land compatible prerequisites first. For a changed file format, document the rules and update readers before switching writers where older output must still work. Check both accepted and rejected inputs.
3. Test the pieces together. Record exact commit IDs or permanent links for the inputs and results. Use moving links for documentation intended to follow current work. Report any known incompatible combinations.
4. Update the parent issue with the combined result. Keep an integration issue open until the combination works, even if each child passed in isolation.

For example, the [website workflow](https://github.com/Mega-DOS/mega-dos.github.io/blob/main/.github/workflows/site.yml) reads MD-Design and MD-Core. Its hourly check at minute 23 can pick up changes even when the website repository has no new commit. For a change to rendered docs, verify the selected revisions, run `pnpm check` and `pnpm test` with Chromium available and inspect the affected page. Check the Pages deployment before calling a publication complete.

## Closing an issue

- **Implementation.** Meet the acceptance criteria, check successful and failing cases, update tests and affected documentation and push the change. For Core, select the relevant portable tests and guest scenarios. Distinguish host checks, emulation and physical hardware.
- **Design.** Record the decision, rationale, alternatives, consequences and remaining questions in the appropriate specification or decision record. Update the glossary and dependent documents when needed. Link follow-up implementation work.
- **Research and prototypes.** Retain the question, setup, inputs, method, observations, limitations and recommendation. A reproducible negative result can complete the work.
- **Documentation and support.** Check the actual steps, examples and links or give a reproducible answer. Record any remaining defect separately.

Post a closing comment with the result, revision or durable reference, commands and evidence, review where applicable, remaining gaps and credits. Link follow-ups. Then close with the appropriate reason. A local commit alone leaves other contributors unable to reproduce the result.

## Repository setup and maintenance

Start from the [repository defaults](repository.json). Give each repository a clear description and scope, a README, applicable license text and credits, local build and test instructions and a link to the project. Enable private vulnerability reporting and verify it separately. Apply the [14 shared labels](labels.json) and [default branch rules](main-rules.json). Keep local additions such as MD-Design's Wayfinder labels.

Use the marked common section of [AGENTS.md](../AGENTS.md), the [issue guide](../docs/agents/issue-tracker.md), [triage guide](../docs/agents/triage-labels.md) and [skills lock](../skills-lock.json) as the source for local copies. Keep installed skills local. Resolve paths from the actual guide, including a symlink target such as Core's `docs/agents/AGENTS.md`. Preserve local domain and architecture guidance, build instructions, testing requirements, credits and deliberate exceptions. Record an exception with its reason in the owning repository.

Run the [repository commands](../docs/repository-commands.md) from the organization standards checkout.

| Command | Contract |
| --- | --- |
| `audit-repos` | Read only. Compare declared and effective settings, files, overrides and labels. Distinguish missing access from drift. |
| `new-repo` | Preview the target, repository type, files and settings before creating anything. Apply only the approved plan. Verify the result. |
| `sync-repos` | Default to a dry run with per-repository diffs. Preserve additions and documented exceptions. Apply selected changes explicitly and verify each result. |

Review the plan before applying it. Each command reports changes, skips and failures. Destructive operations, changes to existing visibility and changes to permissions require separate authorization and are outside these commands. Editing defaults here does not run a sync.

*Co-authored by Mega-DOS contributors and OpenAI Codex.*
