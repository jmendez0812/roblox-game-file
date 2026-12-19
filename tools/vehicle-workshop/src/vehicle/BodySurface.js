import { BODY_KEYS, CABIN_KEYS, DIM, PROFILE } from "./VehicleConfig.js";

/**
 * The mathematical skin of the car.
 *
 * createBody() returns body.point(s, z): the right half of the lower body, from the floor
 * centreline (s = 0) round the side to the top centreline (s = 1). Every lower panel (bumpers,
 * fenders, doors, hood, quarters, deck lid, underbody) is a patch of this one function.
 *
 * createCabin() returns the greenhouse in the same way, standing on the body's top surface.
 */

/** Monotone cubic (Fritsch-Carlson) through [x, y] keys: smooth, no overshoot. */
export function monotone(points) {
	const n = points.length;
	const xs = points.map((p) => p[0]);
	const ys = points.map((p) => p[1]);
	const d = [];
	const m = new Array(n);
	for (let i = 0; i < n - 1; i++) d.push((ys[i + 1] - ys[i]) / (xs[i + 1] - xs[i]));
	m[0] = d[0];
	m[n - 1] = d[n - 2];
	for (let i = 1; i < n - 1; i++) m[i] = d[i - 1] * d[i] <= 0 ? 0 : (d[i - 1] + d[i]) / 2;
	for (let i = 0; i < n - 1; i++) {
		if (d[i] === 0) {
			m[i] = 0;
			m[i + 1] = 0;
			continue;
		}
		const a = m[i] / d[i];
		const b = m[i + 1] / d[i];
		const s = a * a + b * b;
		if (s > 9) {
			const t = 3 / Math.sqrt(s);
			m[i] = t * a * d[i];
			m[i + 1] = t * b * d[i];
		}
	}
	return (x) => {
		if (x <= xs[0]) return ys[0];
		if (x >= xs[n - 1]) return ys[n - 1];
		let lo = 0;
		let hi = n - 1;
		while (hi - lo > 1) {
			const mid = (lo + hi) >> 1;
			if (xs[mid] <= x) lo = mid;
			else hi = mid;
		}
		const h = xs[hi] - xs[lo];
		const t = (x - xs[lo]) / h;
		const t2 = t * t;
		const t3 = t2 * t;
		return (
			(2 * t3 - 3 * t2 + 1) * ys[lo] +
			(t3 - 2 * t2 + t) * h * m[lo] +
			(-2 * t3 + 3 * t2) * ys[hi] +
			(t3 - t2) * h * m[hi]
		);
	};
}

function bezier(p0, p1, p2, p3, t) {
	const u = 1 - t;
	const a = u * u * u;
	const b = 3 * u * u * t;
	const c = 3 * u * t * t;
	const d = t * t * t;
	return [a * p0[0] + b * p1[0] + c * p2[0] + d * p3[0], a * p0[1] + b * p1[1] + c * p2[1] + d * p3[1]];
}

const lerp = (a, b, t) => a + (b - a) * t;
const clamp01 = (t) => Math.min(1, Math.max(0, t));
/** Local 0..1 position of s inside [a, b]. */
const local = (s, a, b) => clamp01((s - a) / (b - a));

/**
 * @param {{ trackX: number }} opts  wheel centre x; it sets where the wheel wells begin.
 */
export function createBody(opts) {
	const W = monotone(BODY_KEYS.w);
	const YSH = monotone(BODY_KEYS.ysh);
	const YC = monotone(BODY_KEYS.yTop);
	const XS = monotone(BODY_KEYS.xs);
	const SILL = monotone(BODY_KEYS.sill);
	const CROWN = monotone(BODY_KEYS.crown);
	const BULGE = monotone(BODY_KEYS.bulge);
	const PEAK = monotone(BODY_KEYS.peak);
	const axles = [DIM.frontAxleZ, DIM.rearAxleZ];
	const wheelY = DIM.tireRadius;
	const archR = DIM.archRadius;
	const xWell = opts.trackX - DIM.tireWidth / 2 - 0.16;

	/** Height of the top surface at half-width x. */
	function topY(x, z) {
		const xs = XS(z);
		const ax = Math.min(Math.abs(x), xs);
		const r = ax / xs;
		return (
			YC(z) -
			CROWN(z) * r * r +
			BULGE(z) * Math.exp(-((ax / 0.8) ** 2)) +
			PEAK(z) * Math.exp(-(((r - 0.88) / 0.17) ** 2))
		);
	}

	/** Height of the wheel arch opening at z, or -Infinity away from the wheels. */
	function archY(z) {
		let y = -Infinity;
		for (const za of axles) {
			const dz = z - za;
			if (Math.abs(dz) < archR) y = Math.max(y, wheelY + Math.sqrt(archR * archR - dz * dz));
		}
		return y;
	}

	/** Every value a cross-section needs, for one z. */
	function section(z) {
		const w = W(z);
		const ysh = YSH(z);
		const xs = XS(z);
		const sill = SILL(z);
		const yTe = topY(xs, z);
		const slope = (topY(xs, z) - topY(xs - 0.01, z)) / 0.01;
		const yEdge = Math.min(Math.max(sill, archY(z)), ysh - 0.14);
		const wLow = w - 0.2;
		return { w, ysh, xs, sill, yTe, slope, yEdge, wLow };
	}

	/** Half cross-section point [x, y] at profile parameter s. */
	function profile(s, z, sec = section(z)) {
		const { w, ysh, xs, sill, yTe, slope, yEdge, wLow } = sec;
		const xw = Math.min(xWell, wLow - 0.05);
		if (s <= PROFILE.floorEnd) {
			return [lerp(0, xw, local(s, 0, PROFILE.floorEnd)), sill];
		}
		if (s <= PROFILE.wellWallEnd) {
			return [xw, lerp(sill, yEdge, local(s, PROFILE.floorEnd, PROFILE.wellWallEnd))];
		}
		if (s <= PROFILE.wellTopEnd) {
			return [lerp(xw, wLow, local(s, PROFILE.wellWallEnd, PROFILE.wellTopEnd)), yEdge];
		}
		if (s <= PROFILE.lowerSideEnd) {
			const t = local(s, PROFILE.wellTopEnd, PROFILE.lowerSideEnd);
			const h = ysh - yEdge;
			return bezier([wLow, yEdge], [wLow + 0.07, yEdge + 0.45 * h], [w, ysh - 0.42 * h], [w, ysh], t);
		}
		if (s <= PROFILE.upperSideEnd) {
			const t = local(s, PROFILE.lowerSideEnd, PROFILE.upperSideEnd);
			const d = 0.55 * (w - xs);
			return bezier([w, ysh], [w, ysh + 0.55 * (yTe - ysh)], [xs + d, yTe + slope * d], [xs, yTe], t);
		}
		const t = local(s, PROFILE.upperSideEnd, 1);
		const x = xs * (1 - t);
		return [x, topY(x, z)];
	}

	function point(s, z) {
		const [x, y] = profile(s, z);
		return [x, y, z];
	}

	/** Profile parameter of the top surface at half-width x (inverse of the top region). */
	function topS(x, z) {
		const xs = XS(z);
		return PROFILE.upperSideEnd + (1 - PROFILE.upperSideEnd) * clamp01(1 - Math.abs(x) / xs);
	}

	/** Profile parameter on the side (lower + upper side regions) at height y. */
	function sideS(y, z) {
		const sec = section(z);
		let best = PROFILE.wellTopEnd;
		let bestErr = Infinity;
		const a = PROFILE.wellTopEnd;
		const b = PROFILE.upperSideEnd;
		for (let i = 0; i <= 60; i++) {
			const s = a + ((b - a) * i) / 60;
			const err = Math.abs(profile(s, z, sec)[1] - y);
			if (err < bestErr) {
				bestErr = err;
				best = s;
			}
		}
		return best;
	}

	/** Outer x of the side at height y. */
	function sideX(y, z) {
		return profile(sideS(y, z), z)[0];
	}

	/** The full closed cross-section at z, both halves, as [x, y] pairs. */
	function outline(z, n = 40) {
		const right = [];
		for (let i = 0; i <= n; i++) right.push(profile(i / n, z));
		const left = right
			.slice(1, -1)
			.reverse()
			.map(([x, y]) => [-x, y]);
		return [...right, ...left];
	}

	return {
		point,
		profile,
		section,
		topY,
		topS,
		sideS,
		sideX,
		archY,
		outline,
		xWell,
		W,
		YSH,
		SILL,
		XS,
	};
}

/** The greenhouse surface, standing on the body. s = 0 at the belt line, 1 at the roof centre. */
export function createCabin(body) {
	const ROOF = monotone(CABIN_KEYS.roofY);
	const A = monotone(CABIN_KEYS.baseHalfWidth);
	const N = monotone(CABIN_KEYS.squareness);
	const th = CABIN_KEYS.tumblehome;

	function height(z) {
		return Math.max(0, ROOF(z) - body.topY(0, z));
	}

	function point(s, z) {
		const a = A(z);
		const n = N(z);
		const theta = (s * Math.PI) / 2;
		const c = Math.max(0, Math.cos(theta));
		const sn = Math.max(0, Math.sin(theta));
		const ry = Math.pow(sn, 2 / n);
		const x = a * Math.pow(c, 2 / n) * (1 - th * ry);
		const y = body.topY(x, z) - 0.012 + height(z) * ry;
		return [x, y, z];
	}

	return { point, height, ROOF, A };
}
