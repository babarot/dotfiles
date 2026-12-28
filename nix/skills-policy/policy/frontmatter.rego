# What the Agent Skills spec (https://agentskills.io/specification) asks of
# the frontmatter. Agents do not report what breaks it: they skip the skill
# or the field.
package skills

import rego.v1

# The spec's keys and Claude Code's
# (https://code.claude.com/docs/en/skills). Claude Code ignores a key it does
# not know without a word, so a misspelled one would go unnoticed. Add a key
# here when Claude Code gets a new one.
known_keys := {
	"agent",
	"allowed-tools",
	"argument-hint",
	"arguments",
	"background",
	"compatibility",
	"context",
	"description",
	"disable-model-invocation",
	"disallowed-tools",
	"effort",
	"hooks",
	"license",
	"metadata",
	"model",
	"name",
	"paths",
	"shell",
	"user-invocable",
	"when_to_use",
}

directory(doc) := segments[count(segments) - 2] if segments := split(doc.path, "/")

deny contains {"rule": "name", "path": doc.path, "line": 1, "message": msg} if {
	some doc in input.documents
	name := object.get(doc.meta, "name", "")
	name != directory(doc)
	msg := sprintf("set name to the directory's name, %q (it is %q)", [directory(doc), sprintf("%v", [name])])
}

deny contains {"rule": "name", "path": doc.path, "line": 1, "message": msg} if {
	some doc in input.documents
	dir := directory(doc)
	not valid_name(dir)
	msg := sprintf("rename the directory %q: up to 64 lowercase letters, digits and single hyphens between them", [dir])
}

valid_name(name) if {
	regex.match(`^[a-z0-9]+(-[a-z0-9]+)*$`, name)
	count(name) <= 64
}

deny contains {"rule": "description", "path": doc.path, "line": 1, "message": msg} if {
	some doc in input.documents
	not valid_description(object.get(doc.meta, "description", ""))
	msg := "write a description of 1 to 1024 characters, saying what the skill does and when to use it"
}

valid_description(description) if {
	is_string(description)
	trim_space(description) != ""
	count(description) <= 1024
}

deny contains {"rule": "known-key", "path": doc.path, "line": 1, "message": msg} if {
	some doc in input.documents
	some key, _ in doc.meta
	not key in known_keys
	msg := sprintf("%q is not a key agents read; fix the spelling, or put a key of your own under metadata", [key])
}
