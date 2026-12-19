import * as THREE from "three";
import { mergeGeometries } from "three/examples/jsm/utils/BufferGeometryUtils.js";

/**
 * Geometry helpers shared by every component.
 *
 * Most bodywork is cut from parametric surfaces fn(s, z) -> [x, y, z]: s runs across the panel,
 * z along the car. Panels cut from the same surface meet exactly, and their normals come from the
 * surface itself, so neighbouring panels shade as one continuous skin.
 */

export function linspace(a, b, n) {
	const count = Math.max(2, Math.round(n));
	const out = new Array(count);
	for (let i = 0; i < count; i++) out[i] = a + ((b - a) * i) / (count - 1);
	return out;
}

/** Sample counts scale with the quality density but never fall below a sensible minimum. */
export function samples(n, density, min = 2) {
	return Math.max(min, Math.round(n * density));
}

const _a = new THREE.Vector3();
const _b = new THREE.Vector3();
const _c = new THREE.Vector3();
const _d = new THREE.Vector3();

function evalInto(fn, s, z, out) {
	const p = fn(s, z);
	return out.set(p[0], p[1], p[2]);
}

/**
 * Builds a grid patch of fn over s in [s0, s1] and z in [z0, z1].
 *
 * options:
 *   ns, nz        sample counts (or sList / zList to give exact samples)
 *   offset        number or (s, z) => number: push the surface out along its normal
 *   side          +1 when cross(dP/ds, dP/dz) already points outward, -1 to flip
 *   mirror        also emit the copy reflected through x = 0
 *   uvScale       world units per texture repeat
 */
export function surfacePatch(fn, o) {
	const sList = o.sList ?? linspace(o.s0, o.s1, o.ns ?? 8);
	const zList = o.zList ?? linspace(o.z0, o.z1, o.nz ?? 8);
	const side = o.side ?? 1;
	const offsetFn = typeof o.offset === "function" ? o.offset : () => o.offset ?? 0;
	const sMin = sList[0];
	const sMax = sList[sList.length - 1];
	const h = 1e-4;

	const ns = sList.length;
	const nz = zList.length;
	const pos = new Float32Array(ns * nz * 3);
	const nor = new Float32Array(ns * nz * 3);
	const uv = new Float32Array(ns * nz * 2);
	const valid = new Uint8Array(ns * nz);
	const uvScale = o.uvScale ?? 2;

	// Arc length along s at the first station gives a stable u coordinate.
	const arc = new Float32Array(ns);
	for (let i = 1; i < ns; i++) {
		evalInto(fn, sList[i - 1], zList[0], _a);
		evalInto(fn, sList[i], zList[0], _b);
		arc[i] = arc[i - 1] + _a.distanceTo(_b);
	}

	for (let j = 0; j < nz; j++) {
		const z = zList[j];
		for (let i = 0; i < ns; i++) {
			const s = sList[i];
			const k = j * ns + i;
			evalInto(fn, s, z, _a);
			// One-sided differences at the patch edge in s, so a patch never shades across a crease.
			const sa = s - h < sMin ? s : s - h;
			const sb = s + h > sMax ? s : s + h;
			evalInto(fn, sa, z, _b);
			evalInto(fn, sb, z, _c);
			_c.sub(_b).divideScalar(Math.max(sb - sa, 1e-9));
			evalInto(fn, s, z - h, _b);
			evalInto(fn, s, z + h, _d);
			_d.sub(_b).divideScalar(2 * h);
			const n = _b.crossVectors(_c, _d).multiplyScalar(side);
			const len = n.length();
			if (len > 1e-9 && Number.isFinite(len)) {
				n.divideScalar(len);
				valid[k] = 1;
			} else n.set(0, 1, 0);
			const off = offsetFn(s, z);
			pos[k * 3] = _a.x + n.x * off;
			pos[k * 3 + 1] = _a.y + n.y * off;
			pos[k * 3 + 2] = _a.z + n.z * off;
			nor[k * 3] = n.x;
			nor[k * 3 + 1] = n.y;
			nor[k * 3 + 2] = n.z;
			uv[k * 2] = arc[i] / uvScale;
			uv[k * 2 + 1] = z / uvScale;
		}
	}

	const idx = [];
	for (let j = 0; j < nz - 1; j++) {
		for (let i = 0; i < ns - 1; i++) {
			const a = j * ns + i;
			const b = j * ns + i + 1;
			const c = (j + 1) * ns + i + 1;
			const d = (j + 1) * ns + i;
			if (side > 0) idx.push(a, b, c, a, c, d);
			else idx.push(a, c, b, a, d, c);
		}
	}

	let geo = new THREE.BufferGeometry();
	geo.setAttribute("position", new THREE.BufferAttribute(pos, 3));
	geo.setAttribute("normal", new THREE.BufferAttribute(nor, 3));
	geo.setAttribute("uv", new THREE.BufferAttribute(uv, 2));
	geo.setIndex(idx);
	repairNormals(geo, valid);
	if (o.mirror) geo = withMirror(geo);
	return geo;
}

/** Where the analytic normal was undefined (a collapsed edge), use the mesh normal instead. */
function repairNormals(geo, valid) {
	if (valid.every((v) => v === 1)) return;
	const copy = geo.clone();
	copy.computeVertexNormals();
	const src = copy.getAttribute("normal");
	const dst = geo.getAttribute("normal");
	for (let i = 0; i < valid.length; i++) {
		if (!valid[i]) dst.setXYZ(i, src.getX(i), src.getY(i), src.getZ(i));
	}
	copy.dispose();
}

/** Reflects a geometry through x = 0 and keeps its faces pointing outward. */
export function mirrorX(geo) {
	const m = geo.clone();
	m.applyMatrix4(new THREE.Matrix4().makeScale(-1, 1, 1));
	flipWinding(m);
	return m;
}

export function flipWinding(geo) {
	if (geo.index) {
		const a = geo.index.array;
		for (let i = 0; i < a.length; i += 3) {
			const t = a[i + 1];
			a[i + 1] = a[i + 2];
			a[i + 2] = t;
		}
		geo.index.needsUpdate = true;
	} else {
		for (const name of Object.keys(geo.attributes)) {
			const attr = geo.attributes[name];
			const size = attr.itemSize;
			const arr = attr.array;
			for (let i = 0; i < attr.count; i += 3) {
				for (let c = 0; c < size; c++) {
					const t = arr[(i + 1) * size + c];
					arr[(i + 1) * size + c] = arr[(i + 2) * size + c];
					arr[(i + 2) * size + c] = t;
				}
			}
			attr.needsUpdate = true;
		}
	}
	return geo;
}

export function withMirror(geo) {
	return merge([geo, mirrorX(geo)]);
}

/** Merges geometries into one, normalising their attributes so any mix of sources works. */
export function merge(list) {
	const parts = list.filter(Boolean).map((g) => {
		let n = g.index ? g.toNonIndexed() : g.clone();
		for (const name of Object.keys(n.attributes)) {
			if (name !== "position" && name !== "normal" && name !== "uv") n.deleteAttribute(name);
		}
		if (!n.getAttribute("normal")) n.computeVertexNormals();
		if (!n.getAttribute("uv")) {
			n.setAttribute("uv", new THREE.BufferAttribute(new Float32Array(n.getAttribute("position").count * 2), 2));
		}
		n.morphAttributes = {};
		n.clearGroups();
		return n;
	});
	if (parts.length === 0) return new THREE.BufferGeometry();
	if (parts.length === 1) return parts[0];
	const out = mergeGeometries(parts, false);
	for (const p of parts) p.dispose();
	return out;
}

/**
 * A raised solid on a surface: a top skin pushed out by `thickness` plus the four walls that
 * close it. Used for vents, trims, louvers, seams and flush details.
 * Returns { top, walls } so callers can give the walls a different material.
 */
export function shellStrip(fn, o) {
	const thick = typeof o.thickness === "function" ? o.thickness : () => o.thickness;
	const sList = o.sList ?? linspace(o.s0, o.s1, o.ns ?? 4);
	const zList = o.zList ?? linspace(o.z0, o.z1, o.nz ?? 4);
	const base = o.baseOffset ?? 0;
	const top = surfacePatch(fn, { sList, zList, side: o.side, offset: (s, z) => base + thick(s, z), uvScale: o.uvScale });
	const bottom = surfacePatch(fn, { sList, zList, side: o.side, offset: base, uvScale: o.uvScale });
	const ns = sList.length;
	const nz = zList.length;
	const tp = top.getAttribute("position");
	const bp = bottom.getAttribute("position");
	const edges = {
		sStart: Array.from({ length: nz }, (_, j) => j * ns),
		sEnd: Array.from({ length: nz }, (_, j) => j * ns + ns - 1).reverse(),
		zStart: Array.from({ length: ns }, (_, i) => i).reverse(),
		zEnd: Array.from({ length: ns }, (_, i) => (nz - 1) * ns + i),
	};
	const walls = {};
	for (const [name, ids] of Object.entries(edges)) {
		const verts = [];
		for (let k = 0; k < ids.length - 1; k++) {
			const i0 = ids[k];
			const i1 = ids[k + 1];
			const b0 = [bp.getX(i0), bp.getY(i0), bp.getZ(i0)];
			const b1 = [bp.getX(i1), bp.getY(i1), bp.getZ(i1)];
			const t0 = [tp.getX(i0), tp.getY(i0), tp.getZ(i0)];
			const t1 = [tp.getX(i1), tp.getY(i1), tp.getZ(i1)];
			const flip = (o.side ?? 1) < 0;
			if (!flip) verts.push(...b0, ...t1, ...b1, ...b0, ...t0, ...t1);
			else verts.push(...b0, ...b1, ...t1, ...b0, ...t1, ...t0);
		}
		const g = new THREE.BufferGeometry();
		g.setAttribute("position", new THREE.BufferAttribute(new Float32Array(verts), 3));
		g.computeVertexNormals();
		walls[name] = g;
	}
	bottom.dispose();
	let topGeo = top;
	let wallGeo = merge(Object.values(walls));
	const result = { top: topGeo, walls: wallGeo, wallParts: walls };
	if (o.mirror) {
		result.top = withMirror(topGeo);
		result.walls = withMirror(wallGeo);
		result.wallParts = Object.fromEntries(Object.entries(walls).map(([k, g]) => [k, withMirror(g)]));
	}
	return result;
}

/** Closes the end of a lofted body with a fan from the centroid of its outline. */
export function capFan(outline, facing) {
	const c = outline.reduce((acc, p) => acc.add(p), new THREE.Vector3()).divideScalar(outline.length);
	const verts = [];
	for (let i = 0; i < outline.length; i++) {
		const p = outline[i];
		const q = outline[(i + 1) % outline.length];
		verts.push(c.x, c.y, c.z, p.x, p.y, p.z, q.x, q.y, q.z);
	}
	const g = new THREE.BufferGeometry();
	g.setAttribute("position", new THREE.BufferAttribute(new Float32Array(verts), 3));
	g.computeVertexNormals();
	// Make sure the cap faces the requested way.
	const n = g.getAttribute("normal");
	const avg = new THREE.Vector3();
	for (let i = 0; i < n.count; i++) avg.x += n.getX(i), avg.y += n.getY(i), avg.z += n.getZ(i);
	if (avg.dot(facing) < 0) {
		flipWinding(g);
		g.computeVertexNormals();
	}
	planarUV(g, "xy", 2);
	return g;
}

/** Projects UVs from one axis plane; good enough for flat parts and the carbon weave. */
export function planarUV(geo, plane = "xy", scale = 1) {
	const p = geo.getAttribute("position");
	const uv = new Float32Array(p.count * 2);
	for (let i = 0; i < p.count; i++) {
		const x = p.getX(i);
		const y = p.getY(i);
		const z = p.getZ(i);
		const [u, v] = plane === "xy" ? [x, y] : plane === "xz" ? [x, z] : [z, y];
		uv[i * 2] = u / scale;
		uv[i * 2 + 1] = v / scale;
	}
	geo.setAttribute("uv", new THREE.BufferAttribute(uv, 2));
	return geo;
}

/**
 * Extrudes a 2D outline given in the (z, y) side plane across the car, from x0 to x1.
 * Used for wings, end plates seen side-on, diffuser strakes and similar.
 */
export function extrudeAcrossX(points2d, x0, x1, bevel = 0) {
	const shape = new THREE.Shape(points2d.map(([z, y]) => new THREE.Vector2(z, y)));
	const depth = x1 - x0;
	const geo = new THREE.ExtrudeGeometry(shape, {
		depth: Math.max(depth - bevel * 2, 0.001),
		bevelEnabled: bevel > 0,
		bevelThickness: bevel,
		bevelSize: bevel,
		bevelSegments: 1,
		curveSegments: 4,
	});
	// Shape (X, Y) = (z, y) and extrusion along +Z = x. Rotate so the extrusion runs along +X.
	geo.applyMatrix4(new THREE.Matrix4().set(0, 0, 1, 0, 0, 1, 0, 0, 1, 0, 0, 0, 0, 0, 0, 1));
	geo.translate(x0 + bevel, 0, 0);
	// That matrix swaps two axes, which mirrors the mesh: put the faces back outward.
	// applyMatrix4 already reflected the normals correctly.
	flipWinding(geo);
	return geo;
}

/** Extrudes an outline drawn in the (x, y) cross-section plane along the car, from z0 to z1. */
export function extrudeAlongZ(points2d, z0, z1, bevel = 0, curveSegments = 4) {
	const shape = new THREE.Shape(points2d.map(([x, y]) => new THREE.Vector2(x, y)));
	const geo = new THREE.ExtrudeGeometry(shape, {
		depth: Math.max(z1 - z0 - bevel * 2, 0.001),
		bevelEnabled: bevel > 0,
		bevelThickness: bevel,
		bevelSize: bevel,
		bevelSegments: 1,
		curveSegments,
	});
	geo.translate(0, 0, z0 + bevel);
	return geo;
}

/** Extrudes an outline drawn in the (x, z) plan view upward, from y0 to y1. */
export function extrudeUp(points2d, y0, y1, bevel = 0) {
	const shape = new THREE.Shape(points2d.map(([x, z]) => new THREE.Vector2(x, -z)));
	const geo = new THREE.ExtrudeGeometry(shape, {
		depth: Math.max(y1 - y0 - bevel * 2, 0.001),
		bevelEnabled: bevel > 0,
		bevelThickness: bevel,
		bevelSize: bevel,
		bevelSegments: 1,
		curveSegments: 6,
	});
	// Shape (X, Y) = (x, -z), extrusion +Z = up.
	geo.rotateX(-Math.PI / 2);
	geo.translate(0, y0 + bevel, 0);
	return geo;
}

/** A box from min/max corners. */
export function box(x0, y0, z0, x1, y1, z1) {
	const g = new THREE.BoxGeometry(Math.abs(x1 - x0), Math.abs(y1 - y0), Math.abs(z1 - z0));
	g.translate((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2);
	return g;
}

/** A tube along a list of points. */
export function tube(points, radius, tubular = 24, radial = 8) {
	const curve = new THREE.CatmullRomCurve3(points.map((p) => new THREE.Vector3(...p)));
	return new THREE.TubeGeometry(curve, tubular, radius, radial, false);
}

/** Orients a geometry built along +Y so it runs from a to b. */
export function alignBetween(geo, a, b) {
	const va = new THREE.Vector3(...a);
	const vb = new THREE.Vector3(...b);
	const dir = vb.clone().sub(va);
	const len = dir.length();
	geo.scale(1, len, 1);
	const q = new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), dir.normalize());
	geo.applyQuaternion(q);
	geo.translate((va.x + vb.x) / 2, (va.y + vb.y) / 2, (va.z + vb.z) / 2);
	return geo;
}

export function rod(a, b, radius, radial = 8) {
	return alignBetween(new THREE.CylinderGeometry(radius, radius, 1, radial, 1), a, b);
}

export function triangleCount(geo) {
	return geo.index ? geo.index.count / 3 : geo.getAttribute("position").count / 3;
}
