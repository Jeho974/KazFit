// Silhouettes originales de KazFit, vues de profil. Le sol est à y = 0, le corps regarde vers la droite.
// h : bassin, t : angle du torse (90 = debout), m : main (absolue) ou e : main relative à l'épaule, p : cheville, o : pointe du pied.
// m2, p2, o2 : l'autre côté s'il diffère. cm, cg : sens de flexion du coude et du genou. ang : interpolation par les angles.
// objets : [type, ...]. sol : false pour masquer le sol.
const D = [95, 4];
const P = {
  squat: { cm: 1, cg: 1, a: { h: [93, 86], t: 88, m: [142, 122], p: D }, b: { h: [70, 46], t: 60, m: [148, 92], p: D } },
  squat_barre: { cm: 1, cg: 1, objets: [['barreDos']], a: { h: [93, 86], t: 86, e: [10, -6], p: D }, b: { h: [69, 45], t: 58, e: [10, -8], p: D } },
  mollets: { cm: 1, cg: 1, ang: 1, a: { h: [95, 86], t: 90, e: [2, -52], p: D, o: [109, 1] }, b: { h: [101, 97], t: 90, e: [2, -52], p: [101, 15], o: [109, 1] } },
  fente: { cm: 1, cg: 1, a: { h: [84, 82], t: 89, e: [2, -52], p: [112, 4], p2: [48, 15], o2: [58, 2] }, b: { h: [84, 47], t: 87, e: [2, -52], p: [112, 4], p2: [42, 16], o2: [54, 2] } },
  bulgare: { cm: 1, cg: 1, objets: [['banc', 14, 50, 36]], a: { h: [88, 82], t: 86, e: [2, -52], p: [108, 4], p2: [38, 42], o2: [27, 39] }, b: { h: [82, 48], t: 78, e: [2, -52], p: [108, 4], p2: [38, 42], o2: [27, 39] } },
  charniere: { cm: 1, cg: 1, objets: [['barre', 11]], a: { h: [93, 86], t: 89, m: [99, 84], p: D }, b: { h: [72, 80], t: 14, m: [105, 42], p: D } },
  souleve: { cm: 1, cg: 1, objets: [['barre', 21]], a: { h: [68, 51], t: 32, m: [105, 24], p: D }, b: { h: [93, 86], t: 89, m: [99, 84], p: D } },
  swing: { cm: 1, cg: 1, ang: 1, objets: [['kettlebell']], a: { h: [70, 74], t: 20, m: [74, 55], p: D }, b: { h: [93, 86], t: 92, m: [143, 130], p: D } },
  hip_thrust: { cm: -1, cg: 1, objets: [['banc', 22, 62, 38], ['barreHanche']], a: { h: [98, 22], t: 151, m: [94, 32], p: [140, 4] }, b: { h: [104, 47], t: 180, m: [98, 57], p: [140, 4] } },
  pont: { cm: -1, cg: 1, a: { h: [98, 9], t: 180, m: [101, 5], p: [132, 4] }, b: { h: [94, 33], t: 209, m: [103, 5], p: [132, 4] } },
  couche: { cm: 1, cg: 1, objets: [['banc', 36, 124, 40], ['barre', 14]], a: { h: [112, 49], t: 180, m: [66, 104], p: [146, 4] }, b: { h: [112, 49], t: 180, m: [74, 64], p: [146, 4] } },
  presse_assise: { cm: 1, cg: 1, objets: [['siege', 76, 40], ['poignee']], a: { h: [80, 48], t: 93, m: [96, 88], p: [122, 4] }, b: { h: [80, 48], t: 93, m: [128, 90], p: [122, 4] } },
  militaire: { cm: 1, cg: 1, objets: [['barre', 14]], a: { h: [95, 86], t: 90, e: [13, 0], p: D }, b: { h: [95, 86], t: 90, e: [2, 52], p: D } },
  presse_epaules: { cm: 1, cg: 1, objets: [['siege', 76, 40], ['haltere']], a: { h: [80, 48], t: 92, e: [12, 6], p: [122, 4] }, b: { h: [80, 48], t: 92, e: [2, 52], p: [122, 4] } },
  pompe: { cm: 1, cg: 1, a: { h: [99.4, 37.3], t: 20.8, m: [148, 4], p: [22, 8], o: [28, 0] }, b: { h: [104.5, 15.5], t: 5.2, m: [148, 4], p: [22, 8], o: [28, 0] } },
  planche: { cm: 1, cg: 1, a: { h: [104, 23], t: 11, m: [175, 4], p: [22, 8], o: [28, 0] }, b: { h: [104, 24], t: 10.5, m: [175, 4], p: [22, 8], o: [28, 0] } },
  grimpeur: { cm: 1, cg: 1, a: { h: [99, 38], t: 20, m: [148, 4], p: [108, 13], o: [115, 3], p2: [22, 8], o2: [28, 0] }, b: { h: [99, 38], t: 20, m: [148, 4], p: [22, 8], o: [28, 0], p2: [108, 13], o2: [115, 3] } },
  rowing: { cm: 1, cg: 1, objets: [['barre', 14]], a: { h: [72, 80], t: 22, m: [112, 47], p: D }, b: { h: [72, 80], t: 24, m: [94, 80], p: D } },
  tirage_horizontal: { cm: 1, cg: 1, objets: [['banc', 40, 78, 24], ['cable', 190, 62], ['appui', 142, 30]], a: { h: [60, 32], t: 80, m: [118, 66], p: [134, 30], o: [139, 43] }, b: { h: [60, 32], t: 96, m: [74, 56], p: [134, 30], o: [139, 43] } },
  rameur: { cm: 1, cg: 1, objets: [['rail', 26, 136, 14], ['cable', 178, 46], ['appui', 146, 22]], a: { h: [100, 25], t: 62, m: [168, 46], p: [138, 22], o: [143, 34] }, b: { h: [58, 25], t: 106, m: [66, 54], p: [138, 22], o: [143, 34] } },
  traction: { cm: 1, cg: 1, objets: [['fixe', 104, 188]], a: { h: [100, 86], t: 90, m: [104, 188], p: [92, 5], o: [101, -4] }, b: { h: [96, 118], t: 92, m: [104, 188], p: [82, 38], o: [90, 28] } },
  releve_genoux: { cm: 1, cg: 1, ang: 1, objets: [['fixe', 104, 188]], a: { h: [100, 86], t: 90, m: [104, 188], p: [97, 4], o: [108, -3] }, b: { h: [97, 87], t: 86, m: [104, 188], p: [126, 55], o: [139, 53] } },
  tirage_vertical: { cm: 1, cg: 1, objets: [['banc', 66, 104, 40], ['cable', 112, 196]], a: { h: [86, 48], t: 88, m: [104, 148], p: [124, 4] }, b: { h: [86, 48], t: 102, m: [102, 98], p: [124, 4] } },
  dips: { cm: 1, cg: 1, objets: [['fixe', 104, 78, 1]], a: { h: [94, 80], t: 84, m: [104, 78], p: [58, 24], o: [50, 14] }, b: { h: [88, 54], t: 66, m: [104, 78], p: [48, 12], o: [40, 2] } },
  extension_poulie: { cm: 1, cg: 1, ang: 1, objets: [['cable', 122, 198]], a: { h: [92, 86], t: 84, m: [114, 128], p: D }, b: { h: [92, 86], t: 84, m: [106, 85], p: D } },
  curl: { cm: 1, cg: 1, ang: 1, objets: [['haltere']], a: { h: [95, 86], t: 90, m: [101, 85], p: D }, b: { h: [95, 86], t: 90, m: [111, 129], p: D } },
  leg_extension: { cm: 1, cg: 1, ang: 1, objets: [['siege', 72, 42], ['boudin']], a: { h: [76, 50], t: 98, m: [84, 48], p: [116, 9] }, b: { h: [76, 50], t: 98, m: [84, 48], p: [158, 52], o: [161, 65] } },
  leg_curl: { cm: 1, cg: -1, ang: 1, objets: [['banc', 38, 138, 38], ['boudin']], a: { h: [96, 47], t: 180, m: [26, 30], p: [178, 46], o: [190, 40] }, b: { h: [96, 47], t: 180, m: [26, 30], p: [134, 88], o: [128, 100] } },
  presse_cuisses: { cm: 1, cg: 1, objets: [['dossier', 74, 22], ['plateau']], a: { h: [76, 30], t: 135, m: [84, 34], p: [112, 66], o: [103, 77] }, b: { h: [76, 30], t: 135, m: [84, 34], p: [133, 87], o: [124, 98] } },
  roue: { cm: 1, cg: 1, objets: [['roue']], a: { h: [62, 48], t: 16, m: [118, 11], p: [16, 6], o: [6, 2] }, b: { h: [82, 39], t: -4, m: [176, 11], p: [16, 6], o: [6, 2] } },
  deadbug: { cm: 1, cg: 1, a: { h: [104, 9], t: 180, m: [54, 61], p: [146, 48], o: [148, 61], m2: [54, 61], p2: [146, 48], o2: [148, 61] }, b: { h: [104, 9], t: 180, m: [4, 22], p: [146, 48], o: [148, 61], m2: [54, 61], p2: [184, 22], o2: [190, 34] } },
  birddog: { cm: 1, cg: 1, a: { h: [84, 47], t: 5, m: [134, 4], p: [44, 6], o: [34, 1], m2: [134, 4], p2: [44, 6], o2: [34, 1] }, b: { h: [84, 47], t: 5, m: [184, 62], p: [44, 6], o: [34, 1], m2: [134, 4], p2: [3, 56], o2: [-2, 44] } },
  superman: { cm: -1, cg: 1, a: { h: [92, 9], t: 0, m: [192, 5], p: [10, 6], o: [-2, 2] }, b: { h: [92, 9], t: 13, m: [190, 36], p: [12, 24], o: [0, 23] } },
  cobra: { cm: 1, cg: 1, a: { h: [84, 9], t: 1, m: [128, 4], p: [2, 6], o: [-10, 2] }, b: { h: [84, 10], t: 44, m: [126, 4], p: [2, 6], o: [-10, 2] } },
  enfant: { cm: 1, cg: 1, a: { h: [84, 47], t: 4, m: [140, 4], p: [48, 6], o: [37, 1] }, b: { h: [54, 30], t: -17, m: [154, 5], p: [48, 6], o: [37, 1] } },
  chien: { cm: 1, cg: 1, a: { h: [84, 47], t: 4, m: [146, 4], p: [52, 10], o: [60, 0] }, b: { h: [90, 84], t: -48, m: [153, 4], p: [62, 7], o: [74, 2] } },
  etirement_ischios: { cm: 1, cg: 1, a: { h: [58, 10], t: 90, m: [104, 40], p: [140, 7], o: [142, 20] }, b: { h: [58, 10], t: 42, m: [134, 22], p: [140, 7], o: [142, 20] } },
  etirement_hanche: { cm: 1, cg: 1, a: { h: [74, 48], t: 90, m: [104, 54], p: [116, 4], p2: [36, 7], o2: [26, 2] }, b: { h: [90, 43], t: 94, m: [118, 52], p: [118, 4], p2: [36, 7], o2: [26, 2] } },
  chaise: { cm: 1, cg: 1, objets: [['mur', 58]], a: { h: [66, 47], t: 90, m: [100, 52], p: [106, 4] }, b: { h: [66, 46], t: 90, m: [100, 51], p: [106, 4] } },
};
// Même mouvement, autre matériel.
const variante = (n, objets) => ({ ...P[n], objets: (P[n].objets || []).filter(o => !['barre', 'haltere', 'poignee', 'barreHanche'].includes(o[0])).concat(objets) });
P.militaire_halteres = variante('militaire', [['haltere']]);
P.presse_epaules = variante('presse_epaules', [['poignee']]);
P.couche_halteres = variante('couche', [['haltere']]);
P.charniere_halteres = variante('charniere', [['haltere']]);
P.charniere_vide = variante('charniere', []);
P.fente_halteres = variante('fente', [['haltere']]);
P.bulgare_halteres = variante('bulgare', [['haltere']]);
P.mollets_halteres = variante('mollets', [['haltere']]);
P.curl_barre = variante('curl', [['barre', 11]]);
module.exports = P;
