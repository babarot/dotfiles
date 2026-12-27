#!/usr/bin/env bash
# Show what a push would publish that may not belong in an English repository
# whose plan is kept elsewhere. It only shows; the reader judges each line.
#
#   check-push.sh RANGE [WORD ...]
#
#   RANGE   commits about to be pushed: origin/main..HEAD, or HEAD for the
#           first push of a repository
#   WORD    also show lines with this text, in any case (the name of a
#           repository that code was taken from)
#
# Reads the commit messages, the paths and the added lines of every commit,
# so that something added and removed again within the range is seen too.
# In lock files, IDs such as D12 are not looked for, since hashes match by
# chance; everything else is.
#
# Exits 0 when everything was read, with or without matches, and with an
# error when it could not be: an unknown or empty range, a failing git, or
# output of git that it does not understand.
set -euo pipefail

if [ $# -lt 1 ]; then
  echo "usage: check-push.sh RANGE [WORD ...]" >&2
  exit 2
fi
range=$1
shift

count=$(git rev-list --count --end-of-options "$range" --)
if [ "$count" -eq 0 ]; then
  echo "check-push: no commits in $range" >&2
  exit 2
fi

# Merges show only what resolving their conflicts changed: the commits they
# bring in are in the range themselves. Perl, since macOS's grep has no
# Unicode scripts and rg may not be on PATH
git -c core.quotePath=false -c log.showSignature=false log -p --no-color --no-ext-diff --no-textconv \
  --diff-merges=remerge --submodule=short --src-prefix=a/ --dst-prefix=b/ \
  --format='%x01%h%n%B%x02' --end-of-options "$range" -- |
  perl -e '
    use strict; use warnings FATAL => "uninitialized";
    binmode STDIN, ":raw"; binmode STDOUT, ":utf8";
    my $count = shift @ARGV;
    my @words = map { my $w = $_; utf8::decode($w); $w } grep { length } @ARGV;
    my $words = join "|", map { quotemeta } @words;
    my (@japanese, @plan, @named, @binary);
    my ($seen, $state, $sha, $path, $lock) = (0, "", "", "", 0);

    sub look {
      my ($where, $text, $lock) = @_;
      my $line = "$sha $where: " . (length $text > 200 ? substr($text, 0, 200) . "..." : $text);
      push @japanese, $line if $text =~ /[\p{Hiragana}\p{Katakana}\p{Han}]/;
      push @plan, $line
        if (!$lock && $text =~ /\b[DQV][0-9]{1,3}\b/)
        || $text =~ /\b(?:gist|mock|the plan|design doc|(?:stage|phase) ?[0-9]+[a-z]?|[0-9]{2}-[a-z0-9]+(?:-[a-z0-9]+)*\.(?:md|html|m?js|sh|py))\b/i;
      push @named, $line if length $words && $text =~ /$words/i;
    }

    while (my $l = <STDIN>) {
      chomp $l;
      utf8::decode($l);   # a line that is not UTF-8 stays as bytes
      if ($state ne "message" && $l =~ /^\x01(.*)/) {
        ($sha, $state, $path) = ($1, "message", ""); $seen++;
      } elsif ($state eq "message") {
        if ($l =~ s/\x02$//) { $state = "header" }
        look("message", $l) if length $l;
      } elsif ($l =~ /^diff --git (.*)$/) {
        # Git puts a path with a quote or a backslash in quotes
        ($path, $state) = ($1, "header");
        $path = $1 if $path =~ /^a\/.* b\/(.*)$/;
        $lock = $path =~ m{(?:^|/)(?:go\.sum|flake\.lock|Cargo\.lock|uv\.lock|bun\.lock|yarn\.lock|package-lock\.json|pnpm-lock\.yaml)$};
        look("path", $path);
      } elsif ($state eq "header") {
        if ($l =~ /^@@/) { $state = "hunk" }
        elsif ($l =~ /^Binary files .* differ$/) { push @binary, "$sha $path" }
      } elsif ($l =~ /^\+(.*)/) {
        look($path, $1, $lock);
      } elsif (length $l && $l !~ /^[-+ \\@]/) {
        die "check-push: cannot read this line of git log in $sha: $l\n";
      }
    }
    die "check-push: read $seen of $count commits\n" if $seen != $count;

    my @parts = (["Japanese", \@japanese], ["May refer to the plan", \@plan],
                 ["Binary files, open each", \@binary]);
    push @parts, ["Words given", \@named] if @words;
    print "$count commits read\n";
    for (@parts) {
      my ($title, $lines) = @$_;
      print "\n$title: ", scalar @$lines, "\n", map { "  $_\n" } @$lines;
    }
  ' "$count" "$@"
