# This Mac's GitHub key, which signs commits and authenticates to GitHub.
# Registered on GitHub as both an authentication and a signing key.
#
# The private key lives in the Secure Enclave and cannot leave it. It was
# held by 1Password before, whose approval dialog stopped every commit an
# agent made while nobody was at the screen. `-t none` drops the Touch ID
# check, so anything running as this user can sign; FileVault and the
# login session are what guard it, as with a key on disk.
#
# Only macOS's own tools are used: sc_auth (macOS 14+) makes the key, and
# /usr/lib/ssh-keychain.dylib lets macOS's OpenSSH use it as a security
# key. ~/.ssh/id_ecdsa_sk holds a handle to it, not the key. Made by hand,
# once (the label cannot be renamed; delete-ctk-identity removes the key):
#   sc_auth create-ctk-identity -l ssh -k p-256-ne -t none
#   ssh-keygen -K -w /usr/lib/ssh-keychain.dylib -N ''
#   mv id_ecdsa_sk_rk_ssh ~/.ssh/id_ecdsa_sk
#   mv id_ecdsa_sk_rk_ssh.pub ~/.ssh/id_ecdsa_sk.pub
# The CTK identity's self-signed certificate shows a one-year expiry
# (`sc_auth list-ctk-identities`).
{ config, pkgs, ... }:
let
  pubKey = "sk-ecdsa-sha2-nistp256@openssh.com AAAAInNrLWVjZHNhLXNoYTItbmlzdHAyNTZAb3BlbnNzaC5jb20AAAAIbmlzdHAyNTYAAABBBCwCFOP7Wq8mNjbYPuAOYcb4BRF5dPG/pmBJdK5LqgJH/ucjNrrhWfW+ztIlcoGho0+7HkOor+QdHpqKz2V36y8AAAAEc3NoOg==";
  keyFile = "${config.home.homeDirectory}/.ssh/id_ecdsa_sk";
  provider = "/usr/lib/ssh-keychain.dylib";
  # git cannot pass ssh-keygen the provider, and ssh-keygen -Y sign
  # reads it only from SSH_SK_PROVIDER. macOS's own ssh-keygen, by
  # path: the dylib is built for it
  sshSign = pkgs.writeShellScript "ssh-sign" ''
    export SSH_SK_PROVIDER=${provider}
    exec /usr/bin/ssh-keygen "$@"
  '';
in
{
  my.gitConfig = {
    user.signingkey = keyFile;
    commit.gpgsign = "true";
    gpg.format = "ssh";
    "gpg.ssh" = {
      program = "${sshSign}";
      # Lets `git log --show-signature` verify this Mac's commits
      allowedSignersFile = "${config.xdg.configHome}/git/allowed_signers";
    };
  };

  xdg.configFile."git/allowed_signers".text = ''
    b4b4r07@gmail.com namespaces="git" ${pubKey}
  '';

  # GitHub only: other hosts keep their own keys. Pulled in by
  # `Include config.d/*` at the top of the hand-written ~/.ssh/config.
  home.file.".ssh/config.d/github".text = ''
    Host github.com ssh.github.com
      IdentityFile ${keyFile}
      SecurityKeyProvider ${provider}
      IdentitiesOnly yes
  '';
}
