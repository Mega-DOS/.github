# Offline fixtures for the management commands. No GitHub account or network needed.
# MIT, co-authored by Mega-DOS contributors and OpenAI Codex.
require "minitest/autorun"
require_relative "repos/cli"
require_relative "check"

class SampleHost
  include MegaDOS
  attr_reader :files, :meta, :labels, :writes, :modes, :rules
  attr_accessor :head, :deny, :reporting, :truncated, :existing, :ignore, :reject

  def initialize
    @head, @existing, @truncated, @reporting = "original", true, false, true
    @meta = SETTINGS.merge("id" => 25, "name" => "Example", "full_name" => "#{ORG}/Example",
                           "archived" => false, "fork" => false, "description" => "Fixture")
    @files = MegaDOS.initial_files("Example", type: "software", description: "Fixture")
    @labels = LABELS.map(&:dup)
    @rules = [RULES.merge("id" => 10)]
    @modes, @writes = {}, []
  end

  def get(path)
    raise Error, "HTTP 403" if deny && path.end_with?(deny)
    case path
    when "repos/Mega-DOS/Example" then meta.dup
    when %r{/private-vulnerability-reporting$} then {"enabled" => reporting}
    when %r{/git/ref/heads/} then {"object" => {"sha" => head}}
    when %r{/git/trees/}
      entries = files.keys.map { |key| {"path" => key, "mode" => modes.fetch(key, "100644"), "sha" => key} }
      {"tree" => entries, "truncated" => truncated, "sha" => "snapshot"}
    when %r{/git/blobs/(.*)}
      {"encoding" => "base64", "content" => Base64.strict_encode64(files.fetch(Regexp.last_match(1)))}
    when %r{/rulesets/10$} then rules.first
    else raise "Unexpected read #{path}"
    end
  end

  def list(path)
    case path
    when "orgs/Mega-DOS/repos?type=all" then existing ? [meta] : []
    when %r{/labels$} then labels
    when %r{/rulesets\?} then rules
    when %r{/rules/branches/} then rules.flat_map { |r| r["rules"] }
    else raise "Unexpected list #{path}"
    end
  end

  def write(method, path, body = nil)
    @writes << [method, path, body]
    raise Error, "Write rejected" if reject && path.end_with?(reject)
    return if ignore && path.end_with?(ignore)
    case [method, path.sub("repos/Mega-DOS/Example", "repo")]
    when ["POST", "orgs/Mega-DOS/repos"]
      raise "Already exists" if existing
      @existing = true
      @meta.merge!(body)
    when ["PATCH", "repo"] then @meta.merge!(body)
    when ["POST", "repo/labels"] then @labels << body
    when ["PATCH", "repo/labels/good%20first%20issue"]
      @labels.find { |label| label["name"] == "good first issue" }.merge!(body)
    when ["PUT", "repo/private-vulnerability-reporting"] then @reporting = true
    when ["POST", "repo/rulesets"] then @rules << body.merge("id" => 10)
    when ["POST", "repo/git/trees"]
      raise "Missing base" unless body["base_tree"] == "snapshot"
      @pending = body.fetch("tree")
      {"sha" => "tree"}
    when ["POST", "repo/git/commits"]
      raise "Wrong parent" unless body["parents"] == [head] && body["message"].include?(CREDIT)
      {"sha" => "next"}
    when ["PATCH", "repo/git/refs/heads/main"]
      raise "Unsafe push" unless body["force"] == false
      @pending.each { |entry| files[entry["path"]] = entry.fetch("content") }
      @head = body.fetch("sha")
    else raise "Unexpected write #{method} #{path}"
    end
  end
end

class ManagementTest < Minitest::Test
  include MegaDOS

  def setup
    @host = SampleHost.new
  end

  def run_json(command, *args, code: 0)
    output, = capture_io do
      assert_equal code, CLI.new(command, @host).run(["--json", *args])
    end
    JSON.parse(output)
  end

  def preview(*args)
    run_json("sync-repos", "Example", *args)
  end

  def test_read_only_and_bad_targets
    assert_raises(Error) { GitHub.new.write("POST", "orgs/Mega-DOS/repos") }
    assert_equal "Example", run_json("audit-repos").fetch("repositories").first["name"]
    run_json("audit-repos", "--apply", "x", code: 2)
    run_json("sync-repos", "--apply", "x", code: 2)
    run_json("sync-repos", "Other/Example", code: 2)
    run_json("sync-repos", "Example", "--only", "typo", code: 2)
    run_json("sync-repos", "Example", "example", code: 2)
    run_json("new-repo", "example", "--type", "software", "--description", "Taken", code: 2)
    assert_empty @host.writes
  end

  def test_selective_apply_settings_labels_and_idempotence
    @host.meta["homepage"] = nil
    @host.meta["has_discussions"] = true
    @host.labels.shift
    @host.labels.find { |row| row["name"] == "good first issue" }["color"] = "ffffff"
    @host.labels << {"name" => "local"}
    @host.reporting = false
    @host.rules.clear
    run_json("audit-repos", code: 1)
    args = ["--only", "labels,reporting"]
    plan = preview(*args)
    assert_empty @host.writes
    assert_equal 3, plan["repositories"][0]["selected"].size
    result = preview(*args, "--apply", plan["plan_id"])
    assert_equal 3, result["repositories"][0]["items"].count { |i| i["status"] == "applied" }
    assert_nil preview(*args)["plan_id"]
    assert_nil @host.meta["homepage"]
    assert_empty @host.rules
    assert @host.reporting
    assert_includes @host.labels, {"name" => "local"}
    preview("--apply", preview["plan_id"])
    assert_nil preview["plan_id"]
    assert_equal SETTINGS["homepage"], @host.meta["homepage"]
    assert @host.meta["has_discussions"]
    assert_equal 1, @host.rules.size
  end

  def test_stale_plans_and_retargeting
    @host.files.delete(CALLER)
    plan = preview
    @host.head = "advanced"
    run_json("sync-repos", "Example", "--apply", plan["plan_id"], code: 2)
    before = Audit.new(@host, "Example").run
    @host.meta["id"] = 77
    job = Sync.new(@host, before, Audit::GROUPS)
    job.apply
    assert_equal "failed", job.selected.first["status"]
    assert_empty @host.writes
  end

  def test_missing_access_and_incomplete_trees_block_writes
    @host.files.delete(CALLER)
    @host.deny = "private-vulnerability-reporting"
    report = run_json("sync-repos", code: 2)
    assert_nil report["plan_id"]
    assert report["repositories"][0]["items"].any? { |row| row["status"] == "unknown" && row["note"].include?("403") }
    @host.deny = nil
    @host.truncated = true
    assert_nil run_json("sync-repos", code: 2)["plan_id"]
    assert_empty @host.writes
  end

  def test_preserves_overrides_and_explicit_exceptions
    @host.files[".github/ISSUE_TEMPLATE/config.yml"] = "blank_issues_enabled: true\n"
    @host.files[POLICY] = JSON.generate("exceptions" => {"reporting" => "Private channel managed elsewhere"})
    @host.files["docs/agents/issue-tracker.md"] = "Distinct local workflow\n"
    @host.reporting = false
    plan = preview
    assert_nil plan["plan_id"]
    rows = plan["repositories"][0]["items"]
    assert_equal 1, rows.count { |row| row["status"] == "exception" }
    assert_equal 2, rows.count { |row| row["status"] == "review" }
    @host.files[POLICY] = '{"exceptions":{"reporting":""}}'
    run_json("audit-repos", code: 2)
    assert_empty @host.writes
  end

  def test_restricted_scope_and_no_overwrites
    @host.meta["visibility"] = "private"
    @host.files.delete(CALLER)
    assert_nil preview["plan_id"]
    @host.meta["visibility"] = "public"
    @host.files[CALLER] = "name: My own workflow\n"
    @host.files["AGENTS.md"] = "Local guidance only\n"
    @host.rules[0]["bypass_actors"] = [{"actor_id" => 4}]
    assert_nil preview["plan_id"]
    @host.modes["AGENTS.md"] = "120000"
    @host.files["AGENTS.md"] = "../elsewhere"
    run_json("audit-repos", code: 2)
    assert_empty @host.writes
  end

  def test_skill_locks_are_outside_the_managed_files
    path = "skills-lock.json"
    @host.files.delete(path)
    assert_nil preview("--only", "files")["plan_id"]
    @host.files[path] = "{}\n"
    report = run_json("audit-repos")
    refute report["repositories"][0]["items"].any? { |item| item["key"] == "files:#{path}" }
    assert_empty @host.writes
  end

  def test_single_commit_preserves_symlink_and_local_text
    target = "docs/agents/AGENTS.md"
    @host.modes["AGENTS.md"] = "120000"
    @host.files["AGENTS.md"] = target
    @host.files[target] = "Introduction\n#{MegaDOS.shared_block(target).sub('Agent skills', 'Old guidance')}\nLocal instructions\n"
    @host.files.delete(CALLER)
    @host.files.delete("docs/agents/issue-tracker.md")
    @host.files["docs/agents/triage-labels.md"] = @host.files["docs/agents/triage-labels.md"].split("\n\nUse one triage label").first + "\n"
    plan = preview
    assert_equal 4, plan["repositories"][0]["selected"].size
    preview("--apply", plan["plan_id"])
    assert_equal 3, @host.writes.size
    assert_equal target, @host.files["AGENTS.md"]
    assert_equal "Introduction\n#{MegaDOS.shared_block(target)}\nLocal instructions\n", @host.files[target]
    assert_nil preview["plan_id"]
  end

  def test_server_failure_and_silent_noop_are_reported
    @host.reporting = false
    @host.labels.shift
    @host.reject = "labels"
    @host.ignore = "private-vulnerability-reporting"
    result = run_json("sync-repos", "Example", "--apply", preview["plan_id"], code: 2)
    assert_equal 2, result["repositories"][0]["items"].count { |row| row["status"] == "failed" }
  end

  def test_new_repo_preview_variants
    @host.existing = false
    TYPES.each do |type|
      result = run_json("new-repo", "Example", "--type", type, "--description", "Fixture")
      files = result["plan"]["files"]
      assert_equal 7, files.size
      refute files.key?("skills-lock.json")
      assert files.key?(type == "design" ? "LICENSE.txt" : "LICENSE")
      assert_match(/shared-checks.yml@[0-9a-f]{40}/, files.fetch(CALLER))
      refute files.key?("CONTRIBUTING.md")
      run_json("new-repo", "Example", "--type", type, "--description", "Changed", "--apply", result["plan_id"], code: 2)
    end
    assert_empty @host.writes
  end

  def test_renames_protect_incoming_links_even_if_case_changes
    @host.existing = false
    JSON.parse(ROOT.join("standards/renames.json").read).each do |former, destination|
      result = run_json("new-repo", former.upcase, "--type", "software", "--description", "Old name", code: 2)
      assert_includes result["error"], "Mega-DOS/#{destination}"
    end
    assert_empty @host.writes
  end

  def creation_job
    @host.existing = false
    @host.reporting = false
    @host.rules.clear
    @host.labels.shift
    job = NewRepo.new(@host, "Example", type: "software", description: "Fixture")
    job.define_singleton_method(:prepare) do |directory|
      git(directory, "init", "--quiet", "--initial-branch=main")
      git(directory, "config", "user.name", "Test Author")
      git(directory, "config", "user.email", "author@example.invalid")
      git(directory, "config", "commit.gpgsign", "false")
      super(directory)
    end
    job
  end

  def test_failed_push_leaves_a_recoverable_commit_and_no_second_creation
    job = creation_job
    job.define_singleton_method(:publish) { |_| raise MegaDOS::Error, "Push failed" }
    Dir.mktmpdir do |dir|
      original = ENV["TMPDIR"]
      ENV["TMPDIR"] = dir
      error = assert_raises(Error) { job.apply }
      assert_includes error.message, "created and left in place"
      bundle = Dir.glob(File.join(dir, "*", "Example.bundle")).fetch(0)
      assert_includes error.message, bundle
      assert system("git", "clone", "-q", "-b", "main", bundle, File.join(dir, "clone"))
      assert_equal job.plan["files"]["README.md"], File.read(File.join(dir, "clone", "README.md"))
      run_json("new-repo", "Example", "--type", "software", "--description", "Fixture", code: 2)
      assert_equal 1, @host.writes.size
    ensure
      ENV["TMPDIR"] = original
    end
  end

  def test_creation_pushes_the_exact_reviewed_tree_to_a_disposable_remote
    job = creation_job
    Dir.mktmpdir do |dir|
      remote = File.join(dir, "remote.git")
      assert system("git", "init", "--bare", "-q", "--initial-branch=main", remote)
      job.define_singleton_method(:publish) do |directory|
        git(directory, "push", remote, "HEAD:refs/heads/main")
        @api.head = git(directory, "rev-parse", "HEAD")
      end
      result = job.apply
      clone = File.join(dir, "clone")
      assert system("git", "clone", "-q", remote, clone)
      assert_empty RepositoryCheck.new(clone).run
      assert_equal result["initial_commit"], Open3.capture2("git", "-C", clone, "rev-parse", "HEAD").first.strip
      assert_equal job.plan["files"].keys.sort, Open3.capture2("git", "-C", clone, "ls-files").first.lines.map(&:chomp)
      job.plan["files"].each { |path, contents| assert_equal contents, File.read(File.join(clone, path)) }
      assert_includes Open3.capture2("git", "-C", clone, "log", "-1", "--format=%B").first, CREDIT
      assert_empty Audit.new(@host, "Example").run.changes
    end
  end
end
