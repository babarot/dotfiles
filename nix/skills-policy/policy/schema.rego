# The version of regomark's input these policies read, and their rules.
package skills

import rego.v1

schema_version := 4

rule_ids := {"name", "description", "known-key", "metadata", "category"}
