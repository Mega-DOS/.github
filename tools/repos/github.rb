# GitHub transport and a single, immutable view of a repository's tracked files.
# MIT, co-authored by Mega-DOS contributors and OpenAI Codex.
require "base64"
require "json"
require "open3"
require "uri"

module MegaDOS
  ORG = "Mega-DOS"
  CREDIT = "Co-authored-by: Codex <noreply@openai.com>"

  def self.segment(name)
    URI.encode_www_form_component(name).gsub("+", "%20")
  end

  class Error < StandardError; end

  class GitHub
    def initialize(writable: false)
      @writable = writable
    end

    def get(path)
      request("GET", path)
    end

    def list(path)
      pages = request("GET", path + (path.include?("?") ? "&" : "?") + "per_page=100", pages: true)
      raise Error, "Expected a paginated list at #{path}" unless pages.is_a?(Array) && pages.all?(Array)
      pages.flatten(1)
    end

    def write(method, path, body = nil)
      raise Error, "Read-only session" unless @writable
      request(method, path, data: body)
    end

    private

    def request(method, path, data: nil, pages: false)
      args = ["gh", "api", "--hostname", "github.com", "--method", method, path]
      args.concat(%w[--paginate --slurp]) if pages
      args.concat(["--input", "-"]) if data
      out, err, status = Open3.capture3(*args, stdin_data: data ? JSON.generate(data) : "")
      raise Error, "#{method} #{path} failed. #{err.strip.lines.first}" unless status.success?
      raise Error, "Empty response from #{path}" if method == "GET" && out.strip.empty?
      out.empty? ? nil : JSON.parse(out)
    rescue JSON::ParserError, SystemCallError => e
      raise Error, "#{method} #{path} failed. #{e.message}"
    end
  end

  class Tree
    attr_reader :head, :paths

    def initialize(api, repo, branch)
      @api, @repo = api, repo
      @ref = "heads/#{branch.split('/').map { |part| MegaDOS.segment(part) }.join('/')}"
      @head = current_head
      data = api.get("#{repo}/git/trees/#{@head}?recursive=1")
      raise Error, "Incomplete Git tree" unless data.fetch("truncated") == false
      @base = data.fetch("sha")
      @entries = data.fetch("tree").map { |entry| [entry.fetch("path"), entry] }.to_h
      @paths = @entries.keys
      @cache = {}
    end

    def mode(path)
      @entries.dig(path, "mode")
    end

    def read(path, symlink: false)
      return nil unless mode(path)
      accepted = symlink ? ["120000"] : %w[100644 100755]
      raise Error, "Unexpected file type for #{path}" unless accepted.include?(mode(path))
      @cache[path] ||= begin
        blob = @api.get("#{@repo}/git/blobs/#{@entries.fetch(path).fetch('sha')}")
        raise Error, "Cannot read #{path}" unless blob["encoding"] == "base64"
        text = Base64.decode64(blob.fetch("content")).force_encoding("UTF-8")
        raise Error, "Invalid text in #{path}" unless text.valid_encoding? && !text.include?("\0")
        text
      end
    end

    def commit(files)
      raise Error, "Branch advanced. Preview again" unless current_head == @head
      entries = files.map do |path, content|
        {"path" => path, "mode" => mode(path) || "100644", "type" => "blob", "content" => content}
      end
      tree = @api.write("POST", "#{@repo}/git/trees", {"base_tree" => @base, "tree" => entries})
      commit = @api.write("POST", "#{@repo}/git/commits",
                          {"message" => "Update shared Mega-DOS repository standards\n\n#{CREDIT}",
                           "tree" => tree.fetch("sha"), "parents" => [@head]})
      @api.write("PATCH", "#{@repo}/git/refs/#{@ref}", {"sha" => commit.fetch("sha"), "force" => false})
    end

    private

    def current_head
      @api.get("#{@repo}/git/ref/#{@ref}").fetch("object").fetch("sha")
    end
  end
end
