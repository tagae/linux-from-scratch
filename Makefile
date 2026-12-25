.PHONY: \
	fetch \
	tools-bootstrap \
	tools \
	system \
	image \
	qemu \
	test \
	invalidate \
	sign \
	clean distclean pristine \
	FORCE \
	docker-tools-bootstrap \
	docker-tools \
	docker-system \
	docker-image \
	docker-qemu \
	docker-test \
	docker-dev \
	docker-invalidate \
	docker-clean docker-distclean docker-pristine

# Keep all intermediate files, in particular image/*.img. Otherwise, make deletes them.
.SECONDARY:

# The `test` goal covers the whole chain for LFS_PROFILE (virt-systemd by default): tools, system,
# image, and the tests in QEMU.
.DEFAULT_GOAL := test

# Whatever depends on FORCE is out of date, as FORCE is never up to date.
FORCE:

# The release of this project that systems are made as, which the image records (os-release's
# VERSION, the SBOM): the version of the tree, from its tags and commits (bin/version). Computed here,
# as the containers have no .git. Empty outside a git checkout.
ifeq ($(origin LFS_RELEASE),undefined)
LFS_RELEASE := $(shell bin/version)
endif
export LFS_RELEASE

# User for the regular account. Defaults to the current user.
LFS_USER ?= $(USER)
export LFS_USER

# Making an image gives the system's files to root, which needs root access.
# The variables are named, as sudo-rs, some distributions' sudo, ignores a bare --preserve-env.
SUDO ?= sudo --preserve-env=$(subst $(space),$(comma),$(strip $(image_variables)))
image_variables = LFS_PROFILE LFS_RELEASE LFS_USER LFS_PASSWORD LFS_ROOT_PASSWORD LFS_TIMEZONE \
    LFS_KEYMAP LFS_STATE_DIR LFS_WORK_DIR LFS_DOWNLOAD_DIR LFS_ARCHIVE_DIR LFS_TOOL_DIR LFS_IMAGE_DIR
comma := ,
space := $(subst ,, )

# The system that the default targets build.
LFS_PROFILE ?= virt-systemd

# Default targets.
system: $(LFS_PROFILE)-system
image: image/$(LFS_PROFILE).img
qemu: $(LFS_PROFILE)-qemu
test: $(LFS_PROFILE)-test

# Downloads the sources of every package, for every profile.
fetch:
	for profile in $(profiles); do \
		LFS_PROFILE=$$profile ./lfs fetch || exit 1; \
	done

# The tools run on the build machine, whatever the system is: they are built once, and every system
# uses them, so that systems can be built at once (`make -j test pi0-trust-test`). No profile
# reaches them, whichever system's target asks for them first.
tools-bootstrap tools: export LFS_PROFILE =

# Build a minimal native toolchain using the host's toolchain.
tools-bootstrap: | archive
	# A native toolchain plus the temporary tools needed to build the rest.
	./lfs tools bootstrap

# Build the rest of the build tools with the bootstrapped ones.
tools: tools-bootstrap
	# Chapter 7: Building Additional Temporary Tools
	./lfs tools build

# What booting an image and testing it take of this computer, asked before the build: the targets are
# named for each profile, as make leaves those that only a pattern names for last.
profiles := $(basename $(notdir $(wildcard profile/*.sh)))
.PHONY: $(profiles:%=needs-qemu-%) $(profiles:%=needs-test-%)

$(profiles:%=needs-qemu-%): needs-qemu-%:
	@check/host $*

$(profiles:%=needs-test-%): needs-test-%:
	@check/host $* test

# The systems through Docker Compose (see Docker, below). These rules come before the plain ones, as
# `docker-virt-systemd-system` matches `%-system` too, and GNU Make 3.81, which macOS ships, takes the
# first rule that matches rather than the closest.
docker-%-system docker-%-image docker-%-qemu: export LFS_PROFILE = $*

docker-%-system: docker-tools
	# Chapter 5: Compiling a Cross-Toolchain
	# Chapter 8: Installing Basic System Software
	# Chapter 10: Making the LFS System Bootable
	docker compose run --rm scratch ./lfs system build

docker-%-image: docker-%-system
	# The scratch image has no sudo (no setuid mechanism, no /etc/passwd), so build as root.
	docker compose run --rm --user 0:0 scratch ./lfs image build

# The image built through Docker runs on the host.
docker-%-test: needs-test-% docker-%-image
	check/test $*

docker-%-qemu: needs-qemu-% docker-%-image
	./lfs qemu

%-system image/%.img %-qemu: export LFS_PROFILE = $*

# Build the system of the profile into the system tree.
%-system: tools
	# Chapter 5: Compiling a Cross-Toolchain
	# Chapter 8: Installing Basic System Software
	# Chapter 10: Making the LFS System Bootable
	./lfs system build

# Produce a disk image from the system tree.
image/%.img: %-system FORCE
	# The image directory is the user's, rather than root's.
	mkdir -p image
	$(SUDO) ./lfs image build

# Boot the image and run the tests of its profile, profile/<profile>/test/ (see check/test).
%-test: needs-test-% image/%.img
	check/test $*

# Boot the image in QEMU, with an interactive serial console.
%-qemu: needs-qemu-% image/%.img
	./lfs qemu

# The first build records what its archives are built from, which `make invalidate` compares with
# later. A copy of the sources without git has no such record, and builds all the same.
archive:
	bin/invalidate || mkdir -p $@

# Deletes the archives that what has changed since the last run makes stale, uncommitted changes
# included: a recipe runs again only when its archive is gone (see bin/invalidate).
invalidate:
	bin/invalidate

# Signs the SBOMs under image/, as they are, which vouches for their images too (see bin/sign).
sign:
	bin/sign

# The checks have a Makefile of their own.
include check/Makefile

clean:
	rm -rf work/

distclean: clean
	rm -rf tools/

pristine: distclean
	rm -rf archive/ download/ image/

#---===[ Docker ]===---

# docker-compose.yaml puts the checkout in the containers at the path that it has here, which it
# takes from PWD. A shell sets that, but `make -C` leaves it the caller's.
export PWD := $(CURDIR)

# Default Docker targets.
docker-system: docker-$(LFS_PROFILE)-system
docker-image: docker-$(LFS_PROFILE)-image
docker-qemu: docker-$(LFS_PROFILE)-qemu
docker-test: docker-$(LFS_PROFILE)-test

# Environment variables picked up automatically by Docker Compose.
.env:
	@echo HOST_UID=$$(id -u) >> $@
	@echo HOST_GID=$$(id -g) >> $@

docker-tools-bootstrap docker-tools: export LFS_PROFILE =

# The tools through Docker Compose, which the rules of the systems, above, start from.
# The bootstrap container builds the first tools,
# and the scratch container (nothing but those tools) builds the rest.
docker-tools-bootstrap: .env | archive
	# Directories mounted by Docker Compose.
	mkdir -p download work/bootstrap work/boot image
	# Native toolchain plus the temporary tools needed to run the scratch container.
	docker compose run --build --rm bootstrap ./lfs tools bootstrap

docker-tools: docker-tools-bootstrap
	# Chapter 7: Building Additional Temporary Tools
	docker compose run --build --rm scratch ./lfs tools build

docker-dev: .env
	# Directories mounted by Docker Compose, which would make a missing one as root's on Linux.
	mkdir -p work/boot
	docker compose run --rm --build dev

# The same, for the archives of the build through Docker Compose, whose containers are inputs too.
docker-invalidate:
	bin/invalidate

# Besides the directories, these remove the volumes that Docker Compose keeps in their place, which
# it names after its project: the checkout's directory, unless COMPOSE_PROJECT_NAME says otherwise.
compose_project = $$(docker compose config | yq -er .name)

docker-clean:
	project=$(compose_project) && docker volume rm -f "$${project}_work"

docker-distclean: docker-clean
	project=$(compose_project) && docker volume rm -f "$${project}_tools"

docker-pristine: docker-distclean
	docker compose down -v --remove-orphans
	rm -f .env
