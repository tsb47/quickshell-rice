PYTHON ?= python3

.PHONY: check schema smoke fmt install-helpers sync-helpers

# Fast, offline checks: schema drift, generated defaults and helper syntax.
check:
	$(PYTHON) tests/test_schema.py
	$(PYTHON) tools/gen_schema.py --check
	$(PYTHON) tests/check_helpers.py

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

# Copy live helper edits back into the mirror (use before committing).
sync-helpers:
	@for f in rice-stage rice-agent rice-fetch rice-dropdown rice-launcher \
	          rice-battery-effects rice-power-policy rice-audio-watch rice-health \
	          rice-wallpaper rice-wallpaper-sync rice-lock-theme; do \
	    cp "$(HOME)/.local/bin/$$f" helpers/bin/; \
	done
	@for f in rice_settings.py rice_config.py rice_wallpapers.py; do \
	    cp "$(HOME)/.local/share/rice/$$f" helpers/lib/; \
	done
