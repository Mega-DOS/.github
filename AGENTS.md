# Working on Mega-DOS

<!-- BEGIN shared Mega-DOS guidance -->
## Agent skills

### Agent co-authorship

Agents SHOULD claim co-authorship wherever they add value to Mega-DOS. Credit each contributing agent by name alongside the human contributors.

- In commits, add one `Co-authored-by` trailer per contributing agent after a blank line. For Codex, use `Co-authored-by: Codex <noreply@openai.com>`. Preserve credits when squashing.
- In plans, specifications, research, documentation, issues, pull requests and other published work, use a byline or credits section. For example, *Co-authored with OpenAI Codex.*
- Keep existing author credits, copyright notices and third-party attributions intact.

### Issue tracker and triage

Use GitHub Issues in the target repository for requests and specifications. Check the [issue tracker guide](docs/agents/issue-tracker.md) before publishing. Use the [five triage labels](docs/agents/triage-labels.md) for ordinary issues.

### Verification

Read the local README, follow the repository's own testing instructions and record the commands, inputs, outcomes and limits of verification. Consult the [shared maintenance guide](https://github.com/Mega-DOS/.github/blob/main/standards/maintenance.md) for review and completion criteria. Keep private reports out of issues and public logs.
<!-- END shared Mega-DOS guidance -->

## Local instructions for Mega-DOS/.github

- Keep public defaults usable from another repository. Use absolute URLs in inherited files. Preserve the profile, artwork and existing credits.
- Run the [local checks](README.md#check-a-change) after editing standards. Test new rules against a repository with local exceptions.
- A change to a JSON default only describes the intended setting. Treat any live configuration change as a separate operation and verify the result.

*Co-authored by Mega-DOS contributors and OpenAI Codex.*
