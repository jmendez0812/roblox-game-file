"""Blender backend: turns a Plan into bpy objects, exports, renders previews.

Requires bpy (run inside Blender, or `pip install bpy` matching your Python).
Tested with bpy 5.3 (pip wheel, Python 3.13); written against APIs that are
stable from Blender 4.2 LTS onward.
"""

from .realize import realize_plan  # noqa: F401
