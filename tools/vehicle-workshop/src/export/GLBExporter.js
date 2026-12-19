import * as THREE from "three";
import { GLTFExporter } from "three/examples/jsm/exporters/GLTFExporter.js";
import { GLTFLoader } from "three/examples/jsm/loaders/GLTFLoader.js";
import { mergeVertices } from "three/examples/jsm/utils/BufferGeometryUtils.js";
import { VEHICLE } from "../vehicle/VehicleConfig.js";
import { isNoExport } from "../vehicle/VehicleModel.js";
import { merge } from "../vehicle/geometry/SurfaceBuilder.js";

/**
 * GLB export.
 *
 * mode "hierarchy": every part keeps its own mesh, grouped by slot, as you see it in the viewer.
 * mode "roblox":    one mesh per slot and material ("FrontBumper__Carbon"), and one group per wheel
 *                   and brake corner with its origin on the hub so a game can spin it. Far fewer
 *                   MeshParts for Roblox to import.
 */
export async function exportVehicle(model, { mode = "roblox" } = {}) {
	model.root.updateMatrixWorld(true);
	const root = mode === "roblox" ? buildMerged(model) : buildHierarchy(model);
	root.name = `${VEHICLE.name.replace(/\s+/g, "_")}`;
	root.userData = {
		vehicleId: VEHICLE.id,
		units: "studs",
		forward: "-Z",
		up: "+Y",
		generator: "Automotive Showdown vehicle workshop",
		state: model.state,
	};

	const exporter = new GLTFExporter();
	const glb = await exporter.parseAsync(root, { binary: true, onlyVisible: false, maxTextureSize: 1024 });
	const summary = summarize(root, model, mode, glb.byteLength);
	summary.roundTrip = await validate(glb, summary);
	return { glb, summary };
}

/** Clone of the live model without viewer-only helpers, with its transform reset. */
function buildHierarchy(model) {
	const root = model.root.clone(true);
	root.position.set(0, 0, 0);
	root.rotation.set(0, 0, 0);
	root.scale.set(1, 1, 1);
	const drop = [];
	root.traverse((o) => {
		if (o.userData?.noExport) drop.push(o);
		o.visible = true;
	});
	for (const o of drop) o.removeFromParent();
	return root;
}

function buildMerged(model) {
	const inv = model.root.matrixWorld.clone().invert();
	const out = new THREE.Group();
	const buckets = new Map();
	const corners = new Map();

	model.root.traverse((o) => {
		if (!o.isMesh || isNoExport(o)) return;
		let corner = null;
		for (let p = o.parent; p && p !== model.root; p = p.parent) {
			if (/^(Wheel|Brake)_[FR][LR]$/.test(p.name)) corner = p;
		}
		let rel;
		let groupKey;
		if (corner) {
			groupKey = corner.name;
			if (!corners.has(groupKey)) {
				const g = new THREE.Group();
				g.name = groupKey;
				g.position.copy(corner.position);
				g.userData = { slot: corner.userData.slot, corner: corner.userData.corner };
				corners.set(groupKey, g);
			}
			// Geometry relative to the hub, so the corner's origin is the spin centre.
			const hub = new THREE.Matrix4().makeTranslation(corner.position.x, corner.position.y, corner.position.z).invert();
			rel = hub.multiply(inv.clone().multiply(o.matrixWorld));
		} else {
			groupKey = o.userData.slot ?? "Body";
			rel = inv.clone().multiply(o.matrixWorld);
		}
		const key = `${groupKey}__${o.material.name}`;
		if (!buckets.has(key)) buckets.set(key, { name: key, groupKey, material: o.material, geos: [] });
		buckets.get(key).geos.push(o.geometry.clone().applyMatrix4(rel));
	});

	const slotGroups = new Map();
	for (const b of buckets.values()) {
		const geo = mergeVertices(merge(b.geos), 1e-4);
		const mesh = new THREE.Mesh(geo, b.material);
		mesh.name = b.name;
		if (corners.has(b.groupKey)) {
			corners.get(b.groupKey).add(mesh);
			continue;
		}
		if (!slotGroups.has(b.groupKey)) {
			const g = new THREE.Group();
			g.name = b.groupKey;
			slotGroups.set(b.groupKey, g);
		}
		slotGroups.get(b.groupKey).add(mesh);
	}
	for (const g of slotGroups.values()) out.add(g);
	const wheels = new THREE.Group();
	wheels.name = "Wheels";
	const brakes = new THREE.Group();
	brakes.name = "Brakes";
	for (const g of corners.values()) (g.name.startsWith("Wheel") ? wheels : brakes).add(g);
	out.add(wheels, brakes);
	return out;
}

function summarize(root, model, mode, bytes) {
	let meshes = 0;
	let triangles = 0;
	let largest = { name: "", triangles: 0 };
	const materials = new Set();
	const box = new THREE.Box3();
	root.updateMatrixWorld(true);
	root.traverse((o) => {
		if (!o.isMesh) return;
		const g = o.geometry;
		const t = (g.index ? g.index.count : g.getAttribute("position").count) / 3;
		meshes++;
		triangles += t;
		if (t > largest.triangles) largest = { name: o.name, triangles: t };
		materials.add(o.material.name);
		box.expandByObject(o);
	});
	const size = box.getSize(new THREE.Vector3());
	const round = (v) => Math.round(v * 100) / 100;
	return {
		name: root.name,
		vehicleId: VEHICLE.id,
		mode,
		quality: model.state.quality,
		meshes,
		triangles: Math.round(triangles),
		largestMesh: largest,
		materials: [...materials].sort(),
		sizeStuds: { x: round(size.x), y: round(size.y), z: round(size.z) },
		sizeMeters: { x: round(size.x * 0.28), y: round(size.y * 0.28), z: round(size.z * 0.28) },
		bytes,
		exportedAt: new Date().toISOString(),
	};
}

/** Loads the GLB back and checks the mesh and triangle counts survived the trip. */
async function validate(glb, summary) {
	const gltf = await new GLTFLoader().parseAsync(glb, "");
	let meshes = 0;
	let triangles = 0;
	gltf.scene.traverse((o) => {
		if (!o.isMesh) return;
		meshes++;
		const g = o.geometry;
		triangles += (g.index ? g.index.count : g.getAttribute("position").count) / 3;
	});
	return { ok: meshes === summary.meshes && Math.round(triangles) === summary.triangles, meshes, triangles: Math.round(triangles) };
}

/**
 * Saves into tools/vehicle-workshop/exports/ through the dev server. Without the dev server
 * (a static build) it downloads the files instead.
 */
export async function saveExport(fileBase, glb, summary) {
	const files = [
		{ name: `${fileBase}.glb`, body: glb, type: "model/gltf-binary" },
		{ name: `${fileBase}.summary.json`, body: JSON.stringify(summary, null, 2), type: "application/json" },
	];
	try {
		const paths = [];
		for (const f of files) {
			const res = await fetch(`/api/export?file=${encodeURIComponent(f.name)}`, { method: "POST", body: f.body });
			if (!res.ok) throw new Error(await res.text());
			paths.push((await res.json()).path);
		}
		return { saved: true, paths };
	} catch (err) {
		for (const f of files) download(f.name, f.body, f.type);
		return { saved: false, error: String(err) };
	}
}

function download(name, body, type) {
	const url = URL.createObjectURL(new Blob([body], { type }));
	const a = document.createElement("a");
	a.href = url;
	a.download = name;
	a.click();
	setTimeout(() => URL.revokeObjectURL(url), 2000);
}
