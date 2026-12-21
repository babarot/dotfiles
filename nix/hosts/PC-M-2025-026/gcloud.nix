# ohayo, the alias for gcloud-login, on the work Mac only.
#
# my.gcloud comes from gcloud.nix. optionalAttrs (not mkIf, which still fails
# on an undeclared option) keeps this Mac building without it.
{ lib, options, ... }:
{
  config = lib.optionalAttrs (options.my ? gcloud) {
    my.gcloud.ohayo = true;
  };
}
