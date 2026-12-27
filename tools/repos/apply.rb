# Apply only selected changes, then compare them with a fresh read.
# MIT, co-authored by Mega-DOS contributors and OpenAI Codex.
require "digest"
require "tmpdir"
require_relative "audit"

module MegaDOS
  def self.plan_id(value)
    Digest::SHA256.hexdigest(JSON.generate(value))[0, 20]
  end

  class Sync
    attr_reader :before, :after, :selected

    def initialize(api, audit, only)
      @api, @before = api, audit
      @selected = audit.changes(only)
    end

    def plan
      [@before.name, @before.id, @before.tree&.head, @selected] unless @selected.empty?
    end

    def apply
      return if @selected.empty?
      # The plan has already been recomputed and checked. Check identity and
      # the checkout again just before writing, including the exception file.
      current = @api.get(@before.repo)
      unless current.fetch("id") == @before.id && current.fetch("full_name") == "#{ORG}/#{@before.name}" &&
             current.fetch("visibility") == "public" && current.fetch("default_branch") == "main" &&
             !current.fetch("archived") && !current.fetch("fork") &&
             @api.get("#{@before.repo}/git/ref/heads/main").dig("object", "sha") == @before.tree.head
        raise Error, "Repository changed since preview"
      end

      files = {}
      @selected.each do |item|
        group, field = item.fetch("key").split(":", 2)
        if %w[files checks].include?(group)
          files[field] = item.fetch("after")
        else
          attempt([item]) { apply_one(group, field, item) }
        end
      end
      unless files.empty?
        rows = @selected.select { |item| files.key?(item["key"].split(":", 2).last) }
        attempt(rows) { @before.tree.commit(files) }
      end
      @after = Audit.new(@api, @before.name).run
      @selected.each do |item|
        next if item["status"] == "failed"
        verified = @after.items.find { |row| row["key"] == item["key"] }
        key = item["key"]
        if verified && verified["status"] == "ok" &&
           (!key.match?(/\A(files|checks):/) || @after.tree.read(key.split(":", 2).last) == item["after"])
          item["status"] = "applied"
        else
          item["status"] = "failed"
          item["note"] = "Could not verify change. Read the repository again"
        end
      end
    rescue Error, KeyError, TypeError => e
      @selected.each { |row| row.merge!("status" => "failed", "note" => e.message) }
    end

    private

    def attempt(rows)
      yield
    rescue Error, KeyError, TypeError => e
      rows.each { |row| row.merge!("status" => "failed", "note" => e.message) }
    end

    def apply_one(group, field, item)
      path = @before.repo
      desired = item.fetch("after")
      case group
      when "settings"
        @api.write("PATCH", path, {field => desired})
      when "reporting"
        @api.write("PUT", "#{path}/private-vulnerability-reporting")
      when "rules"
        @api.write("POST", "#{path}/rulesets", desired)
      when "labels"
        if item["before"]
          @api.write("PATCH", "#{path}/labels/#{MegaDOS.segment(field)}", desired.slice("color", "description"))
        else
          @api.write("POST", "#{path}/labels", desired)
        end
      else
        raise Error, "No write operation for #{item['key']}"
      end
    end
  end

  class NewRepo
    attr_reader :plan

    def initialize(api, name, options)
      @api, @name = api, name
      @repo = "repos/#{ORG}/#{name}"
      raise Error, "Reserved repository name" if name.start_with?(".")
      redirects = JSON.parse(ROOT.join("standards/renames.json").read)
      former = redirects.keys.find { |old| old.casecmp?(name) }
      raise Error, "Keep #{former} available for the redirect to #{ORG}/#{redirects[former]}" if former
      exists = api.list("orgs/#{ORG}/repos?type=all").any? { |r| r.fetch("name").casecmp?(name) }
      raise Error, "#{ORG}/#{name} already exists. Use audit-repos" if exists
      @files = MegaDOS.initial_files(name, options)
      @plan = {"target" => "#{ORG}/#{name}", "type" => options[:type],
               "settings" => SETTINGS.merge("description" => options.fetch(:description)),
               "files" => @files, "labels" => LABELS, "rules" => RULES, "reporting" => true}
    end

    def apply
      # Make the first commit locally before creating any public resource.
      Dir.mktmpdir do |directory|
        sha = prepare(directory)
        payload = @plan["settings"].slice("visibility", "homepage", "description", "has_issues",
                                          "has_discussions", "allow_merge_commit", "allow_squash_merge")
        meta = @api.write("POST", "orgs/#{ORG}/repos", payload.merge("name" => @name, "auto_init" => false))
        @created = true
        unless meta.fetch("full_name") == @plan["target"] && meta.fetch("visibility") == "public"
          raise Error, "Unexpected repository returned after creation"
        end
        begin
          publish(directory)
        rescue Error => e
          # An empty remote may already exist. Keep the exact reviewed commit
          # available for a retry instead of creating or deleting a repository.
          bundle = File.join(Dir.mktmpdir("mega-dos-recovery-"), "#{@name}.bundle")
          git(directory, "bundle", "create", bundle, "refs/heads/main")
          raise Error, "#{e.message}\nSaved the initial commit in #{bundle}"
        end
        audit = Audit.new(@api, @name).run
        unless audit.id == meta.fetch("id") && audit.tree&.head == sha && audit.writable?
          raise Error, "Cannot confirm initial commit or settings. Audit before proceeding"
        end
        sync = Sync.new(@api, audit, %w[settings labels rules reporting])
        sync.apply
        result = sync.after || audit
        failures = (audit.items + result.items).select { |row| %w[failed unknown].include?(row["status"]) }
        failures += result.items.select { |row| %w[change review].include?(row["status"]) }
        raise Error, failures.map { |r| "#{r['key']} #{r['note']}" }.uniq.join("\n") unless failures.empty?
        raise Error, "Description or initial commit changed" unless result.tree.head == sha &&
          @api.get(@repo)["description"] == @plan.dig("settings", "description")
        return {"initial_commit" => sha, "applied" => sync.selected, "verified" => result.report}
      end
    rescue Error, KeyError, TypeError => e
      raise unless @created
      raise Error, "#{@plan['target']} was created and left in place. Run audit-repos #{@name}. #{e.message}"
    end

    private

    def git(directory, *args, raw: false)
      env = {"GIT_TERMINAL_PROMPT" => "0", "GIT_DIR" => nil, "GIT_WORK_TREE" => nil,
             "GIT_COMMON_DIR" => nil, "GIT_INDEX_FILE" => nil, "GIT_OBJECT_DIRECTORY" => nil}
      out, err, status = Open3.capture3(env, "git", "-C", directory, *args)
      raise Error, "Git failed. #{err.strip}" unless status.success?
      raw ? out : out.strip
    end

    def prepare(directory)
      git(directory, "init", "--quiet", "--initial-branch=main")
      @files.each do |path, text|
        file = Pathname.new(directory).join(path)
        file.dirname.mkpath
        file.write(text)
      end
      git(directory, "add", "-f", "--", *@files.keys)
      git(directory, "commit", "-q", "-m", "Initialize #{@name} with Mega-DOS standards", "-m", CREDIT)
      names = git(directory, "ls-tree", "-r", "--name-only", "HEAD").lines.map(&:chomp)
      unless names.sort == @files.keys.sort && @files.all? { |path, text| git(directory, "cat-file", "blob", "HEAD:#{path}", raw: true) == text }
        raise Error, "Prepared files differ from preview"
      end
      git(directory, "rev-parse", "HEAD")
    end

    def publish(directory)
      git(directory, "-c", "credential.helper=", "-c", "credential.helper=!gh auth git-credential",
          "push", "https://github.com/#{ORG}/#{@name}.git", "HEAD:refs/heads/main")
    end
  end
end
