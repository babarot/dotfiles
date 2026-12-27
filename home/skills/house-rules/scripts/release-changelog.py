# usage: python3 -I release-changelog.py CHANGELOG.md NOTES.md v0.1.0
# Puts the notes right below the heading of the version. Run twice, it changes nothing.
import re
import sys

if len(sys.argv) != 4:
    sys.exit("usage: release-changelog.py CHANGELOG.md NOTES.md VERSION")
path, notes_path, version = sys.argv[1:]
with open(path, encoding="utf-8") as f:
    changelog = f.read()
with open(notes_path, encoding="utf-8") as f:
    notes = f.read().strip()
if not notes:
    sys.exit(f"{notes_path} is empty")
heads = re.findall(r"(?m)^## \[" + re.escape(version) + r"\]\(.*$", changelog)
if len(heads) != 1:
    sys.exit(f"{path} has {len(heads)} headings of {version}; has tagpr made the pull request again?")
if notes not in changelog:
    with open(path, "w", encoding="utf-8") as f:
        f.write(changelog.replace(heads[0], heads[0] + "\n\n" + notes, 1))
