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
	@command -v qmlformat >/dev/null 2>&1 || { echo "qmlformat not installed (qt6-declarative-dev-tools)"; exit 1; }
	qmlformat -i $$(git ls-files '*.qml')

# Install the version-controlled helper mirror to the live locations.
install-helpers:
	install -m 755 helpers/bin/* $(HOME)/.local/bin/
	install -m 644 helpers/lib/*.py $(HOME)/.local/share/rice/
	rm -rf $(HOME)/.local/share/rice/rice_services
	cp -a helpers/lib/rice_services $(HOME)/.local/share/rice/

# Copy live helper edits back into the mirror (use before committing).
sync-helpers:
	@for f in rice-stage rice-agent rice-fetch rice-dropdown rice-launcher \
	          rice-battery-effects rice-power-policy rice-audio-watch rice-health \
	          rice-wallpaper rice-wallpaper-sync rice-lock-theme rice-weather \
	          rice-display rice-notifications rice-notification-feed rice-display-autoload \
	          rice-watch rice-theme rice-system rice-agent-crash-notify rice-start rice-nightlight; do \
	    cp "$(HOME)/.local/bin/$$f" helpers/bin/; \
	done
	@for f in rice_settings.py rice_config.py rice_wallpapers.py rice_presets.py rice_watch.py; do \
	    cp "$(HOME)/.local/share/rice/$$f" helpers/lib/; \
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
