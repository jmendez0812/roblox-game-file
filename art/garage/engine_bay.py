"""The Suspension, Engine & Interiors wing: Aero's floor, walls, ceiling and lights, spaced for this wing by wing_shell.py.

Its props keep their Parts until this module gets SKINS, as aero_bay.py has.
"""

from garage import wing_shell

globals().update(wing_shell.room("Engine", __name__))
