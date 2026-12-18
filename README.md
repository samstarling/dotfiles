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

### 4. Create a signing key in Secretive

Secretive keeps SSH keys in the Secure Enclave and unlocks them with Touch
ID. Git signs commits through it via `~/.config/git/secretive-ssh-keygen`,
which works even in Rex terminals (Rex points `SSH_AUTH_SOCK` at its own
agent).

Open Secretive, follow its setup (it installs a login item for its agent),
and create a key. Copy the public key line (`ecdsa-sha2-nistp256 AAAA...`),
then tell chezmoi about it and re-apply:

```sh
chezmoi edit-config        # set sshSigningKey to the public key line
chezmoi apply
```

Then add the same public key to GitHub twice: once as an authentication key
and once as a signing key. GitHub keeps the two lists separate.

```sh
pbpaste > /tmp/key.pub     # with the public key line still copied
gh auth refresh -h github.com -s admin:ssh_signing_key
gh ssh-key add /tmp/key.pub --type authentication --title "$(hostname -s)"
gh ssh-key add /tmp/key.pub --type signing --title "$(hostname -s)"
```

`~/.ssh/config` sends `github.com` to Secretive and every other host to
1Password's agent.

To use the same key on a Linux machine through Rex, forward Secretive's
agent to that session from the Mac:

```sh
rex -S HOST forward ssh-agent --session SESSION \
    --agent ~/Library/Containers/com.maxgoedjen.Secretive.SecretAgent/Data/socket.ssh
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

Answer the signing key prompt with the Mac's Secretive public key and
forward the agent with Rex (see step 4). Without a forward, `config.fish`
starts a plain `ssh-agent` (in place of gpg-agent's) for local keys.

## Updating tools and apps

Edit `dot_config/mise/config.toml`, then run `chezmoi apply` and
`mise install`. Keep the GitHub CLI and chezmoi versions above in sync
with that file. Fish follows `latest` so the login path survives upgrades.
Switch to `/bin/zsh` before uninstalling Fish or mise.

Raycast and [Secretive] use the cask catalogue. For Rex and Zed, update
the version, URL and SHA-256 together. Apply the dotfiles, then run
`mise bootstrap packages upgrade --manager macos-app` from home.

[mise]: https://mise.jdx.dev
[chezmoi]: https://www.chezmoi.io/
[Secretive]: https://github.com/maxgoedjen/secretive
