# Contributing to Mega-DOS

If a step in the manual cost you an afternoon, tell us where. The sentence you needed and the one you actually read make a useful report, even if you eventually got the machine to boot.

## Start with an issue

[Find the right tracker](https://github.com/Mega-DOS/.github/blob/main/SUPPORT.md) and look for an existing discussion. For a substantial change, describe the problem and the approach you want to try before investing in the implementation. Wait for agreement on the scope. A pull request is welcome once we agree on the work. A typo, broken link or similarly small correction can go straight to a pull request.

Follow the [code of conduct](https://github.com/Mega-DOS/.github/blob/main/CODE_OF_CONDUCT.md). Keep security reports private. Follow the [reporting instructions](https://github.com/Mega-DOS/.github/blob/main/SECURITY.md). Remove personal information and credentials from public examples.

## Make the change easy to review

1. Read the repository README and any local `AGENTS.md` instructions. Keep changes focused on one problem. A short-lived branch is useful for an experiment or an outside contribution.
2. Explain the behavior someone can observe. For a bug, show what failed before and what now passes. For a design, give a concrete case that distinguishes your proposal from the alternatives.
3. Run the relevant checks in that repository. Record commands, inputs, versions and results. Say what remains untested. Update examples and documentation that the change affects.
4. Link the issue and any related work across repositories. Call out ordering constraints and changes to an interface, disk format, build input or recovery path. Include an example of what happens on failure.

Write a short imperative commit subject such as “Keep the previous output after a failed assembly”. Explain consequential choices in the body. See [how maintainers review and close work](https://github.com/Mega-DOS/.github/blob/main/standards/maintenance.md).

## People, tools and credit

AI-assisted contributions are welcome. A human contributor takes responsibility for the submission, understands it and can explain the evidence. The same checks apply regardless of who wrote it. Identify substantive assistance, including review, accurately.

Credit each contributing agent by name. Include a separate `Co-authored-by` trailer for each co-author after a blank line in the commit message. Preserve those trailers when squashing. For example, when Codex contributed, use the following trailer.

```text
Co-authored-by: Codex <noreply@openai.com>
```

Use a byline or credits in published work, including issues and pull requests. Distinguish a reviewer from an author. Preserve existing credits, copyright notices and third-party attribution.

## Permission to contribute

Submit material you have permission to contribute under the terms of the affected files. Identify third-party sources, their licenses and any changes. Check the destination repository's license and credits before importing anything. New original software normally uses MIT and original design and research material normally uses CC BY 4.0. Existing terms and documented exceptions take precedence. We require neither a separate contributor agreement nor a signed-off-by trailer.

*Co-authored by Mega-DOS contributors and OpenAI Codex.*
