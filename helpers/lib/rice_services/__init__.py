"""Rice background services hosted by one supervisor process.

Each module keeps its own policy and can also run standalone through the
matching ``rice-*`` command. The supervisor only owns process lifetime and the
shared GLib loop, so services stay independent and testable.
"""
