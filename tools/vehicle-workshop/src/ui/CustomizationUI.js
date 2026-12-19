import {
	CALIPER_PRESETS,
	LIGHT_PRESETS,
	OPTIONS,
	PAINT_FINISHES,
	PAINT_PRESETS,
	QUALITY,
	WHEEL_PRESETS,
} from "../vehicle/VehicleConfig.js";

/**
 * The customization panel. Builds itself from VehicleConfig, so a new option there shows up here.
 * onChange(patch) receives only the keys that changed; onScene(patch) gets studio settings.
 */
export class CustomizationUI {
	constructor(root, { state, scene, onChange, onScene }) {
		this.root = root;
		this.state = { ...state };
		this.sceneState = { ...scene };
		this.onChange = onChange;
		this.onScene = onScene;
		this.controls = new Map();
		this.render();
	}

	set(patch) {
		Object.assign(this.state, patch);
		this.sync();
		this.onChange(patch);
	}

	setScene(patch) {
		Object.assign(this.sceneState, patch);
		this.sync();
		this.onScene(patch);
	}

	/** Replaces the whole state (preset load, reset) without firing per-key events. */
	load(state) {
		this.state = { ...state };
		this.sync();
	}

	render() {
		const r = this.root;
		r.innerHTML = "";
		const paint = this.section(r, "Body color", true);
		this.swatches(paint, "paintColor", PAINT_PRESETS, null);
		this.segmented(paint, "Finish", "paintFinish", toOptions(PAINT_FINISHES));

		const wheels = this.section(r, "Wheels & brakes", true);
		this.segmented(wheels, "Design", "wheels", OPTIONS.wheels);
		this.swatches(wheels, "wheelColor", WHEEL_PRESETS, "Wheel color");
		this.swatches(wheels, "caliperColor", CALIPER_PRESETS, "Calipers & accents");

		const glass = this.section(r, "Glass", false);
		this.slider(glass, "Window tint", "windowTint", 0, 1, 0.01, pct);

		const kit = this.section(r, "Body kit", true);
		this.segmented(kit, "Front bumper", "frontBumper", OPTIONS.frontBumper);
		this.segmented(kit, "Hood", "hood", OPTIONS.hood);
		this.segmented(kit, "Fender extensions", "fenders", OPTIONS.fenders);
		this.segmented(kit, "Side skirts", "sideSkirts", OPTIONS.sideSkirts);
		this.segmented(kit, "Rear bumper", "rearBumper", OPTIONS.rearBumper);
		this.segmented(kit, "Spoiler", "spoiler", OPTIONS.spoiler);
		this.segmented(kit, "Exhaust", "exhaust", OPTIONS.exhaust);

		const lights = this.section(r, "Lighting", false);
		this.swatches(lights, "headlightColor", LIGHT_PRESETS, "Headlight LEDs");
		this.slider(lights, "LED intensity", "lightIntensity", 0, 2, 0.05, pct);
		this.toggle(lights, "Underglow", "underglow");
		this.swatches(lights, "underglowColor", LIGHT_PRESETS, "Underglow color");

		const studio = this.section(r, "Studio & model", false);
		this.segmented(studio, "Mesh detail", "quality", toOptions(QUALITY));
		this.segmented(studio, "Backdrop", "backdrop", [
			{ id: "light", label: "Light" },
			{ id: "dark", label: "Dark" },
		], true);
		this.toggle(studio, "Ambient occlusion", "ao", true);
		this.toggle(studio, "LED bloom", "bloom", true);
		this.sync();
	}

	section(parent, title, open) {
		const d = document.createElement("details");
		d.className = "section";
		d.open = open;
		const s = document.createElement("summary");
		s.textContent = title;
		const body = document.createElement("div");
		body.className = "section-body";
		d.append(s, body);
		parent.append(d);
		return body;
	}

	row(parent, label) {
		const row = document.createElement("div");
		row.className = "row";
		if (label) {
			const l = document.createElement("div");
			l.className = "row-label";
			l.textContent = label;
			row.append(l);
		}
		parent.append(row);
		return row;
	}

	segmented(parent, label, key, options, scene = false) {
		const row = this.row(parent, label);
		const wrap = document.createElement("div");
		wrap.className = "segmented";
		wrap.setAttribute("role", "radiogroup");
		wrap.setAttribute("aria-label", label);
		for (const o of options) {
			const b = document.createElement("button");
			b.type = "button";
			b.textContent = o.label;
			b.dataset.value = o.id;
			b.setAttribute("role", "radio");
			b.addEventListener("click", () => (scene ? this.setScene({ [key]: o.id }) : this.set({ [key]: o.id })));
			wrap.append(b);
		}
		row.append(wrap);
		this.controls.set(key, { kind: "segmented", el: wrap, scene });
	}

	swatches(parent, key, presets, label) {
		const row = this.row(parent, label);
		const wrap = document.createElement("div");
		wrap.className = "swatches";
		for (const p of presets) {
			const color = typeof p === "string" ? p : p.color;
			const name = typeof p === "string" ? p.toUpperCase() : p.label;
			const b = document.createElement("button");
			b.type = "button";
			b.className = "swatch";
			b.style.setProperty("--c", color);
			b.dataset.value = color.toLowerCase();
			b.title = name;
			b.setAttribute("aria-label", name);
			b.addEventListener("click", () => this.set({ [key]: color }));
			wrap.append(b);
		}
		const pick = document.createElement("label");
		pick.className = "swatch picker";
		pick.title = "Custom color";
		const input = document.createElement("input");
		input.type = "color";
		input.setAttribute("aria-label", `${label ?? "Body"} custom color`);
		input.addEventListener("input", () => this.set({ [key]: input.value }));
		pick.append(input);
		const hex = document.createElement("span");
		hex.className = "hex";
		wrap.append(pick, hex);
		row.append(wrap);
		this.controls.set(key, { kind: "swatches", el: wrap, input, hex });
	}

	slider(parent, label, key, min, max, step, fmt) {
		const row = this.row(parent, label);
		const wrap = document.createElement("div");
		wrap.className = "slider";
		const input = document.createElement("input");
		input.type = "range";
		Object.assign(input, { min, max, step });
		input.setAttribute("aria-label", label);
		const out = document.createElement("output");
		input.addEventListener("input", () => this.set({ [key]: Number(input.value) }));
		wrap.append(input, out);
		row.append(wrap);
		this.controls.set(key, { kind: "slider", input, out, fmt });
	}

	toggle(parent, label, key, scene = false) {
		const row = this.row(parent, null);
		row.classList.add("toggle-row");
		const l = document.createElement("label");
		l.className = "toggle";
		const input = document.createElement("input");
		input.type = "checkbox";
		input.addEventListener("change", () =>
			scene ? this.setScene({ [key]: input.checked }) : this.set({ [key]: input.checked }),
		);
		const span = document.createElement("span");
		span.textContent = label;
		l.append(input, document.createElement("i"), span);
		row.append(l);
		this.controls.set(key, { kind: "toggle", input, scene });
	}

	sync() {
		for (const [key, c] of this.controls) {
			const v = c.scene ? this.sceneState[key] : this.state[key];
			if (c.kind === "segmented") {
				for (const b of c.el.children) {
					const on = b.dataset.value === v;
					b.classList.toggle("active", on);
					b.setAttribute("aria-checked", String(on));
				}
			} else if (c.kind === "swatches") {
				const val = String(v).toLowerCase();
				for (const b of c.el.querySelectorAll(".swatch[data-value]")) b.classList.toggle("active", b.dataset.value === val);
				c.input.value = val;
				c.hex.textContent = val.toUpperCase();
			} else if (c.kind === "slider") {
				c.input.value = v;
				c.out.textContent = c.fmt(v);
			} else if (c.kind === "toggle") {
				c.input.checked = !!v;
			}
		}
	}
}

const pct = (v) => `${Math.round(v * 100)}%`;
const toOptions = (obj) => Object.entries(obj).map(([id, o]) => ({ id, label: o.label ?? id }));
