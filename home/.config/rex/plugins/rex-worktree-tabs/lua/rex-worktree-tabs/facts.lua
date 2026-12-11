-- What the pickers show about a repository or a worktree: the last
-- conversation with Claude Code there, and where its branch stands. Each is
-- gathered for all of them in one command, as the picker opens only after it.
-- run(argv) runs a command on the session's host and returns its output, or
-- nil when it fails; whatever can't be found is then left out of the picker.
local M = {}

-- Claude Code keeps a directory of transcripts per working directory, named
-- after its path with everything but letters and digits made a dash. The time
-- is read from the last message: a transcript is also written to without one.
--
-- Arguments, in threes: an id, "at" or "under", and a directory. Prints the
-- id and the time of the last message in or under that directory. Of nested
-- directories, the longest takes a transcript; one given for several ids, as
-- for two repositories of the same name, counts for none.
local HISTORY = [[
use strict;
my $top = ($ENV{CLAUDE_CONFIG_DIR} || "$ENV{HOME}/.claude") . "/projects";
my (%at, %under, %files);
while (my ($id, $how, $dir) = splice @ARGV, 0, 3) {
  $dir =~ s/^~(?=\/)/$ENV{HOME}/;
  utf8::decode($dir);
  $dir =~ s/[^A-Za-z0-9]/-/g;
  if ($how eq "at") { push @{$at{$dir}}, $id } else { push @{$under{"$dir-"}}, $id }
}
my @under = sort { length $b <=> length $a } keys %under;
opendir my $d, $top or exit;
for my $name (readdir $d) {
  my $ids = $at{$name};
  if (!$ids) {
    for (@under) { if (index($name, $_) == 0) { $ids = $under{$_}; last } }
  }
  next unless $ids && @$ids == 1;
  my @found = map { [(stat)[9], $_] } glob "\Q$top/$name\E/*.jsonl";
  push @{$files{$_}}, @found for @$ids;
}
for my $id (keys %files) {
  my $last = "";
  my $left = 5;
  for (sort { $b->[0] <=> $a->[0] } @{$files{$id}}) {
    last if $left-- == 0;
    my $time = last_message($_->[1]);
    $last = $time if $time gt $last;
  }
  print "$id\t$last\n" if $last;
}
sub last_message {
  open my $h, "<", shift or return "";
  my $size = -s $h;
  for my $part (1 << 16, 1 << 20) {
    seek $h, $size > $part ? $size - $part : 0, 0;
    read $h, my $text, $part;
    for (reverse split /\n/, $text) {
      return $1 if /"type":"(?:user|assistant)"/ && /.*"timestamp":"([^"]+)"/;
    }
    last if $size <= $part;
  }
  return "";
}
]]

-- The time of a UTC timestamp such as 2026-12-11T14:03:22.123Z. os.time
-- reads a table as local time, so the days are counted here.
local function epoch(stamp)
  local y, mo, d, h, mi, s = stamp:match("^(%d+)-(%d+)-(%d+)T(%d+):(%d+):(%d+)")
  if not y then return end
  y, mo = tonumber(y), tonumber(mo)
  if mo <= 2 then y, mo = y - 1, mo + 12 end
  local days = 365 * y + math.floor(y / 4) - math.floor(y / 100) + math.floor(y / 400)
    + math.floor((153 * (mo - 3) + 2) / 5) + d - 719469
  return days * 86400 + h * 3600 + mi * 60 + s
end

-- places is a list of { id, "at" or "under", directory }. Returns the time of
-- the last conversation by id.
function M.conversations(run, places)
  local argv = { "perl", "-e", HISTORY }
  for _, p in ipairs(places) do
    for i = 1, 3 do argv[#argv + 1] = tostring(p[i]) end
  end
  local times = {}
  for id, stamp in (run(argv) or ""):gmatch("([^\t\n]+)\t([^\n]+)") do times[id] = epoch(stamp) end
  return times
end

-- Arguments: checkouts. Prints for each its path, branch, the default branch,
-- and how many commits it is ahead of and behind that, which is the remote's
-- and the local one together: a commit in either is not ahead.
-- It runs Git as few times as it can, as that is most of the wait: twice for a
-- checkout on the default branch.
local BRANCHES = [[
[ $# -gt 0 ] || exit 0
printf '%s\0' "$@" | xargs -0 -n 1 -P 16 sh -c '
path=$1
cd "$path" 2>/dev/null || exit 0
set -- $(git rev-parse --abbrev-ref HEAD refs/remotes/origin/HEAD 2>/dev/null)
branch=${1:-HEAD} remote=$2
[ "$branch" != HEAD ] || branch=detached
case $remote in origin/?*) ;; *) remote= ;; esac
main=${remote#origin/}
ahead=0 behind=0
if [ -n "$main" ] && [ "$branch" = "$main" ]; then
  set -- $(git rev-list --left-right --count "$remote...HEAD" 2>/dev/null)
  behind=$1 ahead=$2
else
  set --
  [ -z "$remote" ] || set -- "$remote"
  for name in ${main:-main master}; do
    git show-ref --verify -q "refs/heads/$name" || continue
    main=$name
    [ "$name" = "$branch" ] || set -- "$@" "refs/heads/$name"
    break
  done
  if [ $# -gt 0 ]; then
    ahead=$(git rev-list --count HEAD --not "$@" 2>/dev/null)
    behind=$(git rev-list --count "$@" --not HEAD 2>/dev/null)
  fi
fi
printf "%s\t%s\t%s\t%s\t%s\n" "$path" "$branch" "$main" "${ahead:-0}" "${behind:-0}"
' rex-worktree-tabs
exit 0
]]

-- Returns, by path, the branch, whether it is the default one, and how far it
-- is from that ("↑2 ↓1", or "" when level). The remote's is as last fetched.
function M.branches(run, paths)
  local argv = { "sh", "-c", BRANCHES, "rex-worktree-tabs" }
  for _, path in ipairs(paths) do argv[#argv + 1] = path end
  local found = {}
  for path, branch, main, ahead, behind in
    (run(argv) or ""):gmatch("([^\t\n]+)\t([^\t\n]*)\t([^\t\n]*)\t(%d+)\t(%d+)") do
    local apart = {}
    if ahead ~= "0" then apart[#apart + 1] = "↑" .. ahead end
    if behind ~= "0" then apart[#apart + 1] = "↓" .. behind end
    found[path] = { branch = branch, default = branch == main,
      ahead = tonumber(ahead), apart = table.concat(apart, " ") }
  end
  return found
end

-- How long ago a time was, in one unit.
function M.ago(time, now)
  local s = math.max(0, now - time)
  if s < 3600 then return math.max(1, math.floor(s / 60)) .. "m ago" end
  if s < 86400 then return math.floor(s / 3600) .. "h ago" end
  if s < 60 * 86400 then return math.floor(s / 86400) .. "d ago" end
  if s < 730 * 86400 then return math.floor(s / (30 * 86400)) .. "mo ago" end
  return math.floor(s / (365 * 86400)) .. "y ago"
end

return M
