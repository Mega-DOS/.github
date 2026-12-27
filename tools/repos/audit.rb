# Compare GitHub's effective state with the local standards. No writes here.
# MIT, co-authored by Mega-DOS contributors and OpenAI Codex.
require_relative "standards"

module MegaDOS
  class Audit
    attr_reader :name, :repo, :items, :tree, :id
    GROUPS = %w[settings reporting labels rules files checks community].freeze

    def initialize(api, name)
      @api, @name = api, name
      @repo = "repos/#{ORG}/#{name}"
      @items, @exceptions = [], {}
    end

    def record(key, status, note, before = nil, after = nil)
      if @exceptions.key?(key) && status != "unknown"
        note = "#{@exceptions.fetch(key)} (observed #{status})"
        status = "exception"
      end
      item = {"key" => key, "status" => status, "note" => note}
      item.merge!("before" => before, "after" => after) if status == "change"
      @items << item
    end

    def read(key)
      yield
    rescue Error, KeyError, TypeError, JSON::ParserError => e
      record(key, "unknown", e.message)
    end

    def run
      read("repository") do
        meta = @api.get(@repo)
        raise Error, "Unexpected owner or repository name" unless meta.fetch("full_name") == "#{ORG}/#{@name}"
        @id = meta.fetch("id")
        @branch = meta.fetch("default_branch")
        @eligible = !meta.fetch("archived") && !meta.fetch("fork") &&
                    meta.fetch("visibility") == "public" && @branch == "main"
        record("repository", "review", "Writes disabled for archived, forked, non-public or non-main repositories") unless @eligible
        read("files:inventory") do
          @tree = Tree.new(@api, @repo, @branch)
          load_exceptions
        end
        settings(meta)
        read("reporting") { reporting }
        read("labels") { labels }
        read("rules") { rules }
        if @tree
          read("files") { files }
          read("checks") { workflows }
          read("community") { community }
        end
        (@exceptions.keys - @items.map { |i| i["key"] }).each do |key|
          record("policy:#{key}", "review", "Unused exception for #{key}")
        end
      end
      self
    end

    def writable?
      @eligible && @items.none? { |item| item["status"] == "unknown" }
    end

    def changes(only = GROUPS)
      return [] unless writable?
      @items.select do |item|
        item["status"] == "change" && only.include?(item["key"].split(":").first)
      end
    end

    def report
      {"name" => @name, "id" => @id, "head" => @tree&.head, "items" => @items}
    end

    private

    def load_exceptions
      text = @tree.read(POLICY)
      return unless text
      data = JSON.parse(text)
      unless data.is_a?(Hash) && data.keys == ["exceptions"] && data["exceptions"].is_a?(Hash) &&
             data["exceptions"].all? { |key, why| !key.empty? && why.is_a?(String) && !why.strip.empty? }
        raise Error, "#{POLICY} must contain an exceptions object with a reason for each key"
      end
      @exceptions = data.fetch("exceptions")
    end

    def settings(meta)
      SETTINGS.each do |field, value|
        key = "settings:#{field}"
        unless meta.key?(field)
          record(key, "unknown", "Setting unavailable")
          next
        end
        actual = meta[field]
        if actual == value
          record(key, "ok", value.to_s)
        elsif (field == "homepage" && actual.to_s.empty?) ||
              (%w[has_issues allow_merge_commit allow_squash_merge].include?(field) && actual == false && value == true)
          record(key, "change", "Set #{field}", actual, value)
        else
          record(key, "review", "#{actual.inspect} differs from #{value.inspect}. Keep existing setting")
        end
      end
      description = meta["description"].to_s.strip
      record("settings:description", description.empty? ? "review" : "ok", description.empty? ? "Missing project description" : description)
    end

    def reporting
      value = @api.get("#{@repo}/private-vulnerability-reporting").fetch("enabled")
      raise Error, "Reporting state unavailable" unless [false, true].include?(value)
      record("reporting", value ? "ok" : "change", "Private vulnerability reporting", value, true)
    end

    def labels
      live = @api.list("#{@repo}/labels").map { |label| [label.fetch("name").downcase, label] }.to_h
      LABELS.each do |expected|
        name = expected.fetch("name")
        key = "labels:#{name}"
        actual = live.delete(name.downcase)
        if !actual
          record(key, "change", "Add label", nil, expected)
        elsif actual["name"] != name
          record(key, "review", "Keep local spelling #{actual['name']}")
        elsif actual.fetch("color").casecmp?(expected.fetch("color")) && actual["description"] == expected["description"]
          record(key, "ok", "Matches standard")
        else
          record(key, "change", "Update shared label",
                 actual.slice("name", "color", "description"), expected)
        end
      end
      live.values.each { |label| record("labels:#{label['name']}", "extra", "Keep local label") }
    end

    def rules
      active = @api.list("#{@repo}/rules/branches/#{MegaDOS.segment(@branch)}")
      required = RULES.fetch("rules").map { |r| r.fetch("type") }
      actual = active.map { |r| r.fetch("type") }
      missing = required - actual
      configured = @api.list("#{@repo}/rulesets?includes_parents=false").select { |r| r["name"] == RULES["name"] }
      unless configured.empty?
        rule = @api.get("#{@repo}/rulesets/#{configured.first.fetch('id')}")
        raise Error, "Cannot inspect ruleset bypass list" unless rule.key?("bypass_actors")
        same = RULES.all? do |key, value|
          key == "rules" ? rule.fetch(key).sort_by { |r| r["type"] } == value.sort_by { |r| r["type"] } : rule[key] == value
        end
        record("rules:definition", same ? "ok" : "review", same ? "Matches standard" : "Keep customized ruleset")
      end
      if missing.empty?
        record("rules:main", "ok", "Default branch rejects deletion and force pushes")
      elsif configured.empty?
        record("rules:main", "change", "Add default branch protection", actual, RULES)
      else
        record("rules:main", "review", "Existing ruleset lacks effective #{missing.join(', ')}")
      end
      (actual - required).uniq.each { |type| record("rules:#{type}", "extra", "Keep additional rule") }
    end

    def compare_file(path, desired, key = "files:#{path}")
      parents = Pathname.new(path).ascend.to_a.drop(1).map(&:to_s)
      raise Error, "Non-directory parent for #{path}" if parents.any? { |p| @tree.mode(p) && @tree.mode(p) != "040000" }
      current = @tree.read(path)
      if current == desired
        record(key, "ok", "Matches standard")
      elsif !current
        record(key, "change", "Add file", nil, desired)
      elsif block_given? && (updated = yield(current))
        record(key, "change", "Update shared portion", current, updated)
      else
        record(key, "review", "Keep locally edited content. Compare with the shared source")
      end
    end

    def agents
      path = "AGENTS.md"
      if @tree.mode(path) == "120000"
        path = @tree.read(path, symlink: true)
        raise Error, "Review AGENTS.md symlink target" unless path == "docs/agents/AGENTS.md" && @tree.mode(path)
        record("files:AGENTS.md", "ok", "Follow #{path}")
      end
      current = @tree.read(path)
      return compare_file(path, MegaDOS.agents(@name)) unless current
      block = MegaDOS.shared_block(path)
      unique = current.scan(BLOCK).length == 1 && current.scan("<!-- BEGIN shared").length == 1 &&
               current.scan("<!-- END shared").length == 1
      if unique && current.include?(block)
        record("files:#{path}", "ok", "Shared section matches")
      elsif unique
        compare_file(path, block) { |text| text.sub(BLOCK) { block } }
      else
        record("files:#{path}", "review", "No unique managed section. Preserve local guidance and adapt by hand")
      end
    end

    def files
      [%w[README.md docs/README.md], %w[LICENSE LICENSE.txt LICENSE.md]].each do |paths|
        found = paths.find { |path| %w[100644 100755].include?(@tree.mode(path)) }
        record("files:#{paths.first}", found ? "ok" : "review", found || "Missing #{paths.join(' or ')}")
      end
      read("files:AGENTS.md") { agents }
      GUIDES.each do |path|
        read("files:#{path}") do
          desired = ROOT.join(path).read
          compare_file(path, desired) do |text|
            # Only extend the earlier, identical triage table. Leave other variants intact.
            if path.end_with?("triage-labels.md") && text == desired.split("\n\nUse one triage label").first + "\n"
              desired
            end
          end
        end
      end
    end

    def workflows
      paths = @tree.paths.grep(%r{\A\.github/workflows/[^/]+\.ya?ml\z})
      callers = []
      paths.each do |path|
        text = @tree.read(path)
        uses = text.scan(/^\s*(?:-\s*)?uses:\s*['"]?([^'"\s#]+)/).flatten
        callers << path if uses.any? { |ref| ref.start_with?("#{SHARED}@") || (@name == ".github" && ref == "./.github/workflows/shared-checks.yml") }
        floating = uses.uniq.reject { |ref| ref.start_with?("./") || ref.match?(/@[0-9a-f]{40}\z/i) }
        record("checks:#{path}:pins", "review", "Review unpinned uses #{floating.join(', ')}") unless floating.empty?
      end
      if @name == ".github"
        ok = !callers.empty? && paths.include?(".github/workflows/shared-checks.yml")
        record("checks:source", ok ? "ok" : "review", "Local reusable workflow and caller")
      elsif callers.any? { |path| path != CALLER }
        record("checks:caller", "review", "Keep custom caller in #{callers.join(', ')}")
      else
        desired = MegaDOS.caller_file
        compare_file(CALLER, desired, "checks:#{CALLER}") do |text|
          normalize = ->(s) { s.gsub(/#{Regexp.escape(SHARED)}@[a-f0-9]{40}/, SHARED) }
          desired if normalize.call(text) == normalize.call(desired)
        end
      end
    end

    def community
      paths = @tree.paths.map(&:downcase)
      %w[contributing security support code_of_conduct pull_request_template issue_template].each do |kind|
        local = paths.select { |p| p.match?(%r{\A(?:\.github/|docs/)?#{kind}(?:\.[^/]+|/.*)?\z}) }
        key = "community:#{kind}"
        if @name == ".github"
          record(key, local.empty? ? "review" : "ok", local.empty? ? "Missing organization default" : "Organization source")
        elsif local.empty?
          record(key, "ok", "No local override")
        else
          record(key, "review", "Keep override #{local.join(', ')}")
        end
      end
    end
  end
end
