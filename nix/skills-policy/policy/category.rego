# metadata, where the spec puts keys of one's own, and the one used here.
package skills

import rego.v1

# What a skill is for, to list the skills by
categories := {
	"agents", # work with other agents and sessions
	"explain", # write or show something to be read
	"plan", # design work before it starts
	"repo", # keep a repository in order and land changes in it
	"research", # find and read sources
	"track", # follow progress and changes
}

deny contains {"rule": "metadata", "path": doc.path, "line": 1, "message": "metadata must be a map of strings to strings"} if {
	some doc in input.documents
	"metadata" in object.keys(doc.meta)
	not string_map(doc.meta.metadata)
}

string_map(value) if {
	is_object(value)
	every item in value {
		is_string(item)
	}
}

deny contains {"rule": "category", "path": doc.path, "line": 1, "message": msg} if {
	some doc in input.documents

	# These are all for this repo, which is category enough
	not startswith(doc.path, ".claude/skills/")
	not categorized(doc)
	msg := sprintf("set metadata.category to one of %s", [concat(", ", sort(categories))])
}

categorized(doc) if doc.meta.metadata.category in categories
