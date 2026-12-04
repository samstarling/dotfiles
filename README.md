# dotfiles

Configuration for my computer, managed by [mise], [chezmoi] and [homebrew].

## Fresh machine setup

### 1. Xcode command-line tools

Provides `git`, which everything else depends on.

```sh
xcode-select --install
```

### 2. Bootstrap mise

Install the binary and activate it for the current session.

```sh
curl https://mise.run | sh
eval "$(~/.local/bin/mise activate zsh)"
```

We'll `chsh` to `fish` later on: this is just here for bootstrapping.

### 3. Install prerequisites

We need `gh` and `chezmoi` so that we can fetch and apply the dotfiles from
this repo:

```sh
mise use --global gh@latest chezmoi@latest
```

### 4. Authenticate with GitHub

`gh auth login` will offer to generate an SSH key and upload it to GitHub.
Pick SSH so we can clone (and push to) this dotfiles repo over SSH.

```sh
gh auth login
```

### 5. Clone the dotfiles

`init` without `--apply` clones the repo to `~/.local/share/chezmoi` but
doesn't run any scripts — we need fish (from homebrew) installed first so
the `run_onchange` fisher/hydro script can fire on the eventual `apply`.

```sh
chezmoi init samstarling --ssh
```

When prompted for an SSH signing key, leave it empty: we'll create one in
step 10. Commits aren't signed until then.

It also asks which employer the machine is for. Pick `semaloop` on the work
laptop to get the Semaloop-only config (Caddy for `*.semaloop.localhost`,
`claude-aws`, the Tailscale SSH host, Android and iOS tooling and mise's
trusted project paths), or `none` anywhere else. To change it later, set
`employer` with `chezmoi edit-config` and re-apply.

### 6. Install homebrew and the Brewfile

Provides `fish`, `btop` and [Secretive], plus the Mac apps this config expects. Everything else comes from mise.

```sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
/opt/homebrew/bin/brew bundle --file ~/.local/share/chezmoi/Brewfile
```

### 7. Set fish as the default shell

```sh
echo /opt/homebrew/bin/fish | sudo tee -a /etc/shells
chsh -s /opt/homebrew/bin/fish
```

Then, start a fresh terminal to switch to `fish`.

### 8. Apply chezmoi

Fish has no mise on its path until this apply installs `config.fish`, so
call it by its full path. The first apply also downloads the Iosevka font
(about 130 MB). On the Semaloop laptop it also starts Caddy and asks for your
password to trust its local certificates.

```sh
~/.local/bin/mise exec chezmoi -- chezmoi apply
```

### 9. Install remaining mise tools

The applied `~/.config/mise/config.toml` pins everything else (bat,
delta, eza, fzf, helix, jq, ripgrep, zoxide, fd, etc).

```sh
mise install
```

### 10. Create a signing key in Secretive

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
macOS-only files and scripts (Homebrew, Caddy, Rex, Zed, Xcode). Install
`fish` and `btop` with the system package manager, then:

```sh
curl https://mise.run | sh
~/.local/bin/mise exec chezmoi@latest -- chezmoi init samstarling --apply
~/.local/bin/mise install
```

Answer the signing key prompt with the Mac's Secretive public key and
forward the agent with Rex (see step 10). Without a forward, `config.fish`
starts a plain `ssh-agent` (in place of gpg-agent's) for local keys.

[mise]: https://mise.jdx.dev
[chezmoi]: https://www.chezmoi.io/
[homebrew]: https://brew.sh
[Secretive]: https://github.com/maxgoedjen/secretive
