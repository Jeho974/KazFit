// Calcul des articulations, identique à DesignSystem/Silhouette.swift.
const L = { torse: 50, bras: 28, avant: 26, cuisse: 42, tibia: 41.5 };
const rad = d => d * Math.PI / 180;
function ik(a, b, l1, l2, s) {
  let dx = b[0] - a[0], dy = b[1] - a[1], d = Math.hypot(dx, dy) || 0.01;
  const m = Math.min(d, l1 + l2 - 0.05), k = Math.max(m, Math.abs(l1 - l2) + 0.05);
  const e = [a[0] + dx / d * k, a[1] + dy / d * k];
  const c = (l1 * l1 + k * k - l2 * l2) / (2 * l1 * k), base = Math.atan2(dy, dx), r = Math.acos(Math.max(-1, Math.min(1, c))) * s;
  return [[a[0] + l1 * Math.cos(base + r), a[1] + l1 * Math.sin(base + r)], e];
}
function pose(q, cm, cg) {
  const ep = [q.h[0] + L.torse * Math.cos(rad(q.t)), q.h[1] + L.torse * Math.sin(rad(q.t))];
  const main = q.e ? [ep[0] + q.e[0], ep[1] + q.e[1]] : q.m;
  const [c, m] = ik(ep, main, L.bras, L.avant, -cm), [g, p] = ik(q.h, q.p, L.cuisse, L.tibia, cg);
  const o = q.o || [q.p[0] + 13, q.p[1] - 3];
  const r = { h: q.h, ep, c, m, g, p, o, t: q.t };
  [r.c2, r.m2] = q.m2 ? ik(ep, q.m2, L.bras, L.avant, -cm) : [c, m];
  [r.g2, r.p2] = q.p2 ? ik(q.h, q.p2, L.cuisse, L.tibia, cg) : [g, p];
  r.o2 = q.o2 || (q.p2 ? [q.p2[0] + 13, q.p2[1] - 3] : o);
  return r;
}
module.exports = { L, ik, pose };
