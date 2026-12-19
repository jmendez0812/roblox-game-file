import * as THREE from "three";
import { createBody, createCabin } from "./BodySurface.js";
import { DEFAULT_STATE, DIM, QUALITY, VEHICLE } from "./VehicleConfig.js";
import { applyLighting, applyPaint, applyTint, createMaterials } from "./VehicleMaterials.js";
import { buildSideSkirts, buildSpoiler } from "./components/Aero.js";
import { buildBody } from "./components/Body.js";
import { buildChassis } from "./components/Chassis.js";
import { PartSet } from "./components/common.js";
import { buildFenders } from "./components/Fenders.js";
import { buildFrontBumper } from "./components/FrontEnd.js";
import { buildHood } from "./components/Hood.js";
import { buildLighting, createUnderglowFX } from "./components/Lighting.js";
import { buildExhaust, buildRearBumper } from "./components/RearEnd.js";
import { buildBrakeTemplate, buildWheelTemplate, placeCorners } from "./components/Wheels.js";

/** State keys that change geometry. Everything else only changes materials. */
const GEOMETRY_KEYS = [
	"quality",
	"frontBumper",
	"hood",
	"fenders",
	"sideSkirts",
	"rearBumper",
	"exhaust",
	"spoiler",
	"wheels",
];

/**
 * Slot groups in the order they appear under the root. The names are the game's customization
 * slots (src/shared/Config/SlotConfig.luau) plus Body, Fenders, Brakes, Chassis.
 */
const SLOTS = [
	["Body", buildBody],
	["FrontBumper", buildFrontBumper],
	["Hood", buildHood],
	["Fenders", buildFenders],
	["SideSkirts", buildSideSkirts],
	["RearBumper", buildRearBumper],
	["Exhaust", buildExhaust],
	["Spoiler", buildSpoiler],
	["Lighting", buildLighting],
	["Chassis", buildChassis],
];

export class VehicleModel {
	constructor() {
		this.materials = createMaterials();
		this.root = new THREE.Group();
		this.root.name = VEHICLE.name.replace(/\s+/g, "_");
		this.root.userData = { vehicleId: VEHICLE.id };
		this.state = { ...DEFAULT_STATE };
		this.underglowFX = createUnderglowFX();
		this.root.add(this.underglowFX);
		this.buildTimeMs = 0;
	}

	/** Applies a full or partial state. Rebuilds geometry only when a geometry option changed. */
	update(patch = {}) {
		const prev = this.state;
		this.state = { ...prev, ...patch };
		const needsGeometry = !this.built || GEOMETRY_KEYS.some((k) => prev[k] !== this.state[k]);
		if (needsGeometry) this.rebuild();
		this.applyMaterials();
		return needsGeometry;
	}

	applyMaterials() {
		const s = this.state;
		applyPaint(this.materials, s.paintColor, s.paintFinish);
		applyTint(this.materials, s.windowTint);
		applyLighting(this.materials, s);
		this.materials.AlloyDark.color.set(s.wheelColor);
		this.materials.Brake.color.set(s.caliperColor);
		this.underglowFX.visible = s.underglow;
		this.underglowFX.userData.setColor(s.underglowColor);
		const strips = this.root.getObjectByName("Underglow__Underglow");
		if (strips) strips.visible = s.underglow;
	}

	rebuild() {
		const t0 = performance.now();
		this.disposeGeometry();
		const s = this.state;
		const q = QUALITY[s.quality] ?? QUALITY.high;
		const trackX = s.fenders === "stock" ? DIM.track.stock : DIM.track.widebody;
		const body = createBody({ trackX });
		const cabin = createCabin(body);
		const ctx = { body, cabin, q, state: s, trackX, materials: this.materials };

		for (const [slot, build] of SLOTS) {
			const group = new THREE.Group();
			group.name = slot;
			group.userData.slot = slot;
			const parts = new PartSet(slot);
			build(ctx, parts);
			parts.build(group, this.materials);
			if (group.children.length) this.root.add(group);
		}

		const wheels = new THREE.Group();
		wheels.name = "Wheels";
		wheels.userData.slot = "Wheels";
		const brakes = new THREE.Group();
		brakes.name = "Brakes";
		brakes.userData.slot = "Brakes";
		const wheelTpl = buildWheelTemplate(ctx);
		const brakeTpl = buildBrakeTemplate(ctx);
		for (const g of placeCorners(ctx, wheelTpl, brakeTpl)) (g.name.startsWith("Wheel") ? wheels : brakes).add(g);
		this.root.add(wheels, brakes);

		this.root.traverse((o) => {
			if (o.isMesh) {
				let p = o;
				while (p && !p.userData?.corner && !p.userData?.slot) p = p.parent;
				o.userData.slot = o.userData.slot ?? p?.userData.slot;
				if (p?.userData.corner) o.userData.corner = p.userData.corner;
			}
		});
		this.built = true;
		this.buildTimeMs = performance.now() - t0;
	}

	disposeGeometry() {
		const seen = new Set();
		for (const child of [...this.root.children]) {
			if (child === this.underglowFX) continue;
			child.traverse((o) => {
				if (o.isMesh && !seen.has(o.geometry)) {
					seen.add(o.geometry);
					o.geometry.dispose();
				}
			});
			this.root.remove(child);
		}
	}

	/** Mesh and triangle counts of what would be exported. */
	stats() {
		let meshes = 0;
		let triangles = 0;
		let largest = { name: "", triangles: 0 };
		const materials = new Set();
		const bySlot = {};
		const box = new THREE.Box3();
		this.root.updateMatrixWorld(true);
		this.root.traverse((o) => {
			if (!o.isMesh || isNoExport(o)) return;
			const g = o.geometry;
			const tris = (g.index ? g.index.count : g.getAttribute("position").count) / 3;
			meshes++;
			triangles += tris;
			if (tris > largest.triangles) largest = { name: o.name, triangles: tris };
			materials.add(o.material.name);
			const slot = o.userData.slot ?? "Other";
			bySlot[slot] = (bySlot[slot] ?? 0) + tris;
			box.expandByObject(o);
		});
		const size = box.getSize(new THREE.Vector3());
		return { meshes, triangles: Math.round(triangles), materials: [...materials].sort(), bySlot, size, box, largest };
	}
}

export function isNoExport(o) {
	for (let p = o; p; p = p.parent) if (p.userData?.noExport) return true;
	return false;
}
