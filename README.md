# brew-tools

Generated on 2026-03-23 from the current machine's Homebrew state.

Homebrew now requires formulae and casks to live inside a tap. These files
are ready to use as a tap; they are not installable directly by path.

This tap intentionally ships a single install list:

- `Casks/brew-tools.rb`: explicit formulae (95) plus unique explicitly installed casks (11)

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
