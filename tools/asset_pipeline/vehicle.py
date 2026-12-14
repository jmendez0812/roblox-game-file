"""One vehicle's manifest, files and production state."""

import datetime
import hashlib
import json

import checks
from common import ROOT, STATES, PipelineError


class Vehicle:
    """art/vehicles/<id>: vehicle.json and source/ are kept in Git, work/ is not."""

    def __init__(self, folder, vehicle_id, definitions):
        if vehicle_id not in definitions:
            known = ", ".join(sorted(definitions))
            raise PipelineError(f"{vehicle_id} is not in VehicleConfig. It has: {known}")
        self.id = vehicle_id
        self.definition = definitions[vehicle_id]
        self.folder = folder / vehicle_id
        self.path = self.folder / "vehicle.json"
        self.work = self.folder / "work"
        self.blend = self.work / "processed.blend"
        self.result = self.work / "result.json"
        self.output = self.work / "export" / f"{vehicle_id}.glb"
        self.manifest = None

    def load(self):
        if not self.path.is_file():
            raise PipelineError(f"{self.id} has no manifest. Start it with: new {self.id}")
        try:
            self.manifest = json.loads(self.path.read_text("utf-8"))
        except json.JSONDecodeError as problem:
            raise PipelineError(f"{self.path} is not valid JSON: {problem}") from None
        problems = checks.check_manifest(self)
        if problems:
            raise PipelineError(f"{self.path} has problems:\n  " + "\n  ".join(problems))
        return self

    def save(self):
        text = json.dumps(self.manifest, indent="\t", ensure_ascii=False) + "\n"
        temporary = self.path.with_suffix(".tmp")
        temporary.write_text(text, "utf-8", newline="\n")
        temporary.replace(self.path)

    @property
    def state(self):
        return self.manifest["state"]

    def is_at_least(self, state):
        return STATES.index(self.state) >= STATES.index(state)

    def set_state(self, state, note):
        self.manifest["state"] = state
        self.manifest["history"].append(
            {"state": state, "date": datetime.date.today().isoformat(), "note": note})

    def source_files(self):
        source = self.manifest["source"]
        if source["kind"] == "script":
            return [ROOT / name for name in source["files"]]
        return [self.folder / source["file"]] if source["file"] else []

    def fingerprint(self):
        """Changes when anything that shapes the processed model changes."""
        digest = hashlib.sha256()
        for path in self.source_files():
            data = path.read_bytes()
            digest.update(data.replace(b"\r\n", b"\n") if path.suffix == ".py" else data)
        shaping = [self.manifest["source"], self.manifest["import"], self.manifest["components"],
                   self.definition["dimensions"]]
        digest.update(json.dumps(shaping, sort_keys=True).encode())
        return digest.hexdigest()[:16]

    def processed(self):
        """The last result, or None if there is none or the source changed since."""
        if not self.result.is_file() or not self.blend.is_file():
            return None
        result = json.loads(self.result.read_text("utf-8"))
        return result if result["fingerprint"] == self.fingerprint() else None
