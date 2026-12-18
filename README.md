# dotfiles

Configuration for my computer, managed by [mise] and [chezmoi].

## Fresh Mac setup (Apple silicon)

### 1. Install the command-line tools

Run `xcode-select --install` and wait for the installer to finish. Then
install mise and sign in to GitHub. Choose SSH and let GitHub CLI create
and upload a key if needed.

```sh
cd ~
curl -fsSL https://mise.run | sh
~/.local/bin/mise exec gh@2.107.0 -- gh auth login
```

### 2. Apply the dotfiles and install apps

Leave the SSH signing key blank until step 4. Chezmoi installs Fish and
its plugins and downloads Iosevka (about 130 MB). Mise installs the
remaining tools and Mac apps.

```sh
~/.local/bin/mise exec chezmoi@2.75.0 -- chezmoi init samstarling --ssh --apply
~/.local/bin/mise bootstrap --only packages,tools
```

On an existing Mac, add `--dry-run` to the second command first. Mise
refuses to replace apps it doesn't manage.

### 3. Make Fish the login shell

Check the version and path before changing your shell. Open a new terminal
after `chsh` to pick up Fish and the installed tools.

```sh
~/.local/bin/mise which fish
env "$(~/.local/bin/mise which fish)" --version
grep -qxF "$(~/.local/bin/mise which fish)" /etc/shells || ~/.local/bin/mise which fish | sudo tee -a /etc/shells
chsh -s "$(~/.local/bin/mise which fish)"
```

### 4. Load the GitHub key

Use the key from step 1. Adjust the path if you chose a different name.
The macOS agent holds the key and Keychain remembers its passphrase.

```fish
/usr/bin/ssh-add --apple-use-keychain ~/.ssh/id_ed25519
ssh -T git@github.com
```

GitHub confirms your username and exits with status 1 on success.

#### Optional Git signing

GitHub keeps signing keys separate from authentication keys. To use the
same key for both, register its public half for signing, then paste the
public key into `sshSigningKey` in the chezmoi config.

```fish
gh auth refresh -h github.com -s admin:ssh_signing_key
gh ssh-key add ~/.ssh/id_ed25519.pub --type signing --title "$(hostname -s)"
pbcopy < ~/.ssh/id_ed25519.pub
chezmoi edit-config
chezmoi apply
```

#### Forward the agent through Rex

From the Mac, forward the login agent only to a trusted session. Anyone
with access to that account can use the agent until you stop the command.

```fish
rex -S HOST forward ssh-agent --session SESSION --agent (launchctl getenv SSH_AUTH_SOCK)
```

## Linux

The shell, git, editor and mise config work on Linux too; chezmoi skips the
macOS-only files and scripts (Rex, Zed, Xcode). Install
`fish` with the system package manager, then:

```sh
curl -fsSL https://mise.run | sh
~/.local/bin/mise exec chezmoi@2.75.0 -- chezmoi init samstarling --apply
~/.local/bin/mise install
```

For signing, enter the Mac's public key and forward the agent with Rex
(see step 4). Without a forward, `config.fish`
starts a plain `ssh-agent` (in place of gpg-agent's) for local keys.

## Updating tools and apps

Edit `dot_config/mise/config.toml`, then run `chezmoi apply` and
`mise install`. Keep the GitHub CLI and chezmoi versions above in sync
with that file. Fish follows `latest` so the login path survives upgrades.
Switch to `/bin/zsh` before uninstalling Fish or mise.

Raycast uses the cask catalogue. For Rex and Zed, update
the version, URL and SHA-256 together. Apply the dotfiles, then run
`mise bootstrap packages upgrade --manager macos-app` from home.

[mise]: https://mise.jdx.dev
[chezmoi]: https://www.chezmoi.io/
