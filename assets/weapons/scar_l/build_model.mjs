// Run with node assets/weapons/scar_l/build_model.mjs. Coordinates are in the
// Godot viewmodel's Y-up space, with the muzzle facing -Z.
import { writeFileSync } from 'node:fs';

const gltf = {
  asset: { version: '2.0', generator: 'Bag Job SCAR-L' },
  scene: 0, scenes: [{ nodes: [] }], nodes: [], meshes: [], materials: [],
  buffers: [], bufferViews: [], accessors: [],
};
const parts = [];
const binary = [];
let byteLength = 0;

function material(name, rgb, metallic, roughness) {
  const linear = rgb.map((value) => ((value / 255 + 0.055) / 1.055) ** 2.4);
  return gltf.materials.push({
    name,
    pbrMetallicRoughness: { baseColorFactor: [...linear, 1], metallicFactor: metallic, roughnessFactor: roughness },
  }) - 1;
}

const anodized = material('FDE anodized aluminum', [166, 143, 102], 0.46, 0.45);
const panelEdge = material('Machined FDE edges', [183, 158, 115], 0.43, 0.52);
const polymer = material('Sand reinforced polymer', [164, 140, 98], 0.04, 0.67);
const molded = material('Textured grip polymer', [140, 119, 83], 0.02, 0.78);
const magazine = material('FDE magazine finish', [147, 124, 86], 0.48, 0.55);
const steel = material('Graphite phosphate steel', [67, 68, 65], 0.54, 0.52);
const machined = material('Machined steel', [94, 94, 88], 0.76, 0.40);
const black = material('Recesses and seams', [46, 44, 39], 0.24, 0.70);
const rubber = material('Butt pad rubber', [58, 56, 51], 0.02, 0.79);
const red = material('Red indicator', [177, 69, 42], 0.05, 0.62);
const white = material('Light indicator', [207, 193, 158], 0.03, 0.68);

function rootNode(name, translation) {
  const index = gltf.nodes.push({ name, translation }) - 1;
  gltf.scenes[0].nodes.push(index);
  return index;
}

function part(name, translation = [0, 0, 0], parent = null) {
  const index = parent === null ? rootNode(name, translation) : gltf.nodes.push({ name }) - 1;
  if (parent !== null) gltf.nodes[parent].children = [index];
  const entry = { index, name, translation, surfaces: new Map() };
  parts.push(entry);
  return entry;
}

function triangle(group, mat, a, b, c) {
  const ab = b.map((value, i) => value - a[i]);
  const ac = c.map((value, i) => value - a[i]);
  const normal = [ab[1] * ac[2] - ab[2] * ac[1], ab[2] * ac[0] - ab[0] * ac[2], ab[0] * ac[1] - ab[1] * ac[0]];
  const length = Math.hypot(...normal);
  if (length < 1e-10) return;
  if (!group.surfaces.has(mat)) group.surfaces.set(mat, { positions: [], normals: [] });
  const surface = group.surfaces.get(mat);
  for (const point of [a, b, c]) {
    surface.positions.push(...point.map((value, i) => value - group.translation[i]));
    surface.normals.push(...normal.map((value) => value / length));
  }
}

const cross = (a, b, c) => (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]);

function capTriangles(outline) {
  const remaining = outline.map((_, i) => i);
  const triangles = [];
  while (remaining.length > 3) {
    const ear = remaining.findIndex((i, at) => {
      const left = remaining.at(at - 1);
      const right = remaining[(at + 1) % remaining.length];
      const a = outline[left], b = outline[i], c = outline[right];
      return cross(a, b, c) > 1e-10 && !remaining.some((other) => {
        if (other === i || other === left || other === right) return false;
        const p = outline[other];
        return cross(a, b, p) >= 0 && cross(b, c, p) >= 0 && cross(c, a, p) >= 0;
      });
    });
    if (ear < 0) throw new Error(`Can't triangulate outline ${JSON.stringify(outline)}`);
    triangles.push([remaining.at(ear - 1), remaining[ear], remaining[(ear + 1) % remaining.length]]);
    remaining.splice(ear, 1);
  }
  return [...triangles, remaining];
}

function inset(outline, depth) {
  return outline.map(([u, v], i) => {
    const prev = outline.at(i - 1), next = outline[(i + 1) % outline.length];
    const left = Math.hypot(u - prev[0], v - prev[1]);
    const right = Math.hypot(u - next[0], v - next[1]);
    const a = [(prev[1] - v) / left, (u - prev[0]) / left];
    const b = [(v - next[1]) / right, (next[0] - u) / right];
    const offset = depth / Math.max(0.38, 1 + a[0] * b[0] + a[1] * b[1]);
    return [u + offset * (a[0] + b[0]), v + offset * (a[1] + b[1])];
  });
}

function band(group, mat, a, b) {
  for (let i = 0; i < a.length; i++) {
    const j = (i + 1) % a.length;
    triangle(group, mat, a[i], a[j], b[j]);
    triangle(group, mat, a[i], b[j], b[i]);
  }
}

function prism(group, mat, outline, low, high, bevel, point, edgeMat = mat) {
  const area = outline.reduce((sum, [u, v], i) => {
    const [nu, nv] = outline[(i + 1) % outline.length];
    return sum + u * nv - v * nu;
  }, 0);
  if (area < 0) outline = [...outline].reverse();
  const small = inset(outline, bevel);
  const ring = (profile, depth) => profile.map(([u, v]) => point(u, v, depth));
  const a = ring(small, low), b = ring(outline, low + bevel);
  const c = ring(outline, high - bevel), d = ring(small, high);
  band(group, edgeMat, a, b);
  band(group, mat, b, c);
  band(group, edgeMat, c, d);
  for (const [i, j, k] of capTriangles(small)) {
    triangle(group, mat, a[k], a[j], a[i]);
    triangle(group, mat, d[i], d[j], d[k]);
  }
}

// Side silhouettes use [distance towards the butt, height]. Reverse the
// extrusion axis so the winding stays positive in Godot coordinates.
function shape(group, mat, points, x1, x2, bevel = .001, edge = mat) {
  prism(group, mat, points, -x2, -x1, bevel, (z, y, depth) => [-depth, y, z], edge);
}

function block(group, mat, x1, x2, y1, y2, z1, z2, bevel = .00065) {
  shape(group, mat, [[z1, y1], [z2, y1], [z2, y2], [z1, y2]], x1, x2, bevel);
}

function capsule(z, y, length, height) {
  const radius = height / 2;
  return [-1, 1].flatMap((end) => Array.from({ length: 9 }, (_, i) => {
    const angle = (end < 0 ? Math.PI / 2 : -Math.PI / 2) + i * Math.PI / 8;
    return [z + end * (length / 2 - radius) + radius * Math.cos(angle), y + radius * Math.sin(angle)];
  }));
}

function circle(u, v, radius, count = 24) {
  return Array.from({ length: count }, (_, i) => {
    const angle = i * 2 * Math.PI / count;
    return [u + radius * Math.cos(angle), v + radius * Math.sin(angle)];
  });
}

function turned(group, mat, y, stations, count = 24) {
  const rings = stations.map(([z, radius]) => circle(0, y, radius, count).map(([x, h]) => [x, h, z]));
  for (let i = 1; i < rings.length; i++) band(group, mat, rings[i - 1], rings[i]);
  for (let i = 0; i < count; i++) {
    const j = (i + 1) % count;
    triangle(group, mat, [0, y, stations[0][0]], rings[0][j], rings[0][i]);
    triangle(group, mat, [0, y, stations.at(-1)[0]], rings.at(-1)[i], rings.at(-1)[j]);
  }
}

function ring(group, mat, y, outer, inner, near, far) {
  const outerPoints = circle(0, y, outer);
  const innerPoints = circle(0, y, inner);
  const at = (points, z) => points.map(([x, height]) => [x, height, z]);
  band(group, mat, at(outerPoints, near), at(outerPoints, far));
  band(group, mat, at(innerPoints, far), at(innerPoints, near));
  band(group, mat, at(innerPoints, near), at(outerPoints, near));
  band(group, mat, at(outerPoints, far), at(innerPoints, far));
}

function sideRange(sign, inner, outer) {
  return sign > 0 ? [inner, outer] : [-outer, -inner];
}

function screw(group, sign, z, y, depth, radius = .004) {
  shape(group, machined, circle(z, y, radius, 12), ...sideRange(sign, depth - .0002, depth + .001), .0004);
  shape(group, black, circle(z, y, radius * .42, 6), ...sideRange(sign, depth + .00095, depth + .0012), .00009);
}

const upper = part('UpperReceiver');
shape(upper, anodized, [[-.390,.087],[-.384,.075],[-.177,.075],[-.159,.071],[-.128,.075],[.088,.076],[.108,.089],[.108,.144],[.103,.153],[-.389,.153]], -.031,.031,.0048,panelEdge);
shape(upper, anodized, [[-.384,.126],[-.376,.114],[-.194,.114],[-.175,.107],[.092,.107],[.103,.117],[.103,.140],[-.384,.140]], -.033,.033,.0018);
shape(upper, steel, [[-.395,.147],[-.387,.159],[.103,.159],[.109,.150]], -.020,.020,.0016);
for (let i = 0; i < 43; i++) {
  const z = -.388 + i * .01145;
  shape(upper, steel, [[z,.157],[z+.0083,.157],[z+.0074,.163],[z+.001,.163]], -.022,.022,.0013);
}
shape(upper, steel, [[-.389,.084],[-.165,.084],[-.165,.071],[-.176,.066],[-.386,.066]], -.017,.017,.0018);
for (let i = 0; i < 19; i++) {
  const z = -.386 + .011 * i;
  block(upper, steel, -.021,.021,.063,.070,z,z+.0077);
}
for (const sign of [-1, 1]) {
  const add = (mat, outline, inner, outer, bevel) => shape(upper, mat, outline, ...sideRange(sign, inner, outer), bevel);
  add(steel, [[-.389,.089],[-.385,.122],[-.252,.119],[-.248,.094],[-.256,.085]], .025,.037,.002);
  for (let i = 0; i < 12; i++) {
    const z = -.384 + i * .011;
    add(steel, [[z,.087],[z+.008,.087],[z+.008,.120],[z,.120]], .036,.043,.0008);
  }
  for (const z of [-.369,-.330,-.291,-.252,-.213]) {
    add(panelEdge, capsule(z,.140,.030,.0085), .032,.0338,.00042);
    add(anodized, capsule(z,.140,.028,.0057), .0337,.0341,.00018);
  }
  add(panelEdge, capsule(-.179,.102,.067,.028), .031,.035,.0013);
  add(anodized, capsule(-.179,.102,.061,.023), .034,.0358,.0007);
  for (const z of [-.201,-.179,-.157]) screw(upper,sign,z,.102,.0358,.0035);
  for (const [z,y,depth] of [[-.382,.137,.033],[-.376,.106,.043],[-.276,.105,.043],[.083,.117,.033],[.093,.087,.031]]) screw(upper,sign,z,y,depth);
}
shape(upper, black, capsule(-.092,.136,.153,.010), -.0346,-.032,.0007);
shape(upper, black, [[-.137,.116],[-.131,.132],[-.038,.132],[-.027,.124],[-.030,.115]], .032,.035,.0008);
shape(upper, steel, [[-.139,.114],[-.132,.112],[-.029,.112],[-.023,.118],[-.027,.125],[-.032,.116]], .033,.037,.0007);

const bolt = part('BoltGroup', [0,.125,-.086]);
shape(bolt, machined, [[-.129,.118],[-.121,.129],[-.057,.129],[-.055,.119]], .033,.0357,.0007);
block(bolt, black, .0354,.0363,.119,.128,-.080,-.076,.00025);
shape(bolt, steel, capsule(-.052,.136,.027,.009), -.045,-.034,.0013);
shape(bolt, steel, [[-.057,.134],[-.051,.141],[-.035,.146],[-.027,.142],[-.028,.134],[-.046,.130]], -.056,-.043,.0018);
for (const z of [-.047,-.041,-.035]) block(bolt, machined, -.0567,-.055,.133,.140,z,z+.0018,.00032);

const lower = part('LowerReceiver');
shape(lower, polymer, [[-.162,.079],[.104,.080],[.107,.035],[.093,.022],[.040,.022],[.021,.027],[-.048,.027],[-.060,.010],[-.128,.013],[-.146,.027],[-.143,.045],[-.157,.064]], -.023,.023,.004);
shape(lower, polymer, [[-.143,.047],[-.066,.047],[-.055,.027],[-.060,.009],[-.132,.010],[-.145,.023]], -.025,.025,.0018);
shape(lower, black, [[-.136,.011],[-.065,.011],[-.061,.005],[-.137,.004]], -.023,.023,.0008);
shape(lower, polymer, [[-.060,.023],[-.052,.024],[-.049,-.002],[-.036,-.014],[.014,-.014],[.025,.022],[.032,.021],[.023,-.016],[.017,-.022],[-.038,-.022],[-.053,-.009],[-.060,.008]], -.014,.014,.0018);
shape(lower, steel, [[-.020,.028],[.001,.028],[.001,.012],[-.004,-.001],[-.017,-.009],[-.023,-.008],[-.014,.003],[-.011,.016],[-.014,.026]], -.0045,.0045,.0015);
shape(lower, polymer, [[.019,.025],[.055,.033],[.073,.021],[.075,-.005],[.098,-.064],[.095,-.074],[.034,-.075],[.027,-.068],[.033,-.056],[.016,-.016],[.011,.012]], -.0165,.0165,.0048);
shape(lower, molded, [[.031,.016],[.058,.018],[.067,.006],[.071,-.020],[.086,-.059],[.080,-.065],[.041,-.064],[.043,-.057],[.024,-.011]], -.0177,.0177,.0015);
for (const sign of [-1,1]) {
  for (let row = 0; row < 15; row++) {
    const y = -.058 + row * .0047;
    for (let col = 0; col < 7; col++) {
      const z = .047 - (y + .058) * .27 + .0046 * col + .0021 * (row % 2);
      if (z <= .080 + (.016 - y) * .18 && z < .065 - y * .28) {
        shape(lower, polymer, [[z,y-.001],[z+.0011,y],[z,y+.001],[z-.0011,y]], ...sideRange(sign,.0176,.0182), .00018);
      }
    }
  }
  for (const [z,y] of [[-.144,.064],[-.059,.058],[.073,.065],[.085,.038]]) screw(lower,sign,z,y,.023,.0038);
  shape(lower, black, circle(.022,.054,.010), ...sideRange(sign,.022,.025), .0008);
  shape(lower, steel, capsule(.032,.058,.032,.008), ...sideRange(sign,.024,.031), .0015);
  shape(lower, red, circle(.032,.074,.0019,10), ...sideRange(sign,.0228,.0241), .00043);
  shape(lower, white, circle(.041,.051,.0017,10), ...sideRange(sign,.0228,.0241), .00043);
}
shape(lower, steel, capsule(-.075,.047,.041,.010), -.028,-.022,.0015);
shape(lower, steel, [[-.095,.041],[-.092,.053],[-.083,.060],[-.080,.069],[-.072,.069],[-.070,.051],[-.077,.039]], -.030,-.023,.0014);
shape(lower, steel, [[-.081,.046],[-.072,.059],[-.054,.060],[-.051,.049],[-.059,.045]], .022,.029,.0014);

const magazineOrigin = [0,.014,-.102];
const mag = part('Magazine', magazineOrigin, rootNode('MagazinePivot', magazineOrigin));
const magazineStations = [
  [.024,-.095,.014,.030], [.003,-.097,.015,.032],[-.030,-.101,.0155,.033],
  [-.062,-.107,.0155,.034],[-.091,-.115,.0155,.035],[-.107,-.121,.015,.0355],
  [-.114,-.123,.017,.036],[-.119,-.124,.016,.035],
];
const magLoops = [...magazineStations].reverse().map(([y,z,w,d]) => [
  [-w+.003,z-d], [w-.003,z-d], [w,z-d+.004], [w,z+d-.004],
  [w-.003,z+d], [-w+.003,z+d], [-w,z+d-.004], [-w,z-d+.004],
].reverse().map(([x,depth]) => [x,y,depth]));
for (let i = 1; i < magLoops.length; i++) band(mag, i === 1 ? steel : magazine, magLoops[i-1], magLoops[i]);
for (let i = 1; i < magLoops[0].length - 1; i++) {
  triangle(mag, steel, magLoops[0][0], magLoops[0][i+1], magLoops[0][i]);
  triangle(mag, black, magLoops.at(-1)[0], magLoops.at(-1)[i], magLoops.at(-1)[i+1]);
}
for (const sign of [-1,1]) {
  for (const stride of [-.022,-.008,.009,.024]) {
    const spine = magazineStations.slice(1,-2).map(([y,z]) => [z+stride,y]);
    const ledge = [...spine.map(([z,y]) => [z-.0025,y]), ...spine.reverse().map(([z,y]) => [z+.0025,y])];
    shape(mag, magazine, ledge, ...sideRange(sign,.0148,.0175), .0008,panelEdge);
  }
  shape(mag, molded, capsule(-.112,-.102,.042,.0038), ...sideRange(sign,.015,.016), .00038);
}

const stock = part('FoldingStock', [0,.122,.112]);
shape(stock, steel, [[.101,.145],[.117,.145],[.126,.133],[.126,.072],[.117,.041],[.104,.034]], -.028,.028,.002);
shape(stock, polymer, [[.116,.158],[.151,.157],[.201,.150],[.251,.146],[.282,.134],[.291,.113],[.281,.075],[.263,.062],[.19,.061],[.139,.065],[.12,.081]], -.027,.027,.005);
shape(stock, polymer, [[.139,.155],[.184,.159],[.243,.153],[.270,.145],[.288,.131],[.285,.112],[.259,.112],[.183,.121],[.134,.124]], -.030,.030,.0045);
shape(stock, black, [[.123,.120],[.185,.119],[.257,.110],[.281,.107],[.281,.104],[.256,.107],[.184,.116],[.123,.117]], -.0278,.0278,.0005);
shape(stock, polymer, [[.261,.119],[.294,.127],[.361,.128],[.365,.116],[.342,.109],[.314,.112],[.284,.112],[.281,.087],[.296,.073],[.326,.074],[.359,.115],[.365,.111],[.364,-.031],[.352,-.041],[.337,-.033],[.323,-.014],[.308,.016],[.279,.065],[.261,.067]], -.021,.021,.0036);
shape(stock, molded, [[.298,.072],[.326,.075],[.355,.101],[.352,.086],[.330,.043],[.321,.028]], -.0215,.0215,.0017);
shape(stock, steel, [[.325,.078],[.350,.096],[.353,.085],[.339,.058],[.325,.054],[.318,.067]], -.024,.024,.0019);
shape(stock, rubber, [[.355,-.035],[.363,-.043],[.375,-.042],[.379,-.036],[.379,.128],[.373,.135],[.360,.136],[.354,.128]], -.027,.027,.0036);
for (let i = 0; i < 29; i++) {
  const y = -.035 + i * .0058;
  block(stock,rubber,-.024,.024,y,y+.0031,.377,.382,.00065);
}
for (const sign of [-1,1]) {
  shape(stock, steel, [[.133,.125],[.151,.125],[.153,.108],[.133,.108]], ...sideRange(sign,.027,.030), .0013);
  shape(stock, black, capsule(.134,.088,.023,.020), ...sideRange(sign,.026,.029), .0011);
  screw(stock,sign,.269,.120,.029,.0042);
  screw(stock,sign,.344,.033,.021,.0041);
  for (let i = 0; i < 7; i++) {
    const y = .012 + i * .007;
    const z = .324 - i * .0041;
    shape(stock, polymer, [[z-.008,y],[z+.004,y],[z+.005,y+.003],[z-.006,y+.003]], ...sideRange(sign,.019,.022), .00048);
  }
}

const barrel = part('BarrelShroud');
turned(barrel,steel,.111,[[-.504,.009],[-.487,.010],[-.467,.010],[-.466,.0125],[-.453,.0125],[-.446,.014],[-.417,.014],[-.413,.0165],[-.388,.0165],[-.365,.0125]]);
turned(barrel,machined,.111,[[-.462,.012],[-.459,.015],[-.452,.015],[-.448,.012]],16);
shape(barrel, steel, [[-.442,.109],[-.433,.137],[-.409,.137],[-.392,.123],[-.391,.098],[-.427,.094]], -.019,.019,.0022);
for (const sign of [-1,1]) screw(barrel,sign,-.426,.120,.019,.0048);

const muzzle = part('MuzzleDevice',[0,.111,-.507]);
turned(muzzle,steel,.111,[[-.506,.009],[-.502,.013],[-.492,.015],[-.481,.014],[-.478,.010]],18);
ring(muzzle,steel,.111,.014,.006,-.530,-.526);
ring(muzzle,black,.111,.007,.0047,-.526,-.502);
for (let i = 0; i < 4; i++) {
  const angle = (i + .5) * Math.PI / 2;
  const trig = [Math.cos(angle),Math.sin(angle)];
  const profile = [[-.529,.008],[-.529,.013],[-.523,.015],[-.509,.015],[-.501,.013],[-.501,.008]];
  prism(muzzle,steel,profile,-.0038,.0038,.0008,(z,r,w) => [r*trig[0]-w*trig[1],.111+r*trig[1]+w*trig[0],z]);
}

const front = part('FrontSight', [0,.142,-.424]);
block(front,steel,-.020,.020,.129,.143,-.438,-.410,.0016);
shape(front, steel, [[-.434,.140],[-.416,.140],[-.415,.154],[-.418,.162],[-.432,.164],[-.436,.156]], -.016,.016,.0015);
for (const sign of [-1,1]) {
  const ears = [[-.435,.155],[-.432,.170],[-.438,.182],[-.437,.190],[-.429,.190],[-.422,.179],[-.416,.161]];
  shape(front, steel, ears, ...sideRange(sign,.008,.015), .0014);
  screw(front,sign,-.426,.151,.016,.0048);
}
shape(front,machined,[[-.429,.159],[-.420,.159],[-.423,.181],[-.426,.183],[-.428,.183]],-.0025,.0025,.00065);

const rear = part('RearSight',[0,.163,.070]);
block(rear,steel,-.018,.018,.159,.169,.053,.094,.0016);
shape(rear, steel, [[.057,.165],[.084,.165],[.088,.172],[.082,.177],[.065,.177],[.055,.172]], -.013,.013,.0014);
ring(rear,steel,.183,.0091,.0049,.067,.074);
ring(rear,machined,.183,.0068,.0049,.074,.075);
for (const sign of [-1,1]) {
  shape(rear,steel,[[.060,.171],[.067,.175],[.068,.187],[.074,.190],[.079,.185],[.080,.171]], ...sideRange(sign,.009,.015),.001);
  screw(rear,sign,.082,.173,.013,.0044);
}

function accessor(values, bounds) {
  const bytes = Buffer.alloc(values.length * 4);
  values.forEach((value, i) => bytes.writeFloatLE(value, i * 4));
  const view = gltf.bufferViews.push({ buffer: 0, byteOffset: byteLength, byteLength: bytes.length, target: 34962 }) - 1;
  byteLength += bytes.length;
  binary.push(bytes);
  const entry = { bufferView: view, componentType: 5126, count: values.length / 3, type: 'VEC3' };
  if (bounds) {
    entry.min = [Infinity, Infinity, Infinity];
    entry.max = [-Infinity, -Infinity, -Infinity];
    values.forEach((value, i) => {
      const axis = i % 3;
      entry.min[axis] = Math.min(entry.min[axis], value);
      entry.max[axis] = Math.max(entry.max[axis], value);
    });
  }
  return gltf.accessors.push(entry) - 1;
}

for (const group of parts) {
  const primitives = Array.from(group.surfaces, ([mat, surface]) => ({
    attributes: { POSITION: accessor(surface.positions, true), NORMAL: accessor(surface.normals, false) },
    material: mat,
  }));
  gltf.nodes[group.index].mesh = gltf.meshes.push({ name: group.name, primitives }) - 1;
}
gltf.buffers.push({ byteLength });
const json = JSON.stringify(gltf);
const jsonBytes = Buffer.from(json.padEnd(Math.ceil(Buffer.byteLength(json) / 4) * 4));
const header = Buffer.alloc(12);
header.write('glTF');
header.writeUInt32LE(2, 4);
header.writeUInt32LE(28 + jsonBytes.length + byteLength, 8);
function chunkHeader(length, tag) {
  const chunk = Buffer.alloc(8);
  chunk.writeUInt32LE(length);
  chunk.write(tag, 4, 4, 'ascii');
  return chunk;
}
writeFileSync(new URL('scar_l.glb', import.meta.url), Buffer.concat([
  header, chunkHeader(jsonBytes.length, 'JSON'), jsonBytes,
  chunkHeader(byteLength, 'BIN\0'), ...binary,
]));
