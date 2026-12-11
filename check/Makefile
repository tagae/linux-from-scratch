# Quality checks.

.PHONY: lint commit-lint sbom-check signature-check vulnerability-check

# The checks run the host's tools, which they find in PATH.

# Static checks that need no build: shell code, recipes, profiles and Markdown.
lint:
	check/lint

# The commits since the last version tag follow docs/commit-messages.md.
commit-lint:
	check/commit-messages

# Validates the SBOMs under image/ against the SPDX 2.3 model.
sbom-check:
	@set -- image/*.spdx.json; \
	[ -e "$$1" ] || { echo "No SBOM under image/: make an image" >&2; exit 1; }; \
	for sbom; do echo "$$sbom"; pyspdxtools --infile "$$sbom" || exit 1; done

# Verifies the signatures of the SBOMs under image/, and the images' digests (see check/signature).
signature-check:
	check/signature

# Scans the SBOMs under image/ for vulnerabilities with Grype and OSV-Scanner.
vulnerability-check:
	check/vulnerabilities
