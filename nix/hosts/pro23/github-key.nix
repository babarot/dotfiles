# This Mac's GitHub key, which signs commits and authenticates to GitHub.
# Registered on GitHub as both an authentication and a signing key.
#
# Unlike the work Mac (secure-enclave-key.nix), the private key sits on disk in
# ~/.ssh/github, without a passphrase. This Mac is often driven from
# outside (SSH, Rex over Tailscale), where 1Password's approval dialog
# and its auto-lock land on a screen nobody is looking at, and stop every
# commit and push. FileVault and the file's 0600 mode are what guard it.
# The key is made by hand, once:
#   ssh-keygen -t ed25519 -N '' -C 'pro23' -f ~/.ssh/github
{ config, ... }:
let
  pubKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAUFZwyiOa3j9FHFBjp4oqKELS6iuFzUWVcFS4sBvo26";
  keyFile = "${config.home.homeDirectory}/.ssh/github";
in
{
  my.gitConfig = {
    # A private key file: ssh-keygen signs with it directly, no agent
    user.signingkey = keyFile;
    commit.gpgsign = "true";
    gpg.format = "ssh";
    "gpg.ssh" = {
      # macOS's own, by path, so git does not depend on what PATH holds
      program = "/usr/bin/ssh-keygen";
      # Lets `git log --show-signature` verify this Mac's commits
      allowedSignersFile = "${config.xdg.configHome}/git/allowed_signers";
    };
  };

  xdg.configFile."git/allowed_signers".text = ''
    b4b4r07@gmail.com namespaces="git" ${pubKey}
  '';

  # GitHub only: other hosts (the NAS) keep their own keys. Pulled in by
  # `Include config.d/*` at the top of the hand-written ~/.ssh/config.
  # IdentitiesOnly keeps a forwarded agent from offering its keys first.
  home.file.".ssh/config.d/github".text = ''
    Host github.com ssh.github.com
      IdentityFile ${keyFile}
      IdentitiesOnly yes
  '';
}
