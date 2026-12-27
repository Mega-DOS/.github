# tools/check.rb checks the tracked working tree without executing project code.
# See README.md for scope. MIT, co-authored by Mega-DOS contributors and OpenAI Codex.
require "json"
require "open3"
require "pathname"
require "psych"
require "set"
require "uri"

class RepositoryCheck
  TEXT = %w[.md .json .yml .yaml .rb .py .sh .c .h .m .S .swift .js .ts .mjs .astro .css .html].freeze

  def initialize(directory)
    @root = Pathname.new(directory).realpath
    files, status = Open3.capture2("git", "-C", @root.to_s, "ls-files", "-z")
    abort "Cannot list tracked files in #{@root}" unless status.success?
    @paths = files.split("\0").to_set
    @errors = []
  end

  def run
    [%w[README.md docs/README.md], %w[LICENSE LICENSE.txt LICENSE.md],
     %w[AGENTS.md], %w[docs/agents/issue-tracker.md], %w[docs/agents/triage-labels.md],
     %w[skills-lock.json]].each do |choices|
      @errors << "Missing #{choices.join(' or ')}" unless choices.any? { |name| @paths.include?(name) }
    end

    @paths.each do |name|
      file = @root.join(name)
      unless file.file? && file.realpath.to_s.start_with?("#{@root}/")
        @errors << "#{name}: missing file or target outside the checkout"
        next
      end
      next if file.symlink?
      next unless TEXT.include?(file.extname) || file.basename.to_s == "Makefile"
      inspect_file(name, file)
    end
    @errors
  end

  private

  def inspect_file(name, file)
    text = file.read(encoding: "UTF-8")
    unless text.valid_encoding?
      @errors << "#{name}: invalid UTF-8"
      return
    end
    @errors << "#{name}: missing final newline" unless text.empty? || text.end_with?("\n")
    text.each_line.with_index(1) do |line, number|
      @errors << "#{name}:#{number}: trailing whitespace" if line.chomp.match?(/[ \t]\z/)
    end
    case file.extname
    when ".json" then JSON.parse(text)
    when ".yaml", ".yml" then Psych.parse_stream(text) { |doc| check_keys(name, doc) }
    when ".md" then check_links(name, text)
    end
  rescue JSON::ParserError, Psych::SyntaxError => error
    @errors << "#{name}: #{error.message}"
  end

  # Parse configuration as data. Duplicate YAML keys can hide earlier settings.
  def check_keys(name, node)
    if node.mapping?
      seen = Set.new
      node.children.each_slice(2) do |key, _value|
        next unless key.scalar?
        @errors << "#{name}: duplicate key #{key.value}" unless seen.add?(key.value)
      end
    end
    node.children&.each { |child| check_keys(name, child) }
  end

  def check_links(name, text)
    fence = nil
    text.each_line.with_index(1) do |line, number|
      if fence
        fence = nil if line.strip.match?(/\A#{Regexp.escape(fence)}#{Regexp.escape(fence[0])}*\z/)
        next
      end
      fence = line[/\A {0,3}(\x60{3,}|~{3,})/, 1]
      next if fence
      line.gsub(/\x60[^\x60]*\x60/, "").scan(/\]\(\s*(?:<([^>]+)>|([^\s)]+))/) do |angle, simple|
        link = angle || simple
        next if link.match?(%r{\A(?:[a-z][a-z0-9+.-]*:|/|#|\?)}i)
        path = URI::DEFAULT_PARSER.unescape(link.split(/[?#]/, 2).first)
        target = Pathname.new(name).dirname.join(path).cleanpath.to_s
        next if target == "." || @paths.include?(target) || @paths.any? { |item| item.start_with?("#{target}/") }
        @errors << "#{name}:#{number}: missing link target #{link}"
      end
    end
  end
end

if $PROGRAM_NAME == __FILE__
  errors = RepositoryCheck.new(ARGV.fetch(0, ".")).run
  errors.each { |message| warn message }
  abort "#{errors.size} problem(s) found" unless errors.empty?
  puts "Repository checks passed."
end
