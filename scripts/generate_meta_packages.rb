#!/usr/bin/env ruby
# frozen_string_literal: true

require "date"
require "digest"
require "fileutils"
require "json"
require "open3"

ROOT = File.expand_path("..", __dir__)
CASK_DIR = File.join(ROOT, "Casks")
PAYLOAD_DIR = File.join(ROOT, "payloads")
PAYLOAD_FILE = File.join(PAYLOAD_DIR, "meta-package.txt")
README_FILE = File.join(ROOT, "README.md")
LINK_SCRIPT = File.join(ROOT, "scripts", "link_local_tap.sh")

DEFAULT_HOMEPAGE = "https://github.com/ajones/brew-tools"
PAYLOAD_TEXT = <<~TEXT
  This file exists so the generated meta-formulae and meta-cask have a
  self-contained local source URL inside this tap.
TEXT

def run!(*command)
  stdout, stderr, status = Open3.capture3(*command)
  return stdout if status.success?

  abort <<~TEXT
    Command failed: #{command.join(" ")}
    #{stderr}
  TEXT
end

def extract_explicit_formulae(formulae)
  formulae.each_with_object([]) do |formula, names|
    installed = Array(formula["installed"])
    next unless installed.any? { |item| item["installed_on_request"] }

    names << formula.fetch("full_name")
  end.uniq.sort
end

def extract_explicit_casks
  installed_tokens = run!("brew", "list", "--cask").lines.map(&:strip).reject(&:empty?)
  return [] if installed_tokens.empty?

  resolved_casks = JSON.parse(run!("brew", "info", "--json=v2", "--cask", *installed_tokens)).fetch("casks")

  installed_tokens.map do |token|
    cask = resolved_casks.find do |entry|
      entry.fetch("token") == token ||
        Array(entry["old_tokens"]).include?(token) ||
        entry["full_token"] == token
    end

    abort "Unable to resolve installed cask #{token.inspect}" unless cask

    cask["tap"] == "homebrew/cask" ? cask.fetch("token") : (cask["full_token"] || cask.fetch("token"))
  end.uniq.sort
end

def render_cask(token:, name:, desc:, homepage:, version:, sha256:, formula_dependencies:, cask_dependencies:)
  formula_lines = formula_dependencies.map { |dependency| "  depends_on formula: #{dependency.inspect}" }.join("\n")
  cask_lines = cask_dependencies.map { |dependency| "  depends_on cask: #{dependency.inspect}" }.join("\n")

  <<~RUBY
    cask #{token.inspect} do
      version #{version.inspect}
      sha256 #{sha256.inspect}

      url "file://\#{__dir__}/../payloads/meta-package.txt"
      name #{name.inspect}
      desc #{desc.inspect}
      homepage #{homepage.inspect}

    #{formula_lines}
    #{cask_lines}

      stage_only true
    end
  RUBY
end

def write_file(path, content)
  File.write(path, "#{content.rstrip}\n")
end

FileUtils.mkdir_p([CASK_DIR, PAYLOAD_DIR])
File.write(PAYLOAD_FILE, PAYLOAD_TEXT)

homepage = ENV.fetch("BREW_TOOLS_HOMEPAGE", DEFAULT_HOMEPAGE)
version = ENV.fetch("BREW_TOOLS_VERSION", Date.today.strftime("%Y.%m.%d"))
sha256 = Digest::SHA256.file(PAYLOAD_FILE).hexdigest

installed = JSON.parse(run!("brew", "info", "--json=v2", "--installed"))
formulae = installed.fetch("formulae")

explicit_formulae = extract_explicit_formulae(formulae)
explicit_casks = extract_explicit_casks

write_file(
  File.join(CASK_DIR, "brew-tools.rb"),
  render_cask(
    token: "brew-tools",
    name: "Brew Tools",
    desc: "Meta-cask for explicitly installed Homebrew formulae and casks on the source machine",
    homepage: homepage,
    version: version,
    sha256: sha256,
    formula_dependencies: explicit_formulae,
    cask_dependencies: explicit_casks,
  ),
)

write_file(
  README_FILE,
  <<~MARKDOWN,
    # brew-tools

    Generated on #{Date.today} from the current machine's Homebrew state.

    Homebrew now requires formulae and casks to live inside a tap. These files
    are ready to use as a tap; they are not installable directly by path.

    This tap intentionally ships a single install list:

    - `Casks/brew-tools.rb`: explicit formulae (#{explicit_formulae.count}) plus unique explicitly installed casks (#{explicit_casks.count})

    It is a cask rather than a formula because Homebrew formulae cannot
    automatically install casks; they can only require them to already be
    present.

    Local usage from this folder:

    ```sh
    sh scripts/link_local_tap.sh
    brew install --cask ajones/tools/brew-tools
    ```

    If you publish this repository somewhere else, tap it with an explicit remote:

    ```sh
    brew tap ajones/tools <git-remote-url>
    ```

    Regenerate after your installed packages change:

    ```sh
    ruby scripts/generate_meta_packages.rb
    ```
  MARKDOWN
)

write_file(
  LINK_SCRIPT,
  <<~SH,
    #!/bin/sh
    set -eu

    ROOT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
    TAP_USER="${1:-ajones}"
    TAP_REPO="${2:-tools}"
    BREW_REPO="$(brew --repository)"
    TAP_DIR="${BREW_REPO}/Library/Taps/${TAP_USER}/homebrew-${TAP_REPO}"

    mkdir -p "$(dirname "${TAP_DIR}")"
    ln -sfn "${ROOT_DIR}" "${TAP_DIR}"

    printf 'Linked %s -> %s\\n' "${ROOT_DIR}" "${TAP_DIR}"
    printf 'You can now run: brew install --cask %s/%s/brew-tools\\n' "${TAP_USER}" "${TAP_REPO}"
  SH
)

puts "Wrote #{File.join("Casks", "brew-tools.rb")} (#{explicit_formulae.count} formulae, #{explicit_casks.count} casks)"
