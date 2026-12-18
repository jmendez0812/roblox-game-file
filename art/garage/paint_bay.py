"""The Paint, Wraps, Lights & Window Tint wing: Aero's floor, walls, ceiling and lights, spaced for this wing by wing_shell.py.

Its props keep their Parts until this module gets SKINS, as aero_bay.py has.
"""

from garage import wing_shell

globals().update(wing_shell.room("Paint", __name__))
