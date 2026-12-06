# Helper mirror

These files are version-controlled copies of the installed rice helpers:

- `bin/*` → `~/.local/bin/`
- `lib/*.py` → `~/.local/share/rice/`

Edit here, then run `make install-helpers` from the rice root. When a helper was
changed directly in the live location, `make sync-helpers` copies the live files
back into this mirror. `make check` compiles the installed helpers.
