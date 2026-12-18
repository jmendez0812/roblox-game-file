"""The Wheels, Tires & Brakes wing: Aero's floor, walls, ceiling and lights, spaced for this wing by wing_shell.py,
and SKINS for its props, as aero_bay.py has. Places are in each prop's own space: origin on the floor at its center,
front toward -Y. Each `at` is where the model's own bottom center goes.

The alignment rack keeps its Parts: cars drive onto it, so its look must match its collision exactly. The hero car
on it is a car, not a prop to dress.
"""

from garage import wing_shell
from garage.aero_bay import Place

globals().update(wing_shell.room("Wheels", __name__))


def _with_glow(asset):
    return [Place(asset), Place(asset + "Glow")]


SKINS = {
    "WheelRack": _with_glow("WheelRack") + [Place("WheelSet", (0, -0.085, 0.6))],
    "TireRack": [Place("TireRack"), Place("TireSet", (0.015, 0, 0.6))],
    # The brake sets' shadow dropped Studio to 5 fps in this wing (199 ms a frame); flat on a board it barely shows.
    "BrakeBoard": _with_glow("BrakeBoard") + [Place("BrakeSet", (0.1, -0.425, 4.1), shadow=False)],
    "TireChanger": [Place("TireChanger", (0, -0.225, 0))],
    "WheelBalancer": [Place("WheelBalancer", (1.1, 0, 0))],
    "TireStack": [Place("TireStack")],
}
