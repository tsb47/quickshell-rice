PYTHON ?= python3

.PHONY: check schema smoke fmt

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
