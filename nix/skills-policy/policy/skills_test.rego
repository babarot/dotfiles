package skills

import rego.v1

meta := {"name": "wait", "description": "Wait. Use when waiting.", "metadata": {"category": "track"}}

# The rules that a skill at path with this frontmatter breaks
broken(path, frontmatter) := rules if {
	rules := {v.rule | some v in deny} with input as {"documents": [{
		"path": path,
		"name": "SKILL.md",
		"meta": frontmatter,
		"blocks": [],
		"links": [],
	}]}
}

own := "home/skills/wait/SKILL.md"

# object.union alone would merge a map into the one already there
with_field(key, value) := object.union(object.remove(meta, [key]), {key: value})

test_valid if {
	broken(own, meta) == set()
	broken("nix/home-manager/tools/x/wait/SKILL.md", meta) == set()
}

test_no_frontmatter if broken(own, {}) == {"name", "description", "category"}

test_name_is_the_directory if {
	broken(own, with_field("name", "waits")) == {"name"}
	broken(own, with_field("name", 1)) == {"name"}
	broken(own, object.remove(meta, ["name"])) == {"name"}
}

repeated(n) := concat("", ["a" | some _ in numbers.range(1, n)])

test_name_format if {
	every name in ["Wait", "wait_for", "-wait", "wait-", "wait--for", "1.0", repeated(65)] {
		broken(sprintf("home/skills/%s/SKILL.md", [name]), with_field("name", name)) == {"name"}
	}
	broken(sprintf("home/skills/%s/SKILL.md", [repeated(64)]), with_field("name", repeated(64))) == set()
}

test_description if {
	every value in ["", "  ", 1, null, repeated(1025)] {
		broken(own, with_field("description", value)) == {"description"}
	}
	broken(own, with_field("description", repeated(1024))) == set()
	broken(own, object.remove(meta, ["description"])) == {"description"}
}

test_known_key if {
	broken(own, with_field("argument-hint", "[id]")) == set()
	broken(own, with_field("argument_hint", "[id]")) == {"known-key"}
	broken(own, with_field("category", "track")) == {"known-key"}
}

test_metadata if {
	broken(own, with_field("metadata", {"category": "track", "since": 1})) == {"metadata"}
	broken(own, with_field("metadata", {"category": "track", "since": "1"})) == set()
	broken(own, with_field("metadata", "track")) == {"metadata", "category"}
	broken(own, with_field("metadata", null)) == {"metadata", "category"}
}

test_category if {
	broken(own, with_field("metadata", {"category": "status"})) == {"category"}
	broken(own, with_field("metadata", {})) == {"category"}
	broken(own, object.remove(meta, ["metadata"])) == {"category"}
}

test_repo_skill_needs_no_category if {
	path := ".claude/skills/wait/SKILL.md"
	broken(path, object.remove(meta, ["metadata"])) == set()
	broken(path, object.remove(meta, ["name", "metadata"])) == {"name"}
}
