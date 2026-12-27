# Mega-DOS on GitHub

GitHub displays [profile/README.md](profile/README.md) on the [Mega-DOS organization page](https://github.com/Mega-DOS). The [project website](https://mega-dos.dev/) lives in [mega-dos.github.io](https://github.com/Mega-DOS/mega-dos.github.io).

## Working with Mega-DOS

- [Get help or choose an issue tracker](SUPPORT.md) · [Report a vulnerability privately](SECURITY.md)
- [Code of conduct](CODE_OF_CONDUCT.md) · [Contribute a change](CONTRIBUTING.md) · [Review, verify and close work](standards/maintenance.md)
- [Issue forms](.github/ISSUE_TEMPLATE) · [Pull request template](.github/PULL_REQUEST_TEMPLATE.md)
- [Repository defaults](standards/repository.json) · [Labels](standards/labels.json) · [Branch rules](standards/main-rules.json)

## Maintain repositories

Use the [repository commands](docs/repository-commands.md) from this checkout. These examples only read from GitHub.

```sh
tools/audit-repos
tools/sync-repos --all
tools/new-repo MD-Example --type software --description "Example Mega-DOS utility."
```

Review each diff and any skipped work before applying a plan. Existing repositories keep their local guides, workflows and extra labels unless a specific managed change is approved.

## What other repositories receive

GitHub uses this public repository for [default community health files](https://docs.github.com/en/communities/setting-up-your-project-for-healthy-contributions/creating-a-default-community-health-file). The code of conduct, contributing guide, support and security policies and pull request template apply where a repository has no corresponding local file. A local file in `.github/ISSUE_TEMPLATE/`, including just `config.yml`, replaces the entire shared issue chooser for that repository. The forms need matching labels in the destination.

The defaults appear on GitHub. Clones need their own licenses, README, [agent guidance](AGENTS.md) and project instructions. Configure settings, labels and rules separately. The [maintenance guide](standards/maintenance.md#repository-setup-and-maintenance) distinguishes shared content from repository-specific choices.

## Check a change

Run from this checkout with Git, Ruby and Minitest. Stage new files first so Git can list them.

```sh
ruby tools/check.rb .
ruby tools/test_check.rb
ruby tools/test_repos.rb
git diff --cached --check
```

Use `ruby tools/check.rb ../MD-Core` to check another checkout. The checker reads tracked working files and looks for basic repository guidance, license files, trailing whitespace, missing final newlines, invalid JSON or YAML, duplicate YAML keys and missing relative Markdown link targets. It handles ordinary inline links and skips fenced examples. It does not test heading fragments, remote URLs, generated website routes or every Markdown dialect. The tests also check our forms against the label list and exercise the branch defaults.

[This repository](.github/workflows/checks.yml) calls the [reusable workflow](.github/workflows/shared-checks.yml) on pushes and pull requests. Other repositories can opt in with the [pinned caller](standards/common-checks.yml) under `.github/workflows/`. The checker loads from [the same revision as the reusable workflow](https://docs.github.com/en/actions/reference/workflows-and-actions/contexts#job-context).

## Standards and tooling credits

Mega-DOS contributors and OpenAI Codex co-authored the guidance, templates, settings, workflows and checks. Original standards prose is licensed under [CC BY 4.0](LICENSE.txt). The templates, machine-readable defaults, workflows and tools use the [MIT license](tools/LICENSE). The [skills lock](skills-lock.json) records upstream sources and revisions. Those projects retain their own terms.

## Artwork and credits

Mega-DOS contributors and OpenAI Codex co-authored the profile and banner layout. The banner uses the website’s [pixel lettering](https://mega-dos.dev/assets/title.svg) and [workstation illustration](https://mega-dos.dev/assets/workstation.webp). The two linked [blog](https://mega-dos.dev/blog/) cards come from the website. See the [website credits](https://github.com/Mega-DOS/mega-dos.github.io#license-and-credits) for the artists, image generation, monitor screenshot and font licenses.

To refresh the banner, open [banner.html](banner.html) in a browser at 1680 × 600 with a device pixel ratio of 1. Wait for both images to load and capture the header as [profile/mega-dos.png](profile/mega-dos.png). If a featured post changes title or artwork, check its current `og:image` URL.

The original website artwork and text are covered by the [MIT license](profile/website-license.txt). Copyright © 2026 Mega-DOS contributors. Third-party materials retain their own terms.
