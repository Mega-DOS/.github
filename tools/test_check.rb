# tools/test_check.rb exercises the portable checks and the published defaults.
# MIT, co-authored by Mega-DOS contributors and OpenAI Codex.
require "minitest/autorun"
require "tmpdir"
require_relative "check"

class RepositoryCheckTest < Minitest::Test
  def fixture
    Dir.mktmpdir do |directory|
      root = Pathname.new(directory)
      root.join("docs/agents").mkpath
      %w[LICENSE docs/agents/AGENTS.md docs/agents/issue-tracker.md docs/agents/triage-labels.md].each do |name|
        root.join(name).write("Example\n")
      end
      root.join("AGENTS.md").make_symlink("docs/agents/AGENTS.md")
      root.join("skills-lock.json").write("{}\n")
      root.join("docs/README.md").write("[guide](agents/AGENTS.md#usage) and [folder](agents)\n")
      assert system("git", "init", "-q", directory)
      assert system("git", "-C", directory, "add", "-f", ".")
      yield root
    end
  end

  def test_readme_in_docs_and_local_symlink
    fixture { |root| assert_empty RepositoryCheck.new(root).run }
  end

  def test_rejects_bad_input_and_links_to_untracked_files
    fixture do |root|
      root.join("docs/README.md").write("[missing](draft.md)  \n~~~\n[example](sample)\n~~~\n")
      root.join("skills-lock.json").write("{")
      root.join("bad.yml").write("name: [\n")
      root.join("duplicate.yml").write("settings:\n  name: one\n  name: two\n")
      assert system("git", "-C", root.to_s, "add", "-f", "bad.yml", "duplicate.yml")
      root.join("docs/draft.md").write("Local only\n")
      root.join("LICENSE").delete
      errors = RepositoryCheck.new(root).run.join("\n")
      %w[draft.md skills-lock.json bad.yml LICENSE].each { |name| assert_includes errors, name }
      assert_includes errors, "trailing whitespace"
      assert_includes errors, "missing final newline"
      assert_includes errors, "duplicate key name"
      refute_includes errors, "sample"
    end
  end
end

class StandardsTest < Minitest::Test
  ROOT = Pathname.new(__dir__).parent
  FORMS = ROOT.join(".github/ISSUE_TEMPLATE")

  def test_forms_and_labels
    labels = JSON.parse(ROOT.join("standards/labels.json").read)
    names = labels.map { |item| item.fetch("name") }
    assert_equal 14, names.length
    assert_equal names.uniq, names
    labels.each { |item| assert_match(/\A[0-9a-f]{6}\z/i, item.fetch("color")) }
    assert_equal true, Psych.safe_load(FORMS.join("config.yml").read).fetch("blank_issues_enabled")
    categories = FORMS.children.reject { |path| path.basename.to_s == "config.yml" }.map do |path|
      form = Psych.safe_load(path.read)
      assigned = form.fetch("labels")
      assert_includes assigned, "needs-triage"
      assert_empty assigned - names
      fields = form.fetch("body").reject { |field| field.fetch("type") == "markdown" }
      ids = fields.map { |field| field.fetch("id") }
      assert_equal ids.uniq, ids
      assert_equal 1, fields.count { |field| field.dig("validations", "required") == true }
      assert_equal 2, assigned.length
      (assigned - ["needs-triage"]).first
    end
    assert_equal %w[bug documentation enhancement question], categories.sort
  end

  def test_maintenance_defaults
    repo = JSON.parse(ROOT.join("standards/repository.json").read)
    assert_equal "main", repo.fetch("default_branch")
    assert repo.fetch("has_issues")
    rules = JSON.parse(ROOT.join("standards/main-rules.json").read)
    assert_equal "active", rules.fetch("enforcement")
    assert_equal ["~DEFAULT_BRANCH"], rules.dig("conditions", "ref_name", "include")
    assert_equal %w[deletion non_fast_forward], rules.fetch("rules").map { |rule| rule.fetch("type") }.sort
  end
end
