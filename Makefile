PYTHON ?= python3
QMLFORMAT ?= $(shell command -v qmlformat 2>/dev/null || echo /usr/lib/qt6/bin/qmlformat)
QMLLINT ?= $(shell command -v qmllint 2>/dev/null || echo /usr/lib/qt6/bin/qmllint)
QMLTYPES ?= tools/qmltypes

.PHONY: check schema smoke fmt fmt-check lint install-helpers sync-helpers test-js

# Fast, offline checks: schema drift, generated defaults and helper syntax.
check:
	$(PYTHON) tests/test_schema.py
	$(PYTHON) tools/gen_schema.py --check
	$(PYTHON) tests/check_helpers.py
	$(PYTHON) tests/test_helpers.py
	node --test tests/test_js.mjs
	$(MAKE) fmt-check
	$(PYTHON) tools/gen_qmldir.py --check
	$(MAKE) lint

# Pure JavaScript unit tests for the launcher, wallpaper, schema and registry.
test-js:
	node --test tests/test_js.mjs

# Rewrite the generated defaults block in Schema.js from rice_settings.py.
schema:
	$(PYTHON) tools/gen_schema.py

# Boot this shell in a private nested Hyprland with an isolated look.json and
# exercise the settings, launcher and drawer routes. Needs the live session.
smoke:
	$(PYTHON) tests/smoke.py

# Optional: requires qmlformat from qt6-declarative-dev-tools.
fmt:
	@[ -x "$(QMLFORMAT)" ] || { echo "qmlformat not installed (qt6-declarative-dev-tools)"; exit 1; }
	$(QMLFORMAT) -i $$(git ls-files '*.qml' | grep -v '^tools/qmltypes/')

# Install the version-controlled helper mirror to the live locations.
install-helpers:
	mkdir -p $(HOME)/.local/bin $(HOME)/.local/share/rice
	@for file in helpers/bin/*; do [ -f "$$file" ] && install -m 755 "$$file" $(HOME)/.local/bin/; done
	rm -rf $(HOME)/.local/share/rice/rice_services
	cp -a helpers/lib/. $(HOME)/.local/share/rice/
	find $(HOME)/.local/share/rice -name __pycache__ -type d -prune -exec rm -rf {} + 2>/dev/null || true

# Copy live helper edits back into the mirror (use before committing).
sync-helpers:
	@for path in $$(git ls-files 'helpers/bin/*'); do \
	    name=$${path##*/}; \
	    if [ -f "$(HOME)/.local/bin/$$name" ]; then cp "$(HOME)/.local/bin/$$name" "$$path"; fi; \
	done
	@for path in $$(git ls-files 'helpers/lib/*.py'); do \
	    name=$${path##*/}; \
	    if [ -f "$(HOME)/.local/share/rice/$$name" ]; then cp "$(HOME)/.local/share/rice/$$name" "$$path"; fi; \
	done
	@rm -rf helpers/lib/rice_services
	@cp -a "$(HOME)/.local/share/rice/rice_services" helpers/lib/

# Fail when a tracked QML file is not qmlformat-clean (no files are modified).
fmt-check:
	@for f in $$(git ls-files '*.qml' | grep -v '^tools/qmltypes/'); do \
	    $(QMLFORMAT) "$$f" 2>/dev/null | diff -q - "$$f" >/dev/null || { echo "not formatted: $$f"; exit 1; }; \
	done

# Quickshell is linked statically here and ships no qmltypes, so qmllint cannot
# resolve Quickshell.*. Provide QMLTYPES=/path/to/qmltypes to enable it.
lint:
	@$(QMLLINT) -I "$(QMLTYPES)" -I /usr/lib/x86_64-linux-gnu/qt6/qml $$(git ls-files '*.qml' | grep -v '^tools/qmltypes/')
