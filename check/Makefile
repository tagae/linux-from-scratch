# Quality checks.

.PHONY: lint commit-lint sbom-check signature-check vulnerability-check

# Fetches a program that a check pins: the archive at the URL $(1), which must have the SHA-256 $(2),
# for the platform $(3), holds it under the name of the target.
define fetch_program
	@[ -n "$(2)" ] || { echo "No pinned $(@F) for $(3)" >&2; exit 1; }
	mkdir -p $(@D)
	curl -sSfLo $(@D)/archive.tar.gz $(1)
	echo "$(2)  $(@D)/archive.tar.gz" | shasum -a 256 -c
	tar -xzf $(@D)/archive.tar.gz -C $(@D) $(@F)
	rm $(@D)/archive.tar.gz
endef

# Static checks that need no build: shell code, recipes, profiles and Markdown (needs dash and
# shellcheck, and fetches rumdl, whose rules change between releases).
RUMDL_VERSION := 0.3.10
rumdl_platform := $(subst arm64,aarch64,$(shell uname -m))-$(subst darwin,apple-darwin,$(subst linux,unknown-linux-musl,$(shell uname -s | tr A-Z a-z)))
rumdl_sha256_aarch64-apple-darwin := cc4980510625d9e676aa54608f0fdb3f50a157b7791cf4cef64994b11646bbe5
rumdl_sha256_x86_64-apple-darwin := c454cfb398a05afd7485b6651040fbc92c1583b2a8c8f4f42b073aef7c4bc8f1
rumdl_sha256_aarch64-unknown-linux-musl := 94c1cd32b52a44a52346a21661bb869dd2386f226b37c50c4ec7f19dfe1d182c
rumdl_sha256_x86_64-unknown-linux-musl := ecd0a42518ccf38943d5f80db6e866954b5bd64780d4651eda1a9c731ae6fdc8
rumdl := work/check/rumdl-$(RUMDL_VERSION)/rumdl

$(rumdl):
	$(call fetch_program,https://github.com/rvben/rumdl/releases/download/v$(RUMDL_VERSION)/rumdl-v$(RUMDL_VERSION)-$(rumdl_platform).tar.gz,$(rumdl_sha256_$(rumdl_platform)),$(rumdl_platform))

lint: $(rumdl)
	check/lint $(rumdl)

# The commits since the last version tag follow docs/commit-messages.md.
commit-lint:
	check/commit-messages

# Validates the SBOMs under image/ against the SPDX 2.3 model.
SPDX_TOOLS_VERSION := 0.8.5
pyspdxtools := work/check/spdx-tools-$(SPDX_TOOLS_VERSION)/bin/pyspdxtools

$(pyspdxtools):
	python3 -m venv $(abspath $(dir $@)..)
	$(dir $@)pip install --quiet --disable-pip-version-check spdx-tools==$(SPDX_TOOLS_VERSION)

sbom-check: $(pyspdxtools)
	@set -- image/*.spdx.json; \
	[ -e "$$1" ] || { echo "No SBOM under image/: make an image" >&2; exit 1; }; \
	for sbom; do echo "$$sbom"; $(pyspdxtools) --infile "$$sbom" || exit 1; done

# Verifies the signatures of the SBOMs under image/, and the images' digests (see check/signature).
signature-check:
	check/signature

# Scans the SBOMs under image/ for vulnerabilities with Grype.
GRYPE_VERSION := 0.121.3
grype_platform := $(shell uname -s | tr A-Z a-z)_$(subst x86_64,amd64,$(subst aarch64,arm64,$(shell uname -m)))
grype_sha256_darwin_amd64 := 65bfb1b3b30d32e9dab156a60003c7146e619f649992be227bf09c9ccbf44f7e
grype_sha256_darwin_arm64 := 54336f2cd8cdee8b3d8ea83462561ff7fa9293498054c7c53a193db44bfea4c8
grype_sha256_linux_amd64 := e9da18cc1429e786722e32161288103600efffd8e483c90761f90485bd1bec85
grype_sha256_linux_arm64 := b7815598d48da78bfd16f5b98ef28e1bb09c03d34fc8c3e350f99b6ccb3c7cba
grype := work/check/grype-$(GRYPE_VERSION)/grype

$(grype):
	$(call fetch_program,https://github.com/anchore/grype/releases/download/v$(GRYPE_VERSION)/grype_$(GRYPE_VERSION)_$(grype_platform).tar.gz,$(grype_sha256_$(grype_platform)),$(grype_platform))

vulnerability-check: $(grype)
	check/vulnerabilities $(grype)
