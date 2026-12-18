# dotfiles

Configuration for my computer, managed by [mise] and [chezmoi].

## Fresh Mac setup (Apple silicon)

### 1. Xcode command-line tools

Provides `git`, which everything else depends on.

```sh
xcode-select --install
```

### 2. Bootstrap mise

Install mise and add it to the current session's path.

```sh
curl -fsSL https://mise.run | sh
export PATH="$HOME/.local/bin:$HOME/.local/share/mise/shims:$PATH"
```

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

Clone first. The Fish plugin installer runs during `chezmoi apply`.

```sh
chezmoi init samstarling --ssh
```

When prompted for an SSH signing key, leave it empty: we'll create one in
step 10. Commits aren't signed until then.

### 6. Apply chezmoi

Stay in the same terminal. The first apply downloads the Iosevka font
(about 130 MB). The plugin installer uses mise to install Fish before
running Fisher.

```sh
chezmoi apply
```

### 7. Check Fish

Run the copy managed by mise from your home directory.

```sh
cd ~
mise which fish
env "$(mise which fish)" --version
```

### 8. Set Fish as the default shell

Use the path from mise so the login shell follows Fish updates. Switch
back to `/bin/zsh` before uninstalling Fish or mise.

```sh
grep -qxF "$(mise which fish)" /etc/shells || mise which fish | sudo tee -a /etc/shells
chsh -s "$(mise which fish)"
```

### 9. Install tools and Mac apps

From your home directory, install the tools and apps in
`~/.config/mise/config.toml`, then open a new terminal.

```sh
cd ~
mise install
mise bootstrap packages apply --manager macos-app
```

On an existing Mac, add `--dry-run` to the last command first. Mise
refuses to replace apps it doesn't manage. Applying the dotfiles alone
leaves those apps in place.

Linear and [Secretive] use the cask catalogue. For Rex and Zed,
update the version, download URL and SHA-256 together when changing
the installer. Chezmoi links both commands into `~/.local/bin`.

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
macOS-only files and scripts (Rex, Zed, Xcode). Install
`fish` with the system package manager, then:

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
[Secretive]: https://github.com/maxgoedjen/secretive
