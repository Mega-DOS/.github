# Maintaining Mega-DOS repositories

Run these commands from a reviewed checkout of [Mega-DOS/.github](https://github.com/Mega-DOS/.github). They use Ruby 2.6 or newer, Git with `init --initial-branch`, `diff` and [GitHub CLI](https://cli.github.com/manual/gh_api) with `--paginate --slurp`. Use `gh auth status --hostname github.com` to check your active account. Repository names are bare names in Mega-DOS on github.com. The current directory's remote never selects the target.

## Update a checkout after a rename

Use the names [Core](https://github.com/Mega-DOS/Core), [Design](https://github.com/Mega-DOS/Design) and [Website](https://github.com/Mega-DOS/Website). Check `git remote -v` first. If `origin` points to the former Core repository, run the following commands inside that checkout. Substitute the appropriate repository name for the other two. Keep a personal fork as `origin` if that is how you work.

```sh
git remote set-url origin https://github.com/Mega-DOS/Core.git
git ls-remote --exit-code origin refs/heads/main
```

GitHub [redirects existing repository links](https://docs.github.com/en/repositories/creating-and-managing-repositories/renaming-a-repository). Reusing an old name would break those redirects. The [rename list](../standards/renames.json) keeps those names out of `new-repo`. The [website](https://mega-dos.dev/) keeps its custom domain. Use `MD_DESIGN` and `MD_CORE` to point the website build at existing local folders.

## Inspect the organization

```sh
tools/audit-repos
tools/audit-repos Core Design --verbose
tools/audit-repos --json > audit.json
```

With no names, the commands examine all organization repositories visible to your account. The audit only uses GET requests. It reads the default branch at a specific commit, so local edits in other checkouts have no effect. It compares [settings](../standards/repository.json), [labels](../standards/labels.json), effective GitHub rules, the [named ruleset](../standards/main-rules.json), private vulnerability reporting, local guidance and workflow callers. It checks for community file overrides and for the presence of a README and license. Review their substance, repository-specific tests and any classic branch protections separately. A workflow reference check covers ordinary single-line `uses` entries.

| Status | Meaning |
| --- | --- |
| `ok` | The observed value meets the check. Use `--verbose` for each result. |
| `change` | A proposed change. Sync selects only eligible targets and groups. |
| `review` | A human should decide how to reconcile this difference. The command keeps it. |
| `extra` | A local label or additional rule stays in place. |
| `exception` | The repository has documented its reason for an exception. |
| `unknown` | Missing access, incomplete Git data or unreadable configuration prevented a check. No writes to this repository. |

Audit exits 0 for a clean report, 1 for proposed changes or review items and 2 for an incomplete audit or error. Sync and creation exit 0 for a successful preview or verified application and 2 for errors. Check the result for each repository when an operation partly succeeds. `--json` includes the underlying item keys and proposed file contents. Keep reports containing nonpublic repository information private.

## Preview and apply selected changes

```sh
tools/sync-repos --all
tools/sync-repos Core Design --only checks,files
```

Read the unified diffs. To approve the second preview, repeat that command with `--apply PLAN_ID`, replacing `PLAN_ID` with the ID it printed. Applying requires explicit names or `--all`. The command recomputes the plan. A changed selection, target identity, changed target revision or different proposed edit invalidates the approval. A plan ID identifies a preview. GitHub still enforces the signed-in user's permissions. Use an account with the rights needed for the selected operations, including workflow edits if applicable.

| Group for `--only` | What sync can do |
| --- | --- |
| `settings` | Fill an empty homepage and enable Issues, squash merging or merge commits. Leave customized homepages, Discussions, visibility and branch names alone. |
| `labels` | Create missing standard labels and align shared colors and descriptions. Keep extra labels. |
| `reporting` | Enable private vulnerability reporting. |
| `rules` | Add the default ruleset if protection is missing and the named ruleset is absent. Preserve existing rulesets and bypass lists. |
| `files` | Add missing agent guidance, issue and triage guides or skills lock. Extend the known earlier triage table. Update only the marked shared section of an existing agent guide. |
| `checks` | Add the [pinned caller](../standards/common-checks.yml) or refresh its pin when the surrounding file still matches. Keep custom workflows for review. |
| `community` | Report local overrides. No writes. |

All groups are included by default. The human report marks unselected changes as skipped. The JSON report lists selected keys separately. Only active public, non-fork repositories on `main` are eligible. The tools have no delete, visibility-change, permission-change or force-push operation.

Keep local guidance outside the shared markers. The Core symlink to `docs/agents/AGENTS.md` stays in place and links resolve from its target. Review older unmarked guides by hand. Keep local domain and build instructions, credits and architecture guidance during adoption. For a deliberate exception, commit a file named `.github/mega-dos.json` in the owning repository with exact audit keys and reasons. For example, a project with its own support channel could use this content.

```json
{
  "exceptions": {
    "community:support": "Hardware bring-up questions go to the board maintainers."
  }
}
```

An unreadable policy blocks writes. Unknown keys are reported for review. GitHub settings changes are separate requests. Sync batches file changes into one commit based on the inspected tree and [advances the branch without force](https://docs.github.com/en/rest/git/refs#update-a-reference). It reads back results and reports `applied` or `failed` for each selection. There is no cross-repository transaction. If anything fails or a branch advances, audit again and preview the remaining work.

## Start a repository

```sh
tools/new-repo Example --type software --description "Example Mega-DOS utility." --verbose
```

The preview shows the public destination, settings, fourteen shared labels, rules and file list. Use `--verbose` for file contents or `--json` for the full plan. Use `--build` and `--test` to supply project-specific README text when instructions exist. Otherwise the initial README describes the available common checks and outstanding build and test work.

Choose `software` or `website` for the MIT baseline, or `design` for the CC BY 4.0 baseline. Both license texts are sourced from this repository. Each project gets a README, license, Git ignores, shared agent section and local guidance, two agent guides, skills lock and pinned checks workflow. GitHub supplies the community files. The website option creates the standards baseline only. Set up the site generator and deployment separately.

To create the approved repository, repeat the preview command with `--apply PLAN_ID`. The command prepares and checks the first commit locally using your Git identity. It creates a public repository, pushes `main`, fills any missing settings, labels, rules and reporting, then verifies the branch and configuration. A name collision stops creation. Existing repositories are never adopted by this command.

If the initial push fails, the command leaves the repository in place and reports a temporary Git bundle path. Save the bundle, inspect the remote and resolve the cause of the failure. To inspect the initial commit, use `git clone -b main PATH_TO_BUNDLE recovery`. After recovering the push, run an audit and preview any remaining settings changes. The tools never delete a partially created repository.

*Co-authored by Mega-DOS contributors and OpenAI Codex.*
