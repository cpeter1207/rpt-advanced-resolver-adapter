.DEFAULT_GOAL := all
ARCH := $(shell dpkg --print-architecture)
PACKAGE := $(shell dpkg-parsechangelog -S Source)
PACKAGE_VERSION ?= $(shell dpkg-parsechangelog -S Version)
SOURCE := $(PACKAGE)-$(PACKAGE_VERSION)
TARGET ?= target
COVERAGE_TOOLCHAIN ?= nightly-2025-06-24
export COVERAGE_TOOLCHAIN
export RUSTFLAGS ?= -Dwarnings
export RUSTDOCFLAGS ?= -Dwarnings

.PHONY: dist debian-package-check deps all quality lint static-analysis docs test platform-verify coverage
all: deps
	cargo build --locked --offline

deps:
	cargo fetch --locked

quality: lint static-analysis docs

lint:
	cargo fmt --all -- --check
	shellcheck scripts/*.sh

static-analysis: deps
	cargo clippy --locked --offline --all-targets -- -D warnings
	$(CC) -std=c11 -Wall -Wextra -Werror -Irust/resolver-adapter/include -fsyntax-only tests/abi_smoke.c tests/dns_fixture.c

docs: deps
	cargo doc --locked --offline --no-deps
	mkdir -p build/docs
	doxygen Doxyfile

test: all
	cargo test --locked --offline --all-targets
	$(CC) -std=c11 -Wall -Wextra -Werror -Irust/resolver-adapter/include tests/abi_smoke.c tests/dns_fixture.c -Wl,--export-dynamic-symbol=res_query -ldl -o $(TARGET)/abi_smoke
	$(TARGET)/abi_smoke "$(CURDIR)/$(TARGET)/debug/librptadv_resolver_adapter.so"

platform-verify: deps
ifeq ($(ARCH),amd64)
	sh scripts/coverage.sh --run
else
	$(MAKE) test
endif
	$(MAKE) debian-package-check

coverage:
	sh scripts/coverage.sh --verify

dist:
	mkdir -p build
	tar --transform 's,^,$(SOURCE)/,' -czf build/$(SOURCE).tar.gz \
	    COPYING Cargo.lock Cargo.toml Doxyfile Makefile README.md RELEASE-SOURCE.* \
	    $(wildcard rust-toolchain.toml) .github containers debian rust scripts tests

debian-package-check: deps dist
	sh scripts/package-check.sh "build/$(SOURCE).tar.gz"
