// Écrit App/Resources/dessins.json à partir des tracés originaux. Usage : node Tools/dessins/construire.js
const fs = require('fs'), path = require('path'), c = require('./corps.js'), P = require('./poses.js');
const poses = {};
for (const [k, v] of Object.entries(P)) {
  const f = q => ({ h: q.h, t: q.t, m: q.m, e: q.e, p: q.p, o: q.o, m2: q.m2, p2: q.p2, o2: q.o2 });
  poses[k] = { coude: v.cm, genou: v.cg, angles: !!v.ang, objets: (v.objets || []).map(o => ({ type: o[0], v: o.slice(1) })), a: f(v.a), b: f(v.b) };
}
const s = { silhouette: Object.values(c.silhouette), face: c.face, dos: c.dos, poses };
fs.writeFileSync(path.join(__dirname, '../../App/Resources/dessins.json'), JSON.stringify(s) + '\n');
console.log(Object.keys(poses).length, 'mouvements');
