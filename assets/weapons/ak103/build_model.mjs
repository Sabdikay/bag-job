// Regenerate with node assets/weapons/ak103/build_model.mjs.
// Contours are traced in reference-image space and scaled to the game rig.
import { writeFileSync } from 'node:fs';

const gltf = {
  asset: { version: '2.0', generator: 'Bag Job AK-103' },
  scene: 0, scenes: [{ nodes: [] }], nodes: [], meshes: [], materials: [],
  buffers: [], bufferViews: [], accessors: [],
};
const parts = [];
const binary = [];
let byteLength = 0;
const size = .000745;
const z = pixel => (478 - pixel) * size;
const y = pixel => .112 + (410 - pixel) * size;
const point = (u, v, depth) => [-depth, y(v), z(u)];

function material(name, color, metallicFactor, roughnessFactor) {
  const linear = color.map(value => ((value / 255 + .055) / 1.055) ** 2.4);
  return gltf.materials.push({
    name, pbrMetallicRoughness: { baseColorFactor: [...linear, 1], metallicFactor, roughnessFactor },
  }) - 1;
}

const steel = material('Satin black steel', [69, 72, 74], .63, .43);
const coverSteel = material('Stamped cover steel', [68, 71, 73], .58, .51);
const edge = material('Burnished steel edges', [79, 81, 82], .62, .52);
const dark = material('Dark parkerized steel', [48, 51, 53], .67, .55);
const recess = material('Shadowed metal', [37, 39, 40], .35, .69);
const polymer = material('Charcoal polymer', [52, 55, 55], .03, .70);
const polymerEdge = material('Molded polymer edges', [60, 62, 62], .02, .64);
const gripTexture = material('Matte grip texture', [44, 46, 47], .02, .83);
const rubber = material('Textured butt pad', [38, 41, 42], .02, .88);

function node(name, translation, parent) {
  const index = gltf.nodes.push({ name, translation }) - 1;
  if (parent === undefined) gltf.scenes[0].nodes.push(index);
  else (gltf.nodes[parent].children ??= []).push(index);
  return index;
}

function part(name, translation = [0, 0, 0], parent) {
  const entry = { index: node(name, parent === undefined ? translation : [0, 0, 0], parent),
    name, translation, surfaces: new Map() };
  parts.push(entry);
  return entry;
}

function triangle(group, mat, a, b, c, vertexNormals) {
  const ab = b.map((value, i) => value - a[i]);
  const ac = c.map((value, i) => value - a[i]);
  const normal = [ab[1] * ac[2] - ab[2] * ac[1], ab[2] * ac[0] - ab[0] * ac[2], ab[0] * ac[1] - ab[1] * ac[0]];
  const length = Math.hypot(...normal);
  if (length < 1e-10) return;
  if (!group.surfaces.has(mat)) group.surfaces.set(mat, { positions: [], normals: [] });
  const surface = group.surfaces.get(mat);
  for (const [i, vertex] of [a, b, c].entries()) {
    surface.positions.push(...vertex.map((value, i) => value - group.translation[i]));
    surface.normals.push(...(vertexNormals?.[i] ?? normal.map(value => value / length)));
  }
}

function band(group, mat, a, b, normalsA, normalsB) {
  for (let i = 0; i < a.length; i++) {
    const j = (i + 1) % a.length;
    triangle(group, mat, a[i], a[j], b[j], normalsA && [normalsA[i], normalsA[j], normalsB[j]]);
    triangle(group, mat, a[i], b[j], b[i], normalsA && [normalsA[i], normalsB[j], normalsB[i]]);
  }
}

const cross = (a, b, c) => (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]);

function triangulate(outline) {
  const remaining = outline.map((_, index) => index);
  const triangles = [];
  while (remaining.length > 3) {
    const ear = remaining.findIndex((index, at) => {
      const left = remaining.at(at - 1);
      const right = remaining[(at + 1) % remaining.length];
      const a = outline[left], b = outline[index], c = outline[right];
      return cross(a, b, c) > 1e-8 && !remaining.some(other => {
        if (other === left || other === index || other === right) return false;
        const p = outline[other];
        return cross(a, b, p) >= 0 && cross(b, c, p) >= 0 && cross(c, a, p) >= 0;
      });
    });
    if (ear < 0) throw new Error('Invalid profile ' + JSON.stringify(outline));
    triangles.push([remaining.at(ear - 1), remaining[ear], remaining[(ear + 1) % remaining.length]]);
    remaining.splice(ear, 1);
  }
  return [...triangles, remaining];
}

function inset(outline, width) {
  return outline.map(([u, v], i) => {
    const [pu, pv] = outline.at(i - 1), [nu, nv] = outline[(i + 1) % outline.length];
    const left = Math.hypot(u - pu, v - pv), right = Math.hypot(nu - u, nv - v);
    const a = [(pv - v) / left, (u - pu) / left];
    const b = [(v - nv) / right, (nu - u) / right];
    const offset = width / Math.max(.45, 1 + a[0] * b[0] + a[1] * b[1]);
    return [u + offset * (a[0] + b[0]), v + offset * (a[1] + b[1])];
  });
}

function shape(group, mat, outline, x1, x2, bevel = 1.6, trim = mat) {
  const area = outline.reduce((sum, [u, v], i) => {
    const [nu, nv] = outline[(i + 1) % outline.length];
    return sum + u * nv - v * nu;
  }, 0);
  if (area < 0) outline = [...outline].reverse();
  const small = inset(outline, bevel);
  const depth = Math.min(bevel * size, (x2 - x1) * .46);
  const at = (profile, x) => profile.map(([u, v]) => point(u, v, -x));
  const a = at(small, x2), b = at(outline, x2 - depth);
  const c = at(outline, x1 + depth), d = at(small, x1);
  band(group, trim, a, b);
  band(group, mat, b, c);
  band(group, trim, c, d);
  for (const [i, j, k] of triangulate(small)) {
    triangle(group, mat, a[k], a[j], a[i]);
    triangle(group, mat, d[i], d[j], d[k]);
  }
}

const side = (sign, inside, outside) => sign > 0 ? [inside, outside] : [-outside, -inside];

function ellipse(u, v, rx, ry, count = 20, slope = 0) {
  return Array.from({ length: count }, (_, i) => {
    const angle = i * 2 * Math.PI / count;
    const offset = rx * Math.cos(angle);
    return [u + offset, v + ry * Math.sin(angle) + offset * slope];
  });
}

function panel(group, rimMat, faceMat, outer, inner, outerX, innerX, sign) {
  const at = (profile, x) => profile.map(([u, v]) => [x * sign, y(v), z(u)]);
  const rim = at(outer, outerX), face = at(inner, innerX);
  if (sign > 0) band(group, rimMat, face, rim);
  else band(group, rimMat, rim, face);
  for (const [i, j, k] of triangulate(inner)) {
    if (sign > 0) triangle(group, faceMat, face[k], face[j], face[i]);
    else triangle(group, faceMat, face[i], face[j], face[k]);
  }
}

function rivet(group, sign, u, v, radius, x, pin = false) {
  shape(group, dark, ellipse(u, v, radius + 1, radius + 1, 12), ...side(sign, x - .0004, x + .0010), .45);
  shape(group, pin ? recess : edge, ellipse(u, v, radius - .45, radius - .45, 12),
    ...side(sign, x + .0008, x + .0015), .35);
}

function turned(group, mat, height, stations, count = 28) {
  // Successive stations travel toward the front of the view model.
  const rings = stations.map(([u, radius]) => Array.from({ length: count }, (_, i) => {
    const theta = i * 2 * Math.PI / count;
    return [size * radius * Math.cos(theta), y(height) + size * radius * Math.sin(theta), z(u)];
  }));
  for (let i = 1; i < rings.length; i++) {
    const taper = (stations[i][1] - stations[i - 1][1]) / (stations[i][0] - stations[i - 1][0]);
    const length = Math.hypot(1, taper);
    const normals = rings[i].map((_, j) => {
      const theta = j * 2 * Math.PI / count;
      return [Math.cos(theta) / length, Math.sin(theta) / length, taper / length];
    });
    band(group, mat, rings[i], rings[i - 1], normals, normals);
  }
  for (let i = 0; i < count; i++) {
    const j = (i + 1) % count;
    triangle(group, mat, [0, y(height), z(stations[0][0])], rings[0][i], rings[0][j]);
    triangle(group, mat, [0, y(height), z(stations.at(-1)[0])], rings.at(-1)[j], rings.at(-1)[i]);
  }
}

function loft(group, mat, stations, section) {
  const rings = stations.map(([u, top, bottom, halfWidth]) =>
    section.map(([x, vertical]) => [x * halfWidth, y(top + (bottom - top) * vertical), z(u)]));
  const normals = rings.map((ring, i) => ring.map((_, j) => {
    const before = ring.at(j - 1), after = ring[(j + 1) % ring.length];
    const dx = after[0] - before[0], dy = after[1] - before[1];
    const back = rings[Math.max(0, i - 1)][j], front = rings[Math.min(rings.length - 1, i + 1)][j];
    const dz = back[2] - front[2];
    const normal = [dy * dz, -dx * dz, dx * (back[1] - front[1]) - dy * (back[0] - front[0])];
    const length = Math.hypot(...normal);
    return normal.map(value => value / length);
  }));
  for (let i = 1; i < rings.length; i++) {
    band(group, mat, rings[i], rings[i - 1], normals[i], normals[i - 1]);
  }
  for (const [i, j, k] of triangulate(section.map(([x, vertical]) => [x, -vertical]))) {
    triangle(group, mat, rings[0][i], rings[0][j], rings[0][k]);
    triangle(group, mat, rings.at(-1)[i], rings.at(-1)[k], rings.at(-1)[j]);
  }
}

const arch = [[0,0],[-.38,.025],[-.67,.11],[-.86,.26],[-.97,.53],[-1,.81],[-.96,.94],
  [-.75,1],[.75,1],[.96,.94],[1,.81],[.97,.53],[.86,.26],[.67,.11],[.38,.025]];
const foreSection = [[-.40,0],[-.80,.09],[-1,.24],[-1,.72],[-.91,.86],[-.72,.96],[-.40,1],
  [.40,1],[.72,.96],[.91,.86],[1,.72],[1,.24],[.80,.09],[.40,0]];

const receiver = part('Receiver');
shape(receiver, steel, [[334,407],[343,398],[552,394],[585,389],[675,390],[691,400],[691,447],[680,451],
  [480,460],[382,466],[339,463],[335,453]], -.0255, .0255, 3.0, edge);
shape(receiver, dark, [[341,409],[373,407],[643,401],[687,400],[687,406],[643,407],[370,413],[342,416]],
  -.0265, .0265, 1.1);
shape(receiver, dark, [[343,459],[484,453],[674,446],[686,445],[685,449],[480,460],[345,466]],
  -.0265, .0265, .75);
for (const sign of [-1, 1]) {
  panel(receiver, edge, dark, ellipse(575,438,20,8), ellipse(575,438,17,5.5), .0274, .0259, sign);
  for (const [u,v,r] of [[354,416,3.5],[361,452,3],[397,432,4],[498,438,3.2],[520,442,3.5],
    [530,418,4.5],[553,423,3],[605,437,4],[649,414,4],[673,414,3.5]]) {
    rivet(receiver, sign, u, v, r, .026, u === 530 || u === 361);
  }
}

const cover = part('ReceiverCover');
loft(cover, coverSteel, [[339,401,408,.022],[350,387,407,.025],[368,366,407,.0256],[378,362,407,.0258],
  [410,362,407,.0258],[636,363,404,.0254],[655,363,404,.0244],[668,369,401,.022]], arch);
shape(cover, dark, [[342,397],[369,384],[545,382],[554,377],[652,374],[666,379],[666,393],
  [551,404],[347,410]], .0235,.0272, 1.2);
shape(cover, edge, [[354,389],[381,384],[542,382],[548,384],[540,387],[378,388],[353,393]], .026,.0276,.42);
shape(cover, recess, [[511,404],[530,389],[551,383],[652,379],[669,382],[668,404],[642,405],[538,410]],
  .0267,.0279,1.0);
shape(cover, dark, [[341,380],[351,383],[352,391],[345,397],[339,394]], -.013,.014,1.3);

const bolt = part('BoltGroup', [.027, y(393), z(648)]);
shape(bolt, dark, [[527,401],[539,389],[646,386],[660,388],[660,400],[648,406],[535,407]], .0269,.0292,1.5);
shape(bolt, edge, [[532,399],[547,391],[650,388],[654,392],[547,395],[534,403]], .0291,.0301,.75);
shape(bolt, steel, [[635,391],[655,389],[661,395],[658,405],[640,409],[633,405]], .028,.041,2.0,edge);

const selector = part('Selector', [.029, y(432), z(423)]);
shape(selector, steel, [[409,423],[416,415],[453,411],[524,400],[537,399],[536,408],[522,412],
  [463,423],[431,442],[421,444],[412,440]], .0278,.0318,2.2,edge);
shape(selector, dark, [[421,432],[460,415],[525,405],[529,407],[466,423],[430,438],[422,440]],
  .0308,.033,1.25);
rivet(selector, 1, 422, 431, 6, .032);
shape(selector, steel, [[517,397],[533,392],[541,394],[541,403],[532,408],[520,411]], .028,.038,1.4,edge);

const mount = part('SideOpticBase');
shape(mount, dark, [[365,420],[378,414],[436,413],[459,417],[476,415],[496,415],[496,425],
  [476,430],[460,429],[439,438],[384,442],[366,438]], -.0345,-.0245,2.4,steel);
shape(mount, steel, [[371,418],[486,415],[493,417],[493,421],[468,423],[440,427],[373,431],[369,428]],
  -.037,-.0331,1.0,edge);
for (const u of [381,432,481]) rivet(mount, -1, u, 426, 3.6, .037, true);

const stock = part('Stock', [0,y(428),z(332)]);
shape(stock, polymer, [[9,410],[34,408],[199,408],[222,415],[246,415],[286,408],[329,406],[340,412],
  [341,461],[310,469],[271,475],[213,489],[151,505],[77,528],[33,541],[12,542],[7,536],[11,501],[12,455]],
  -.0215,.0215,6,polymerEdge);
for (const sign of [-1, 1]) {
  panel(stock, polymerEdge, gripTexture, ellipse(130,460,74,11,24,-.13), ellipse(130,460,66,6,24,-.13),
    .023,.0217,sign);
  shape(stock, gripTexture, ellipse(77,517,14,3.5,14,-.12), ...side(sign,.0210,.0224),.75,polymerEdge);
  shape(stock, dark, [[280,416],[289,411],[300,415],[308,431],[309,449],[301,462],[290,466],[283,462],[278,448]],
    ...side(sign,.0202,.025),1.8,steel);
  shape(stock, recess, ellipse(294,439,6,14,14,-.15), ...side(sign,.0245,.026),.9);
}
shape(stock, rubber, [[8,409],[20,410],[22,422],[23,453],[21,522],[17,538],[11,542],[7,539],[8,523],
  [11,501],[12,465],[10,440]], -.023,.023,2.3);
for (let v = 424; v < 531; v += 10) {
  shape(stock, gripTexture, [[8,v],[15,v-1],[17,v+2],[9,v+3]], -.0235,.0235,.75);
}
shape(stock, dark, [[305,411],[330,406],[344,411],[345,460],[326,464],[305,468],[302,457]],
  -.025,.025,2.3,steel);

const grip = part('PistolGrip');
shape(grip, polymer, [[353,462],[429,459],[434,467],[433,479],[426,488],[413,520],[399,561],[390,586],
  [396,594],[390,603],[378,606],[349,598],[339,593],[336,582],[342,561],[351,533],[361,506],[361,495],
  [353,480]], -.018,.018,5,polymerEdge);
for (const sign of [-1,1]) {
  shape(grip, gripTexture, [[375,495],[404,490],[399,513],[374,587],[347,581],[350,565]],
    ...side(sign,.017,.019),2.5);
  for (let row = 0; row < 18; row++) {
    const v = 499 + row * 4.6;
    for (let column = 0; column < 5; column++) {
      const u = 378 - row * 1.50 + column * 4.2 + (row % 2) * 1.5;
      shape(grip, polymer, [[u,v-1.5],[u+1.45,v],[u,v+1.5],[u-1.45,v]], ...side(sign,.0189,.0198),.28);
    }
  }
}
shape(grip, polymerEdge, [[354,472],[429,469],[430,474],[427,480],[355,483]], -.0188,.0188,1.5);

const controls = part('TriggerGuard');
shape(controls, steel, [[429,463],[435,465],[435,483],[441,494],[450,501],[499,497],[504,493],[505,466],
  [511,465],[511,494],[504,502],[449,508],[439,505],[432,496],[428,482]], -.010,.010,1.25,edge);
shape(controls, dark, [[500,457],[524,455],[530,461],[527,488],[520,494],[504,496],[501,489]], -.018,.018,1.75);
shape(controls, steel, [[517,469],[531,467],[530,490],[522,510],[518,512],[521,489]], -.0055,.0055,1.1,edge);
const trigger = part('Trigger', [0,y(460),z(449)]);
shape(trigger, steel, [[445,459],[463,458],[461,465],[456,470],[457,481],[464,490],[470,495],[465,497],
  [457,492],[451,485],[447,472]], -.0051,.0051,1.35,edge);

const magOrigin = [0,y(452),z(565)];
const magazinePivot = node('MagazinePivot', magOrigin);

function buildMagazine(name, extended) {
  const magazine = part(name, magOrigin, magazinePivot);
  function shell(mat, outline, x1, x2, bevel, trim) {
    if (extended) {
      outline = outline.map(([u, v]) => {
        // Continue the curve below the shared neck and locking surfaces.
        const t = Math.max(0, Math.min(1, (v - 510) / 180));
        const bend = t * t * (3 - 2 * t);
        return [u + 67 * bend, v + 47 * bend];
      });
    }
    shape(magazine, mat, outline, x1, x2, bevel, trim);
  }

  shell(polymer, [[529,452],[607,446],[622,450],[629,475],[641,506],[657,535],[676,561],[696,583],
    [715,602],[731,612],[731,625],[704,670],[684,690],[665,674],[641,655],[616,633],[596,608],[578,581],
    [561,549],[548,515],[536,480]], -.0205,.0205,5.0,polymerEdge);
  const ribs = [[625,485],[636,511],[648,535],[663,558],[683,582],[706,604]];
  if (extended) ribs.push([721,619]);
  for (const sign of [-1,1]) {
    shell(gripTexture, [[601,447],[618,448],[627,477],[639,509],[657,540],[680,569],[706,597],
      [732,613],[727,628],[706,615],[692,604],[667,578],[649,552],[631,522],[616,488],[605,462]],
      ...side(sign,.017,.0213),2.6,polymerEdge);
    for (const [u,v] of ribs) {
      shell(polymerEdge, [[u-6,v+2],[u+6,v-3],[u+7,v],[u-4,v+5]], ...side(sign,.020,.0222),.74);
    }
    shell(gripTexture, ellipse(685,645,12,14,16,.42), ...side(sign,.020,.0211),1.25);
  }
  shell(gripTexture, [[675,678],[685,682],[718,628],[728,620],[734,625],[716,655],[700,678],
    [684,694],[677,689]], -.0225,.0225,2.2,polymerEdge);
  shell(polymerEdge, [[529,451],[617,448],[622,452],[622,459],[532,464],[528,461]], -.022,.022,1.5);
}

buildMagazine('Magazine', false);
buildMagazine('ExtendedMagazine', true);

const foreEnd = part('Handguard', [0,y(419),z(690)]);
loft(foreEnd, polymer, [[685,393,443,.023],[692,390,453,.027],[702,391,458,.028],
  [719,392,452,.0285],[748,393,445,.0285],[862,392,444,.0277],[892,390,443,.026],[906,394,440,.0235]], foreSection);
for (const sign of [-1,1]) {
  shape(foreEnd, gripTexture, [[686,396],[888,394],[893,399],[891,421],[835,421],[803,424],[764,442],
    [690,444],[685,436]], ...side(sign,.024,.0291),1.9,polymerEdge);
  for (let rib = 0; rib < 7; rib++) {
    const v = 398 + rib * 6.0;
    const end = rib < 4 ? 882 - rib * 5 : 790 - (rib - 4) * 14;
    shape(foreEnd, polymerEdge, [[690,v],[end,v-1],[end-4,v+2],[690,v+3]], ...side(sign,.0285,.0305),.9);
  }
  for (let u = 849; u <= 885; u += 7) {
    shape(foreEnd, polymer, [[u,399],[u+3,398],[u+3,419],[u,420]], ...side(sign,.0296,.0313),.75);
  }
}
loft(foreEnd, polymer, [[745,360,394,.018],[756,356,393,.022],[767,355,393,.024],[812,355,392,.0248],
  [871,358,392,.024],[894,358,392,.022],[904,363,391,.019]], arch);
loft(foreEnd, dark, [[685,392,446,.025],[691,391,446,.026],[695,393,445,.026]], foreSection);
loft(foreEnd, dark, [[891,358,443,.024],[897,357,443,.0259],[905,359,442,.025],[910,364,438,.021]], foreSection);

const barrel = part('BarrelGroup');
turned(barrel, steel, 411, [[893,16],[914,16],[920,11],[998,10],[1004,12],[1033,12],
  [1045,8.8],[1123,8.8],[1128,11],[1167,11]], 30);
turned(barrel, dark, 432, [[899,3.8],[914,3.8],[922,2.8],[1120,2.8],[1131,3.8],[1158,3.8]], 18);
turned(barrel, steel, 377, [[904,15],[921,15],[928,12],[978,12],[985,10.7],[1016,10.7],[1023,9.5]], 30);
shape(barrel, dark, [[996,366],[1016,366],[1021,371],[1023,385],[1029,396],[1043,400],[1047,409],
  [1041,420],[1000,425],[995,420],[997,404],[1007,389]], -.0148,.0148,3.0,edge);
shape(barrel, dark, [[1030,417],[1046,414],[1047,434],[1042,437],[1032,436]], -.011,.011,1.7);
for (const sign of [-1,1]) rivet(barrel, sign, 1007, 418, 3.5, .015, true);

const front = part('FrontSight');
shape(front, steel, [[1118,405],[1129,398],[1137,386],[1157,386],[1161,399],[1166,403],[1166,424],
  [1160,432],[1120,432],[1117,426]], -.017,.017,2.4,edge);
for (const sign of [-1,1]) {
  shape(front, steel, [[1132,399],[1134,385],[1140,365],[1144,348],[1148,343],[1158,342],[1163,347],
    [1163,354],[1159,358],[1154,355],[1149,366],[1145,376],[1143,384],[1147,391],[1153,392],
    [1158,386],[1159,377],[1155,371],[1157,362],[1161,356],[1162,371],[1161,388],[1164,398]],
    ...side(sign,.0074,.0147),1.3,edge);
  rivet(front, sign, 1125, 424, 3.1, .017);
  rivet(front, sign, 1154, 421, 3.0, .017, true);
}
shape(front, recess, [[1143,381],[1154,381],[1152,365],[1150,350],[1146,350],[1145,369]], -.0028,.0028,.8);

const rear = part('RearSight');
shape(rear, steel, [[646,381],[659,371],[665,363],[693,361],[721,360],[739,361],[747,366],[753,384],
  [749,393],[660,396],[646,390]], -.018,.018,2.7,edge);
shape(rear, recess, [[647,360],[659,360],[686,358],[714,358],[724,360],[724,365],[716,368],[648,368]],
  -.008,.008,1.1);
for (const sign of [-1,1]) {
  shape(rear, dark, [[647,345],[652,345],[655,350],[681,351],[708,348],[723,347],[731,351],[731,357],
    [714,362],[669,360],[649,365]], ...side(sign,.0059,.0119),1.15,edge);
  shape(rear, steel, [[706,366],[712,352],[720,346],[733,346],[743,352],[750,374],[740,380]],
    ...side(sign,.0105,.0179),1.7,edge);
  rivet(rear, sign, 714,354,5.0,.014);
  shape(rear, edge, [[705,374],[709,367],[729,351],[735,351],[737,355],[712,379],[707,381]],
    ...side(sign,.017,.021),1.35);
}

const muzzle = part('MuzzleDevice', [0,y(411),z(1163)]);
turned(muzzle, dark, 411, [[1160,12],[1166,15],[1171,18],[1195,18],[1203,16.5],[1234,16.5],[1241,15]], 32);
turned(muzzle, dark, 411, [[1259,15],[1266,15],[1269,11],[1275,11],[1277,7.5]], 32);
turned(muzzle, recess, 411, [[1240.6,7],[1259.4,7]], 24);
for (const sign of [-1,1]) {
  const bridge = [[-.77,.64],[-.58,.81],[-.38,.925],[-.2,.98],[0,1],[.2,.98],[.38,.925],[.58,.81],[.77,.64]]
    .map(([x, height]) => [x * sign, height * sign]);
  loft(muzzle, dark, [[1240,396,426,.0112],[1242,396,426,.0112],[1258,396,426,.0112],[1260,396,426,.0112]],
    bridge.map(([x, height]) => [x, .5 - height * .5]).concat(
      [...bridge].reverse().map(([x, height]) => [x * .86, .5 - height * .37])).reverse());
}
for (const sign of [-1,1]) {
  shape(muzzle, recess, ellipse(1207,404,2.4,2.4,12), ...side(sign,.011,.0119),.48);
}
turned(muzzle, recess, 411, [[1276,5.5],[1277.1,5.5]], 24);

const opticRail = part('OpticRail');
shape(opticRail, steel, [[376,425],[383,409],[389,366],[403,345],[448,341],[458,348],[445,367],
  [434,392],[431,421],[414,429]], -.044,-.031,2.8,edge);
for (const u of [394, 419]) rivet(opticRail, -1, u, 421, 4.5, .044, true);
shape(opticRail, dark, [[390,356],[396,345],[443,345],[451,351],[443,362],[398,363]], -.042,.009,2.7,edge);
const railFoot = [[-.52,0],[-.96,.22],[-1,.47],[-.57,.78],[-.57,1],
  [.57,1],[.57,.78],[1,.47],[.96,.22],[.52,0]];
loft(opticRail, dark, [[396,340,350,.011],[401,339,351,.013],[624,339,351,.013],[629,340,350,.011]], railFoot);
for (let u = 402; u <= 617; u += 13) {
  loft(opticRail, steel, [[u,332,343,.0113],[u+1,330,343,.014],[u+7,330,343,.014],
    [u+8,332,343,.0113]], railFoot);
}

function accessor(values, bounds) {
  const bytes = Buffer.alloc(values.length * 4);
  const min = [Infinity, Infinity, Infinity], max = [-Infinity, -Infinity, -Infinity];
  values.forEach((value, i) => {
    bytes.writeFloatLE(value, i * 4);
    const axis = i % 3;
    min[axis] = Math.min(min[axis], value);
    max[axis] = Math.max(max[axis], value);
  });
  const bufferView = gltf.bufferViews.push({ buffer: 0, byteOffset: byteLength,
    byteLength: bytes.length, target: 34962 }) - 1;
  byteLength += bytes.length;
  binary.push(bytes);
  return gltf.accessors.push({ bufferView, componentType: 5126, count: values.length / 3,
    type: 'VEC3', ...(bounds ? { min, max } : {}) }) - 1;
}

for (const group of parts) {
  const primitives = Array.from(group.surfaces, ([mat, surface]) => ({
    attributes: { POSITION: accessor(surface.positions, true), NORMAL: accessor(surface.normals, false) },
    material: mat,
  }));
  gltf.nodes[group.index].mesh = gltf.meshes.push({ name: group.name, primitives }) - 1;
}
gltf.buffers.push({ byteLength });
const json = Buffer.from(JSON.stringify(gltf));
const padding = Buffer.alloc((4 - json.length % 4) % 4, 32);
const header = Buffer.alloc(12);
header.write('glTF');
header.writeUInt32LE(2, 4);
header.writeUInt32LE(28 + json.length + padding.length + byteLength, 8);

function chunkHeader(length, tag) {
  const chunk = Buffer.alloc(8);
  chunk.writeUInt32LE(length);
  chunk.write(tag, 4, 4, 'ascii');
  return chunk;
}

writeFileSync(new URL('ak103.glb', import.meta.url), Buffer.concat([
  header, chunkHeader(json.length + padding.length, 'JSON'), json, padding,
  chunkHeader(byteLength, 'BIN\0'), ...binary,
]));
