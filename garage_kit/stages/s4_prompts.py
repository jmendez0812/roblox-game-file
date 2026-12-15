"""Stage 4 — ProximityPrompt text for every interactive prop.

Each instance prop `prompt` becomes the ProximityPrompt's ActionText and
`prompt_object` its ObjectText (GaragePrompts.luau). Stage 3 props are
tagged through Plan.prop_updates (the Stage 3 plan itself is unchanged);
Stage 4 props are tagged in place.

Rules (by prop def name):
  * PROMPTS: every instance of the def gets the prompt, unless it already has one;
  * lifts get "Customize Car" only on player spawn slots (hero-car slots get the
    car's own "Inspect ..." prompt instead);
  * hero cars: "Inspect <style>"; the dyno pull stays on the dyno console.
Roblox shows one prompt per key at a time (Exclusivity OnePerButton), so a
wall of racks with the same prompt only ever shows the nearest one.
"""

from __future__ import annotations

import re
from dataclasses import replace

from ..plan import Plan
from .s4_site import Site4

# def name -> (ActionText, ObjectText)
PROMPTS: dict[str, tuple[str, str]] = {
    "AlignmentRack": ("Run Wheel Alignment", "Alignment Rack"),
    "WheelRack": ("Browse Rims", "Wheel Rack"),
    "TireRack": ("Browse Tires", "Tire Rack"),
    "BrakeBoard": ("Browse Brake Kits", "Brake Display"),
    "TireChanger": ("Mount Tires", "Tire Changer"),
    "WheelBalancer": ("Balance Wheels", "Wheel Balancer"),
    "PaintBoothFitout": ("Start Paint Job", "Paint Booth"),
    "SwatchWall": ("Choose Paint Colour", "Paint Swatches"),
    "WrapRollRackA": ("Browse Wraps", "Wrap Rolls"),
    "WrapRollRackB": ("Browse Wraps", "Wrap Rolls"),
    "WrapTable": ("Design Custom Wrap", "Wrap Table"),
    "LightDisplay": ("Browse Lights", "Headlights & Taillights"),
    "TintToolCart": ("Apply Window Tint", "Tint Tools"),
    "EnginePallet": ("Browse Engines", "Engine Pallet"),
    "EngineStand": ("Inspect Engine", "Engine Stand"),
    "CoiloverBoard": ("Browse Coilovers", "Suspension Display"),
    "SteeringBoard": ("Browse Steering Wheels", "Steering Display"),
    "SeatDisplay": ("Browse Bucket Seats", "Seat Display"),
    "AeroShelfA": ("Browse Body Kits", "Aero Shelving"),
    "AeroShelfB": ("Browse Body Kits", "Aero Shelving"),
    "FenderWall": ("Browse Fenders", "Fender Wall"),
    "ExhaustBoard": ("Browse Exhausts", "Exhaust Display"),
    "TurboBoard": ("Browse Turbos", "Turbo Display"),
    "VendingDrinks": ("Buy Drink", "Vending Machine"),
    "VendingSnacks": ("Buy Snack", "Vending Machine"),
    "DisplayCounter": ("Browse Parts", "Parts Counter"),
}
LIFT_PROMPT = ("Customize Car", "Car Lift")

# ObjectText for props that already carry a prompt (Stage 3 / stations)
OBJECT_TEXT: dict[str, str] = {
    "ConciergeIsland": "Concierge", "BumperStand": "Front Bumper", "DynoConsole": "Dyno Console",
    "CheckoutDesk": "Parts Shop", "WelcomeDesk": "Welcome Desk", "InfoKiosk": "Info Kiosk",
    "BarCounter": "Cafe", "TintCutTable": "Tint Station", "TintTestRack": "Tint Samples",
    "RollCageDisplay": "Roll Cage", "RollCageJig": "Cage Jig",
}


def _pretty(style: str) -> str:
    return re.sub(r"(?<=[a-z])(?=[A-Z])|(?<=[A-Z])(?=[A-Z][a-z])", " ", style)


def _extra(plan_defs, inst, spawn_slots: set[str]) -> tuple[tuple[str, str], ...]:
    d = plan_defs[inst.prop]
    have = dict(inst.props)
    if d.kind == "hero_car":
        style = inst.prop.removeprefix("Hero")
        style = re.sub(r"(Red|Blue|Orange|Purple|Silver|Lime)$", "", style)
        return (("prompt", f"Inspect {_pretty(style)}"), ("prompt_object", "Hero Car"))
    if "prompt" in have:
        obj = OBJECT_TEXT.get(inst.prop, _pretty(inst.prop))
        return () if have.get("prompt_object") == obj else (("prompt_object", obj),)
    if inst.prop in PROMPTS:
        a, o = PROMPTS[inst.prop]
        return (("prompt", a), ("prompt_object", o))
    if d.kind == "lift" and have.get("slot") in spawn_slots:
        return (("prompt", LIFT_PROMPT[0]), ("prompt_object", LIFT_PROMPT[1]))
    return ()


def build(site: Site4, prev: Plan) -> dict[str, tuple[tuple[str, str], ...]]:
    """Tag Stage 4 instances in place; return prop_updates for earlier ones."""
    spawn_slots = {dict(m.props).get("slot") for m in site.out_markers if m.name.startswith("ANC_CarSpawn_")}
    defs = dict(prev.prop_defs)
    defs.update(site.defs)
    updates = {}
    for inst in prev.props:
        ex = _extra(defs, inst, spawn_slots)
        if ex:
            updates[inst.name] = ex
    for k, inst in enumerate(site.instances):
        ex = _extra(defs, inst, spawn_slots)
        if ex:
            d = dict(inst.props)
            d.update(ex)
            site.instances[k] = replace(inst, props=tuple(d.items()))
    return updates
