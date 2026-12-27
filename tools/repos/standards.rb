# Render the public defaults and a new project's initial tree from this checkout.
# MIT, co-authored by Mega-DOS contributors and OpenAI Codex.
require "pathname"
require_relative "github"

module MegaDOS
  ROOT = Pathname.new(__dir__).parent.parent
  SETTINGS = JSON.parse(ROOT.join("standards/repository.json").read).freeze
  LABELS = JSON.parse(ROOT.join("standards/labels.json").read).freeze
  RULES = JSON.parse(ROOT.join("standards/main-rules.json").read).freeze
  POLICY = ".github/mega-dos.json"
  CALLER = ".github/workflows/common-checks.yml"
  SHARED = "Mega-DOS/.github/.github/workflows/shared-checks.yml"
  GUIDES = %w[docs/agents/issue-tracker.md docs/agents/triage-labels.md skills-lock.json].freeze
  TYPES = %w[software design website].freeze
  BYLINE = "*Co-authored by Mega-DOS contributors and OpenAI Codex.*"
  BLOCK = /<!-- BEGIN shared Mega-DOS guidance -->.*?<!-- END shared Mega-DOS guidance -->/m

  def self.caller_file
    text = ROOT.join("standards/common-checks.yml").read
    raise Error, "Expected a pinned shared checks workflow" unless text.match?(/uses: #{Regexp.escape(SHARED)}@[a-f0-9]{40}$/)
    text
  end

  def self.shared_block(path)
    block = ROOT.join("AGENTS.md").read[BLOCK] || raise(Error, "Shared AGENTS.md section missing")
    path == "AGENTS.md" ? block : block.gsub("](docs/agents/", "](")
  end

  def self.agents(name)
    <<~DOC
      # Working on #{name}

      #{shared_block("AGENTS.md")}

      ## Local instructions for #{ORG}/#{name}

      Read the [project scope and verification instructions](README.md) before changing the project.

      #{BYLINE}
    DOC
  end

  def self.initial_files(name, options)
    design = options[:type] == "design"
    license = design ? "LICENSE.txt" : "LICENSE"
    terms = design ? "CC BY 4.0" : "MIT"
    files = GUIDES.map { |path| [path, ROOT.join(path).read] }.to_h
    files["AGENTS.md"] = agents(name)
    files[".gitignore"] = ROOT.join(".gitignore").read
    files[CALLER] = caller_file
    files[license] = ROOT.join(design ? "LICENSE.txt" : "tools/LICENSE").read
    files["README.md"] = <<~DOC
      # #{name}

      #{options.fetch(:description)}

      Part of [Mega-DOS](#{SETTINGS.fetch("homepage")}). Track work in [GitHub Issues](https://github.com/#{ORG}/#{name}/issues).

      ## Build and verification

      #{options.fetch(:build, "This initial repository has no build target yet.")}

      #{options.fetch(:test, "Check the repository with the Common checks workflow on pushes and pull requests. Project-specific tests are pending.")}

      ## License and credits

      Original #{design ? "design and research" : "project material"} uses [#{terms}](#{license}). See the [contribution guide](https://github.com/Mega-DOS/.github/blob/main/CONTRIBUTING.md).

      #{BYLINE}
    DOC
    files
  end
end
