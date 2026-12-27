# CLI, dry-run reports and exact-plan selection for the three maintenance commands.
# MIT, co-authored by Mega-DOS contributors and OpenAI Codex.
require "optparse"
require "tempfile"
require_relative "apply"

module MegaDOS
  class CLI
    def initialize(command, api = nil)
      @command, @api = command, api
      @new = command == "new-repo"
      @sync = command == "sync-repos"
      @options = {}
      @only = Audit::GROUPS
    end

    def run(arguments)
      args = arguments.dup
      parser = OptionParser.new do |p|
        usage = @new ? "NAME --type TYPE --description TEXT" : "[NAME ...]"
        p.banner = "Usage: tools/#{@command} #{usage} [options]"
        if @new
          p.on("--type TYPE", TYPES.join(", ")) { |v| @options[:type] = v }
          %i[description build test].each do |key|
            p.on("--#{key} TEXT", "Project #{key} text") { |v| @options[key] = v.strip }
          end
        elsif @sync
          p.on("--only GROUPS", Array, Audit::GROUPS.join(",")) { |v| @only = v.uniq.sort }
          p.on("--all", "Explicitly select every visible organization repository") { @all = true }
        end
        p.on("--apply PLAN_ID", "Apply exactly this recomputed preview") { |v| @apply = v } if @new || @sync
        p.on("--json", "Machine-readable report including proposed contents") { @json = true }
        p.on("--verbose", "Include matches and full file previews") { @verbose = true }
        p.on("-h", "--help") { puts p; return 0 }
      end
      parser.parse!(args)
      validate(args)
      @api ||= GitHub.new(writable: !!@apply)
      @new ? create(args.first) : inspect_repos(args)
    rescue Error, OptionParser::ParseError, KeyError, TypeError, SystemCallError => e
      @json ? puts(JSON.generate("error" => e.message)) : warn(e.message)
      2
    end

    private

    def validate(names)
      names.each do |name|
        unless name.match?(/\A[A-Za-z0-9_.-]{1,100}\z/) && !%w[. ..].include?(name)
          raise Error, "Use a bare Mega-DOS repository name"
        end
      end
      if @new
        raise Error, "Provide one repository name" unless names.size == 1
        raise Error, "Choose --type #{TYPES.join(', ')}" unless TYPES.include?(@options[:type])
        raise Error, "Supply --description and nonempty option values" if !@options[:description] || @options.values.any?(&:empty?)
      end
      raise Error, "Duplicate target" unless names.map(&:downcase).uniq.length == names.size
      raise Error, "Choose names or --all" if @all && !names.empty?
      raise Error, "Name the targets or use --all to apply" if @apply && names.empty? && !@all
      raise Error, "Invalid --only selection" if @only.empty? || !(@only - Audit::GROUPS).empty?
    end

    def confirm(token)
      return unless @apply
      raise Error, "No changes or plan changed. Preview again" unless token && @apply == token
    end

    def create(name)
      job = NewRepo.new(@api, name, @options)
      token = MegaDOS.plan_id(job.plan)
      confirm(token)
      result = job.apply if @apply
      if @json
        puts JSON.pretty_generate("plan" => job.plan, "plan_id" => token, "result" => result)
      else
        puts "#{@apply ? 'Created and verified' : 'Preview'} #{job.plan['target']} (#{job.plan['type']})"
        puts "  #{job.plan['settings'].map { |field, value| "#{field}=#{value}" }.join(' ')}"
        puts "  Private vulnerability reporting enabled, default branch protected from deletion and force pushes"
        puts "  Labels #{LABELS.map { |label| label['name'] }.join(', ')}"
        job.plan["files"].each do |path, content|
          puts "  + #{path} (#{content.bytesize} bytes)"
          puts content if @verbose
        end
        if result
          puts "  Verified #{result['initial_commit']}"
          result["applied"].each { |i| puts "  #{i['status']} #{i['key']}" }
        else
          puts "No changes made. Review with --json or --verbose. Repeat with --apply #{token} to create."
        end
      end
      0
    end

    def inspect_repos(names)
      if names.empty?
        names = @api.list("orgs/#{ORG}/repos?type=all").map { |r| r.fetch("name") }
        raise Error, "No visible repositories" if names.empty?
        validate(names) unless @all
      end
      audits = names.sort.map { |name| Audit.new(@api, name).run }
      jobs = audits.map { |audit| Sync.new(@api, audit, @only) }
      plans = jobs.map(&:plan).compact
      token = MegaDOS.plan_id([names.sort, @only.sort, plans]) if @sync && !plans.empty?
      confirm(token)
      jobs.each(&:apply) if @apply
      results = jobs.map do |job|
        report = job.before.report
        if @sync
          report["selected"] = job.selected.map { |row| row["key"] }
          report["verified_head"] = job.after.tree&.head if job.after
          report["verification"] = job.after.items if job.after
        end
        report
      end
      if @json
        data = {"command" => @command, "repositories" => results}
        data.merge!("plan_id" => token, "applying" => !!@apply) if @sync
        puts JSON.pretty_generate(data)
      else
        results.each { |report| print_repo(report) }
        if @sync && !@apply
          puts "Dry run. No changes made."
          puts "Repeat with --apply #{token} and explicit targets (--all for the organization)." if token
        end
      end
      statuses = results.flat_map { |r| r["items"] + r.fetch("verification", []) }.map { |i| i["status"] }
      return 2 if (statuses & %w[failed unknown]).any?
      !@sync && (statuses & %w[change review]).any? ? 1 : 0
    end

    def print_repo(report)
      puts "#{ORG}/#{report['name']} @ #{report['head'] || 'unavailable'}"
      puts "  #{report['items'].group_by { |r| r['status'] }.map { |key, rows| "#{rows.size} #{key}" }.join(', ')}"
      report["items"].each do |row|
        next if row["status"] == "ok" && !@verbose
        label = row["status"]
        if @sync && label == "change" && !report["selected"].include?(row["key"])
          label = "skipped"
        end
        puts "  #{label} #{row['key']}  #{row['note']}"
        next unless label == "change" && (@sync || @verbose)
        if row["key"].match?(/\A(files|checks):/)
          print_diff(row["key"].split(":", 2).last, row["before"], row["after"])
        else
          puts "    #{row['before'].to_json} -> #{row['after'].to_json}"
        end
      end
      puts "  Rechecked at #{report['verified_head']}" if report["verified_head"]
      report.fetch("verification", []).each do |row|
        puts "  unknown after apply #{row['key']}  #{row['note']}" if row["status"] == "unknown"
      end
    end

    def print_diff(path, before, after)
      Tempfile.create("before") do |a|
        Tempfile.create("after") do |b|
          a.write(before.to_s)
          b.write(after)
          [a, b].each(&:flush)
          diff, error, status = Open3.capture3("diff", "-u", "-L", "a/#{path}", "-L", "b/#{path}", a.path, b.path)
          raise Error, "diff failed. #{error}" unless [0, 1].include?(status.exitstatus)
          puts diff
        end
      end
    end
  end
end
