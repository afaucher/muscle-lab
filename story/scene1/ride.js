// The ride: the map of route.html at eye level. It walks you from stop to stop, creatures come, you shoot. A test of the story and of what
// can be seen, not of the game: creatures are blocks on straight lines, and you can't die. Times and hits are listed at the end.
{
const {scene, cam, R, ctl, view, sun, solids, walls, roofs, doors, signs, mapOnly, pistol, shotgun, man, K, WAYS, V, STOPS, ROUTES, STAIR, FY, LEVEL, WALK, LAP, calm, mins} = MAP;
const PI = Math.PI, EYE = 1.55, LOW = 0.83;      // the game's own heights, standing and behind cover; also its view angle (58), rounds and reload times
const GUNS = [{n: 'Pistol', rounds: 6, load: 1.5, wait: .16, rays: 1, hurt: 1, spread: 0}, {n: 'Shotgun', rounds: 8, load: 3.2, wait: .85, rays: 8, hurt: .6, spread: .035}];
const KIND = {o: {hp: 3, v: 1.3}, p: {hp: 3, v: 1.3}, g: {hp: 3, v: 1.3}, r: {hp: 3, v: 3.4}, t: {hp: 2, v: .7}, 2: {hp: 12, v: 1.1}};   // v: metres a second, guessed
const MOST = [0, 0, 2, 1, 3, 3, 3, 3, 3, 3, 4, 3, 3, 3, 4, 3, 0];      // how many at once, by stop
const PISTOL = 1, STORE = 3, WARD = 4, DESK = 5, MORGUE = 9;      // stops with something special about them
const TILT = {0: -.12, 1: -.03, 10: .04, 12: .06, 13: .2, 14: -.2};      // where you look, up or down, on arrival
const LAMP = [[7, 3.4, 4, 0xffe2b8], [7, 3.4, 4, 0xffe2b8], [24, 2.6, 6, 0xd8e6e0], [17.5, 2.5, 13.4, 0xffc070], [26, 3.6, 22.5, 0xcfe6ff], [14, 3.6, 22.5, 0xcfe6ff], [-2, 3.1, 22.5, 0xfff0c8], [-17, 3.6, 48, 0xffe9c4], [-4, 3.3, 56, 0xe4f2ea],
	[9, 2.5, 43, 0xbfe2ff], [27, 4.5, 60, 0xff8a3c], [30, 4.5, 64, 0xff8a3c], [-27, 7.5, 60, 0xffe9c4], [-26, 8, 54, 0xffe9c4], [-26, 4.5, 56, 0xffe9c4], [-31, 2.9, 39.5, 0xd8f0d0], [-44, 2, 39, 0xffb45a]];

// ---- what is on the screen
const ui = document.createElement('div'); ui.id = 'ride'; ui.hidden = true;
ui.innerHTML = `<div id="hurt"></div><div id="dot"></div><div id="dark"><span></span></div><div id="hint" aria-live="polite"></div><div id="ammo"></div>
<div id="pads"><button id="duckB">Cover</button><button id="loadB">Reload</button><button id="swapB">Change gun</button></div><button id="onward" hidden>Go on</button>
<div class="panel" id="pausedP" hidden><h2>Paused</h2><p>Mouse to look, click to shoot. Hold Space for cover, which also reloads. R reloads, 1 and 2 change guns, E goes on.</p><div class="row"><button id="backB">Carry on</button><button id="skipB">Skip to the next stop</button><button id="mapB">Back to the map</button></div></div>
<div class="panel" id="endP" hidden></div>`;
view.append(ui); const $ = id => document.getElementById(id), dark = $('dark'), hint = $('hint'), onward = $('onward');
const gunLight = new THREE.SpotLight(0xfff1d6, .6, 46, .52, .55, 1), glow = new THREE.HemisphereLight(0xbfd6d0, 0x20302c, .26), lampA = new THREE.PointLight(0xffffff, .6, 27, 1), lampB = lampA.clone(), flash = new THREE.PointLight(0xffc070, 0, 12, 1);
cam.add(gunLight, gunLight.target, flash); gunLight.position.set(.15, -.1, 0); gunLight.target.position.set(0, 0, -5); flash.position.set(.15, -.1, -.8);
const day = scene.children.filter(c => c.isHemisphereLight), arms = [0, 1].map(k => { const g = new THREE.Group(), b = (c, x, y, z, w, h, d) => { const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), new THREE.MeshStandardMaterial({color: c, roughness: .6})); m.position.set(x, y, z); g.add(m); };
	if (k) { b(0x22282a, 0, 0, -.35, .05, .06, .75); b(0x4a2c1c, 0, -.03, .12, .05, .08, .3); b(0x4a2c1c, 0, -.05, -.4, .06, .05, .2); } else { b(0x22282a, 0, 0, -.1, .04, .05, .24); b(0x181c1e, 0, -.08, 0, .04, .13, .06); }
	b(0xd8a684, 0, -.1, .05, .07, .08, .1); b(0x9fc4b0, .02, -.14, .25, .09, .1, .34); g.position.set(.19, -.18, -.5); g.visible = false; cam.add(g); return g; });
const gown = new THREE.Group();      // you, lying on the table
for (const [c, x, y, z, w, h, d] of [[0xa9c4b4, 3.2, .98, 3.3, .46, .2, .9], [0xd8a684, 3.2, 1.06, 3.72, .3, .08, .34], [0xa9c4b4, 3.08, .96, 2.6, .17, .16, .8], [0xa9c4b4, 3.32, .96, 2.6, .17, .16, .8], [0xd8a684, 3.08, 1.03, 2.16, .1, .24, .1], [0xd8a684, 3.32, 1.03, 2.16, .1, .24, .1], [0x2a1616, 3.18, 1.105, 3.72, .015, .01, .3]]) { const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), new THREE.MeshStandardMaterial({color: c})); m.position.set(x, y, z); gown.add(m); }
const beat = new THREE.Mesh(new THREE.SphereGeometry(.03, 12, 8), new THREE.MeshBasicMaterial({color: 0xffa51f})); beat.position.set(3.28, 1.1, 3.72); gown.add(beat); gown.position.set(1.8, 0, 1.6); gown.visible = false; LEVEL[0].add(gown);

// ---- sound: made on the spot
let ac = null, hiss = null;
function noise(secs, freq, vol, pan = 0, kind = 'lowpass') { if (!ac) return; const s = ac.createBufferSource(), f = ac.createBiquadFilter(), g = ac.createGain(), p = ac.createStereoPanner(), t = ac.currentTime; s.buffer = hiss; f.type = kind; f.frequency.value = freq; g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(.001, t + secs); p.pan.value = pan; s.connect(f).connect(g).connect(p).connect(ac.destination); s.start(t, Math.random() * .5, secs); }
function tone(f0, f1, secs, vol, pan = 0, kind = 'square') { if (!ac) return; const o = ac.createOscillator(), g = ac.createGain(), p = ac.createStereoPanner(), t = ac.currentTime; o.type = kind; o.frequency.setValueAtTime(f0, t); o.frequency.exponentialRampToValueAtTime(f1, t + secs); g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(.001, t + secs); p.pan.value = pan; o.connect(g).connect(p).connect(ac.destination); o.start(t); o.stop(t + secs); }
const panTo = (x, z) => Math.max(-1, Math.min(1, Math.sin(S.yaw - bearing(x, z)) * .9));

// ---- the way: every point in order, with the stops put in where you pass them
const WAY = []; ROUTES.forEach(({f, p: r, stops, lift}) => {
	const pts = r.map(([x, z]) => ({x, z, y: FY[f]}));
	STOPS.forEach((s, i) => { if (i < stops[0] || i > stops[1]) return; let best = [1e9];
		for (let k = 1; k < pts.length; k++) { const a = pts[k - 1], b = pts[k], dx = b.x - a.x, dz = b.z - a.z, u = Math.max(0, Math.min(1, ((s.at[0] - a.x) * dx + (s.at[1] - a.z) * dz) / (dx * dx + dz * dz))), d = Math.hypot(a.x + dx * u - s.at[0], a.z + dz * u - s.at[1]); if (d < best[0] - .02) best = [d, k, u]; }
		const [, k, u] = best; if (u < .02 && pts[k - 1].stop === undefined) pts[k - 1].stop = i; else if (u > .98 && pts[k].stop === undefined) pts[k].stop = i; else pts.splice(k, 0, {x: s.at[0], z: s.at[1], y: FY[f], stop: i}); });
	if (lift) pts[0].lift = true; WAY.push(...pts); });

const fresh = () => ({on: false, paused: false, t: 0, phase: 'go', k: 0, x: 0, y: 0, z: 0, yaw: 0, pitch: 0, since: 9, pace: 0, step: 0, stop: -1, at: 0, due: [], foes: [], next: 0, clearAt: 0, gun: -1, owned: [false, false], left: [6, 8], load: 0, wait: 0, duck: false, tuck: 0, hurt: 0, kick: 0, black: 0, tick: 0, log: [], start: 0, lie: 0, placed: -1});
let S = fresh(), locked = false, drag = null;
const gone = F => F.o.parent && F.o.parent.remove(F.o);
const bearing = (x, z) => Math.atan2(-(x - S.x), -(z - S.z)), turn = (a, b) => Math.atan2(Math.sin(b - a), Math.cos(b - a));
const say = t => { if (hint.textContent !== t) hint.textContent = t; };
const onStair = (x, z) => x > -28.6 && x < -23.4 && z < STAIR[0][1] && z > STAIR[1][1], stairUp = z => (STAIR[0][1] - z) / (STAIR[0][1] - STAIR[1][1]) * (FY[3] - FY[2]);
function footing(F, p) {      // how high the floor is under a creature, measured from its own level; on the stairs it changes level half way
	if (F.pit) return p.x > 29 ? -2.4 : p.x > 26 ? -(p.x - 26) * .8 : 0;
	if (!onStair(p.x, p.z) || (F.lev !== 2 && F.lev !== 3)) return 0;
	const up = stairUp(p.z), lev = up > (FY[3] - FY[2]) / 2 ? 3 : 2; if (lev !== F.lev) { F.lev = lev; LEVEL[lev].add(F.o); } return lev === 3 ? up - (FY[3] - FY[2]) : up;
}
const shade = man('o', 11.2, 2.5, 11.2, 9, LEVEL[0]); shade.position.y = 3.05; shade.visible = false; shade.traverse(m => { if (m.isMesh) m.material = new THREE.MeshBasicMaterial({color: 0x0b1010}); });      // somebody behind the glass

function inside(on) {      // from dolls' house to real rooms, and back
	document.body.classList.toggle('riding', on); ui.hidden = !on; ctl.enabled = !on; sun.visible = !on; for (const h of day) h.visible = !on;
	for (const w of walls) { w.m.scale.y = on ? w.to / w.h : 1; w.m.position.y = (on ? w.to : w.h) / 2; }
	for (const m of roofs) m.visible = on; for (const m of signs) if (!m.userData.fixed) m.position.y = on ? 3.1 : 1.55; for (const m of mapOnly) m.visible = !on; for (const q of STOPS) if (q.cut) q.cut.visible = false;
	for (const s of STOPS) for (const g of [s.g, s.g2, s.you]) if (g) g.visible = !on;
	scene.background.set(on ? 0x050807 : 0x1d3733); scene.fog = on ? new THREE.Fog(0x050807, 14, 62) : null; cam.fov = on ? 58 : 28; cam.near = on ? .04 : 1; cam.updateProjectionMatrix();
	if (on) { scene.add(cam, glow, lampA, lampB); } else { scene.remove(cam, glow, lampA, lampB); pistol.visible = shotgun.visible = true; gown.visible = shade.visible = false; }
}
function begin(from = 0) {
	for (const F of S.foes) gone(F);
	S = fresh(); S.on = true; S.start = from; for (const g of arms) g.visible = false; $('endP').hidden = $('pausedP').hidden = true; inside(true); MAP.size();
	if (!ac) try { ac = new (window.AudioContext || window.webkitAudioContext)(); hiss = ac.createBuffer(1, ac.sampleRate * 2, ac.sampleRate); const d = hiss.getChannelData(0); for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1; } catch (e) { ac = null; }
	S.k = WAY.findIndex(p => p.stop === from); const p = WAY[S.k]; S.x = p.x; S.y = p.y; S.z = p.z;
	if (from > 1) take(0); if (from > DESK) take(1); pistol.visible = from <= PISTOL; shotgun.visible = from <= DESK; shade.visible = from <= PISTOL; shade.position.z = 2.5; for (const d of doors) d.open = 0;
	const s = STOPS[from]; S.yaw = bearing(...s.look); arrive(from); S.black = 1; if (entry().seen === null && S.foes.length) entry().seen = S.t; MAP.ride = step; grab();
}
function leave() { for (const F of S.foes) gone(F); S = fresh(); MAP.ride = null; if (document.exitPointerLock) document.exitPointerLock(); inside(false); MAP.size(); MAP.pick(MAP.now()); cam.position.set(-15, 90, 135); }
function grab() { try { const q = R.domElement.requestPointerLock && R.domElement.requestPointerLock(); if (q && q.catch) q.catch(() => {}); } catch (e) {} }      // where the mouse can't be held, drag to look and click to shoot
function pause(on) { if (!S.on || S.phase === 'end') return; S.paused = on; $('pausedP').hidden = !on; if (on) { if (document.exitPointerLock) document.exitPointerLock(); } else grab(); }

// ---- stops
function arrive(i) {
	const s = STOPS[i]; S.phase = 'stop'; S.stop = i; S.at = S.t; S.next = S.t + 1.1; S.clearAt = 0; S.pace = 0; S.due = s.foes.map((f, n) => [f, n]).filter(([f]) => !(f[4] && f[4].busy)); people(i); S.foes.filter(F => F.busy && F.home === i).forEach((F, n) => { F.notice = S.t + (i === WARD ? 9 : 2.2) + n * 1.4; }); if (i === DESK && !S.owned[1]) S.next += 1.6;
	S.log.push({n: s.n, i, secs: 0, kills: 0, shots: 0, hits: 0, first: null, seen: null, hurt: 0});
	if (S.foes.some(F => F.busy && F.home === i)) entry().seen = S.t; lampB.position.copy(lampA.position); lampB.color.copy(lampA.color); const [x, y, z, c] = LAMP[i]; lampA.position.set(x, FY[s.f] + y, z); lampA.color.set(c);
	if (i === 0) { gown.visible = true; S.lie = 1; }
	if (i === 1) noise(.5, 5200, .25, .8, 'highpass');
}
function people(i) {      // whoever is in the room before you get there, put in place while its door is still shut
	if (S.placed >= i || !STOPS[i]) return; S.placed = i; STOPS[i].foes.forEach((f, n) => { if (f[4] && f[4].busy) spawn([f, n], i); });
}
const entry = () => S.log[S.log.length - 1];
function goOn() { if (S.phase !== 'stop' || onward.hidden) return; depart(); }
function depart() {
	const e = entry(); e.secs = S.t - S.at; onward.hidden = true; say(''); S.phase = 'go'; for (const F of S.foes) if (F.idle && !F.busy) F.keep = true;
	const n = STOPS.length - 1; people(S.stop + 1); if (S.stop < n) { const [x, y, z, c] = LAMP[S.stop + 1]; lampB.position.set(x, FY[STOPS[S.stop + 1].f] + y, z); lampB.color.set(c); }
}
function spawn([f, n], i = S.stop) {
	const [k, [x, z], to, lev = STOPS[i].f, how = {}] = f, o = new THREE.Group(), g = man(k, 0, 0, 0, 1, o);
	const F = {k, o, g, lev, hp: KIND[k].hp, v: KIND[k].v * (.85 + .3 * ((n * 7) % 5) / 4), legs: 0, way: to ? [to, ...(how.via || [])] : [], t: 0, hold: how.cue ? 2 : .9, dead: 0, shot: 1.2, claw: 0, idle: i === STORE || !!how.busy, busy: how.busy, home: i, heads: [], limbs: [], pit: how.pit, fall: 0};
	o.position.set(x, how.drop ? 4.3 : how.table ? .9 : how.pit ? -2.4 : 0, z); F.air = how.drop || how.table; LEVEL[lev].add(o);
	g.traverse(m => { if (m.isMesh) { m.userData.F = F; if (m.userData.part === 'head') F.heads.push(m); if (m.userData.part === 'leg') F.limbs.push(m); } });
	const face = how.turn || (how.busy === 'feed' ? [x, z - 1] : how.busy ? [x - (STOPS[i].at[0] - x), z - (STOPS[i].at[1] - z)] : to) || [x, z + 1]; if (how.busy) F.hold = 0; o.rotation.y = Math.atan2(face[0] - x, face[1] - z); S.foes.push(F);
	if (how.cue) { tone(70, 130, 1.6, .3, panTo(x, z), 'sawtooth'); noise(1.4, 2200, .3, panTo(x, z)); }      // behind you: you hear it before it comes
	if (how.busy) return F; const pan = panTo(x, z); i === MORGUE && k !== 't' ? tone(900, 1700, .8, .06, pan, 'sawtooth') : how.drop ? noise(.9, 260, .7, pan) : tone(95, 55, .7, .16, pan, 'sawtooth'); const e = entry(); if (e.seen === null) e.seen = S.t + F.hold;
}
function kill(F) { F.dead = S.t; entry().kills++; noise(.25, 500, .5, panTo(F.o.position.x, F.o.position.z)); }
function crawl(F) { F.k = 't'; F.v = .7; F.g.rotation.order = 'YXZ'; F.g.rotation.x = PI / 2 - .25; F.g.position.set(0, -.2, -.97); }
function struck(F) {      // the red comes from the side the blow came from, so you know where to look
	const a = turn(S.yaw, bearing(F.o.position.x, F.o.position.z)), x = Math.abs(a) < .45 ? 0 : a > 0 ? 170 : -170, y = F.k === 't' ? -170 : 0; $('hurt').style.boxShadow = x || y ? `inset ${x}px ${y}px 130px -20px #e0140a` : 'inset 0 0 140px 50px #c4120a'; S.hurt = 1; entry().hurt++; tone(120, 50, .25, .3, 0, 'triangle'); }

// ---- shooting
function take(k) { S.owned[k] = true; S.gun = k; arms.forEach((g, i) => g.visible = i === k); (k ? shotgun : pistol).visible = false; S.load = 0; noise(.12, 2500, .3, 0, 'bandpass'); }
const ray = new THREE.Raycaster(), P2 = new THREE.Vector2(), tmp = V(0, 0, 0);
function aimed(m, u, w) { m.getWorldPosition(tmp); const far = tmp.distanceTo(cam.position); ray.setFromCamera(P2.set(u, w), cam); return m.visible && far < 6 && ray.ray.distanceToPoint(tmp) < .3; }
function reload() { if (S.gun < 0 || S.load > 0 || S.left[S.gun] >= GUNS[S.gun].rounds) return; S.load = GUNS[S.gun].load; noise(.1, 1800, .25, 0, 'bandpass'); }
function fire(u = 0, w = 0) {
	if (!S.on || S.paused || S.phase === 'end' || S.phase === 'lift') return; cam.updateMatrixWorld();
	if (!S.owned[0] && S.stop === PISTOL && aimed(pistol, u, w)) return take(0);
	if (!S.owned[1] && S.stop === DESK && aimed(shotgun, u, w)) return take(1);
	if (S.gun < 0 || S.load > 0 || S.wait > 0 || S.tuck > .35) return;
	if (S.left[S.gun] <= 0) { noise(.05, 3000, .2, 0, 'bandpass'); return reload(); }
	const G = GUNS[S.gun], e = entry(); S.left[S.gun]--; S.wait = G.wait; S.kick = 1; flash.intensity = 2.2; noise(S.gun ? .5 : .3, S.gun ? 900 : 1500, .8); tone(160, 40, .15, .4, 0, 'triangle'); e.shots++; if (e.first === null && e.seen !== null) e.first = S.t - e.seen;
	const live = []; for (const F of S.foes) if (!F.dead) F.g.traverse(m => { if (m.isMesh && m.visible && m.userData.part) live.push(m); });
	const hard = solids.filter(m => m.visible); let any = false;
	for (let n = 0; n < G.rays; n++) {
		const a = n * 2.4, q = G.spread * Math.sqrt(n / G.rays); ray.setFromCamera(P2.set(u + Math.cos(a) * q / cam.aspect * 2, w + Math.sin(a) * q * 2), cam);
		const h = ray.intersectObjects(live, false)[0], b = ray.intersectObjects(hard, false)[0]; if (b && (!h || b.distance < h.distance)) { puff(b.point, 0xb9b5a6); continue; } if (!h) continue;
		const F = h.object.userData.F, part = h.object.userData.part; puff(h.point, 0xa01008); any = true; if (F.dead) continue;
		if (part === 'head') { h.object.visible = false; F.hp -= 3; if (F.heads.every(m => !m.visible)) kill(F); }
		else { F.hp -= part === 'body' ? G.hurt : G.hurt * .5; if (part === 'leg' && (F.legs += G.hurt) >= 2 && F.k !== 't' && F.k !== '2' && F.k !== 'g') crawl(F); if (F.hp <= 0 && !(F.k === '2')) kill(F); else if (F.hp <= 0) kill(F); }
		F.idle = false;
	}
	if (any) e.hits++; for (const F of S.foes) if (F.busy && F.idle && F.home === S.stop) F.notice = Math.min(F.notice, S.t + .5);      // the noise turns them round
}
const puffs = [], ballG = new THREE.SphereGeometry(.05, 8, 6);
function puff(at, c) { const m = new THREE.Mesh(ballG, new THREE.MeshBasicMaterial({color: c, transparent: true})); m.position.copy(at); scene.add(m); puffs.push({m, t: 0}); }

// ---- every frame
function step(dt) {
	if (S.paused) return; if (!S.on) return; S.t += dt; S.since += dt; S.wait -= dt; S.kick = Math.max(0, S.kick - dt * 6); S.hurt = Math.max(0, S.hurt - dt * 1.8); flash.intensity = Math.max(0, flash.intensity - dt * 26);
	if (S.load > 0 && (S.load -= dt) <= 0) { S.load = 0; S.left[S.gun] = GUNS[S.gun].rounds; noise(.08, 2600, .3, 0, 'bandpass'); }
	if ((S.tick -= dt) < 0) { S.tick = S.hurt > 0 ? .5 : .95; tone(1900, 1500, .03, S.stop < 2 ? .07 : .025); beat.scale.setScalar(1.6); } beat.scale.multiplyScalar(1 - dt * 3);
	const was = S.tuck, can = S.duck && S.phase === 'stop' && S.stop > 1; S.tuck = Math.max(0, Math.min(1, S.tuck + (can ? dt / .32 : -dt / .42))); if (was < 1 && S.tuck >= 1) reload();
	if (S.phase === 'go') walk(dt); else if (S.phase === 'stop') hold(dt); else if (S.phase === 'lift') ride_lift(dt);
	S.black = S.phase === 'lift' || S.phase === 'end' ? S.black : Math.max(0, S.black - dt * .9); dark.style.opacity = S.black; if (S.black < .05) dark.firstChild.textContent = '';
	for (const F of S.foes) move(F, dt); S.foes = S.foes.filter(F => { if (F.dead && S.t - F.dead > 14) { gone(F); return false; } return true; }); apart();
	for (const d of doors) { const x = d.x, z = d.z, near = (px, pz, r) => Math.hypot(px - x, pz - z) < r, want = (!d.foe && Math.abs(S.y - FY[d.lev]) < 2 && near(S.x, S.z, 3)) || S.foes.some(F => !F.dead && !F.idle && F.hold <= 0 && F.lev === d.lev && near(F.o.position.x, F.o.position.z, d.squeal ? 1.1 : 2.1)); const o = d.open; d.open = Math.max(0, Math.min(1, d.open + (want ? dt * 3 : -dt * 1.5))); if (o === 0 && d.open > 0) noise(.35, d.soft ? 1800 : 420, d.soft ? .2 : .35, panTo(x, z)); d.m.visible = d.open < .98; d.m.position[d.alongX ? 'x' : 'z'] = d.c + d.open * d.w * .98 + (S.phase === 'go' && S.stop === WARD && x === 29.4 && near(S.x, S.z, 3.2) ? Math.sin(S.t * 9) * .07 : S.foes.some(F => F.hold > 0 && F.lev === d.lev && near(F.o.position.x, F.o.position.z, 2.1)) ? Math.sin(S.t * 50) * .025 : 0); }      // it rattles just before it opens
	if (shade.visible && (S.stop > PISTOL || S.stop === PISTOL && S.phase === 'go')) { shade.position.z += dt * 1.1; if (shade.position.z > 11.6) shade.visible = false; }
	for (let i = puffs.length; i--;) { const p = puffs[i]; p.t += dt * 3; p.m.scale.setScalar(1 + p.t * 2.5); p.m.material.opacity = 1 - p.t; if (p.t >= 1) { scene.remove(p.m); p.m.material.dispose(); puffs.splice(i, 1); } }
	look();
}
function look() {
	const bob = calm ? 0 : Math.sin(S.step * PI) * .025 * Math.min(1, S.pace / 2), up = EYE + (LOW - EYE) * (S.tuck * S.tuck * (3 - 2 * S.tuck));
	cam.position.set(S.x, S.y + up + bob, S.z); if (S.lie > 0) { const q = S.lie * S.lie * (3 - 2 * S.lie); cam.position.y += (1.42 - EYE) * q; cam.position.z += .72 * q; } cam.rotation.set(S.pitch, S.yaw, 0, 'YXZ');
	const g = arms[S.gun]; if (g) { g.position.set(.19, -.18 - S.tuck * .2 - (S.load > 0 ? .1 : 0), -.5 + S.kick * .07); g.rotation.x = S.kick * .18 - (S.load > 0 ? .6 : 0); }
	$('hurt').style.opacity = S.hurt; $('dot').hidden = S.tuck > .35 || S.gun < 0 && S.stop < 1 || S.phase === 'end'; $('pads').hidden = S.gun < 0; $('swapB').hidden = !S.owned[1]; $('ammo').textContent = S.gun < 0 ? '' : S.load > 0 ? 'Loading' : `${GUNS[S.gun].n} ${S.left[S.gun]}`;
}
function face(x, z, pitch, dt, quick) { if (S.since < .35) return; S.yaw += turn(S.yaw, bearing(x, z)) * (1 - Math.exp(-dt * quick)); S.pitch += (pitch - S.pitch) * (1 - Math.exp(-dt * quick)); }
function walk(dt) {
	if (S.lie > 0) { S.lie = Math.max(0, S.lie - dt * .7); if (S.lie < .4) gown.visible = false; if (S.lie > .15) return; }
	const n = WAY[S.k + 1]; if (!n) return finish(); if (n.lift) { S.phase = 'lift'; S.up = n.y > S.y; S.at = S.t; S.black = 0; S.pace = 0; tone(60, 48, 3, .2, 0, 'sawtooth'); noise(3, 200, .25); return; }
	const d = Math.hypot(n.x - S.x, n.z - S.z), dy = n.y - S.y, l = Math.hypot(d, dy); S.pace += ((n.stop !== undefined ? Math.max(.5, Math.min(WALK, l * 2.6)) : WALK) - S.pace) * (1 - Math.exp(-dt * 7)); const go = Math.min(l, S.pace * dt), s0 = Math.floor(S.step);
	if (l > .001) { S.x += (n.x - S.x) * go / l; S.y += dy * go / l; S.z += (n.z - S.z) * go / l; } S.step += go / .75; if (Math.floor(S.step) !== s0) noise(.07, 350, .22, S.step % 2 < 1 ? -.2 : .2);
	const m = WAY[S.k + 2], a = d < 1 && m && !m.lift && n.stop === undefined ? m : n; if (n.stop !== undefined && d < 1.6) face(...STOPS[n.stop].look, 0, dt, 3.2); else if (d > .15) face(a.x, a.z, dy > .3 ? .18 : dy < -.3 ? -.32 : -.03, dt, 3.2);
	if (l - go < .03) { S.k++; if (n.stop !== undefined) arrive(n.stop); }
}
function ride_lift() {
	const q = S.t - S.at; S.black = Math.min(1, q / .6, Math.max(0, (3.6 - q) / .6)); dark.firstChild.textContent = q > .6 && q < 3 ? S.up ? 'Up.' : 'You press Ground.' : '';
	if (q > 2.9 && WAY[S.k + 1].lift) { const n = WAY[++S.k], m = WAY[S.k + 1]; S.x = n.x; S.y = n.y; S.z = n.z; S.yaw = bearing(m.x, m.z); S.pitch = 0; n.was = true; S.phase = 'go'; S.black = 1; noise(.4, 420, .35); }
}
function hold(dt) {
	const i = S.stop, s = STOPS[i], q = S.t - S.at; const shelf = i === DESK && !S.owned[1];
	if (shelf && q < 1.5) face(shotgun.position.x, shotgun.position.z, -.06, dt, 5); else if (i === PISTOL && !S.owned[0] && q > 6.5 && q < 9) face(pistol.position.x + .2, pistol.position.z, -.55, dt, 3); else if (q < (i === DESK ? 3 : 1.6)) face(...s.look, TILT[i] === undefined ? -.02 : TILT[i], dt, 4);
	const live = S.foes.filter(F => !F.dead && !F.keep && (F.busy || !F.idle)), idle = S.foes.some(F => F.idle && !F.keep && !F.dead);
	if (i === WARD && S.foes.some(F => F.busy && F.idle && !F.dead && F.home === i)) S.next = S.t + .8;      // nobody stirs until the ones feeding do
	const how = S.due.length && S.due[0][0][4] || {}, may = how.after === undefined || live.length <= how.after; if (!may) S.held = null; else if (S.held === null || S.held === undefined) S.held = S.t;      // some wait until few are left, and then a little longer
	if (S.due.length && S.t > S.next && live.length < MOST[i] && may && (!how.late || S.t - S.held > how.late)) { spawn(S.due.shift()); S.held = null; S.next = S.t + (i === STORE ? .1 : 1.3); }
	let ready = false, t = '';
	if (!s.foes.length) ready = q > 3 && (i !== PISTOL || S.owned[0]); else if (i === STORE) ready = q > 4 && !live.length;
	else if (!S.due.length && !live.length && S.foes.every(F => F.dead || F.keep)) { if (!S.clearAt) S.clearAt = S.t; if (i === DESK && !S.owned[1]) t = 'The shotgun is on the counter behind you: click it'; else if (S.t - S.clearAt > 1.3) return depart(); }
	if (i === PISTOL && !S.owned[0] && q > 7) t = 'Click the pistol by the guard to take it'; if (i === STORE && idle) t = '';
	if (i === DESK && !S.owned[1] && q < 9) t = 'There is a shotgun on the counter behind you: click it';
	if (S.gun >= 0 && S.left[S.gun] === 0 && !S.load) t = 'Empty: R, or hold Space'; say(t); onward.hidden = !ready; onward.textContent = i === STOPS.length - 1 ? 'Leave by the fire door (E)' : 'Go on (E)';
}
function move(F, dt) {
	const o = F.o, p = o.position; F.t += dt;
	if (F.dead) { const q = Math.min(1, (S.t - F.dead) / .5); if (F.k !== 't') { F.g.rotation.x = -PI / 2 * q * q; F.g.position.y = .15 * q; } return; }
	if (F.hold > 0 && !F.idle) { F.hold -= dt; return; }
	if (F.air) { F.fall += 9.8 * dt; p.y -= F.fall * dt; if (p.y > 0) return; p.y = 0; F.air = 0; noise(.3, 300, .7, panTo(p.x, p.z)); }
	if (F.idle && F.notice && S.t > F.notice) { F.idle = false; F.g.rotation.x = 0; tone(120, 60, .6, .2, panTo(p.x, p.z), 'sawtooth'); }
	if (F.idle) { if (F.busy === 'feed') F.g.rotation.x = .5 + Math.sin(F.t * 6) * .07; else F.g.rotation.z = Math.sin(F.t * (F.busy ? 1.3 : 7)) * .04; if (F.busy === 'walk') { o.rotation.y += dt * .5; p.x += Math.sin(o.rotation.y) * dt * .5; p.z += Math.cos(o.rotation.y) * dt * .5; } return; }
	const dx = S.x - p.x, dz = S.z - p.z, far = Math.hypot(dx, dz, FY[F.lev] - S.y);
	if (F.k === 'g' && !F.way.length) { o.rotation.y = Math.atan2(dx, dz); const due = F.shot; F.shot -= dt; if (due > .6 && F.shot <= .6) { tone(700, 1100, .12, .12, panTo(p.x, p.z)); puff(V(p.x + Math.sin(o.rotation.y) * .8, FY[F.lev] + 1.28, p.z + Math.cos(o.rotation.y) * .8), 0xfff2b0); } if (F.shot < 0) { F.shot = 2.6; const a = V(p.x, FY[F.lev] + 1.3, p.z), d = cam.position.clone().sub(a), l = d.length(); ray.set(a, d.normalize()); ray.far = l - .1; const shut = S.tuck > .5 || ray.intersectObjects(solids.filter(m => m.visible), false).length; ray.far = Infinity; puff(a.addScaledVector(d, .7), 0xffd070); noise(.3, 1300, .5, panTo(p.x, p.z)); if (!shut && S.phase === 'stop') struck(F); } return; }
	const w = F.way[0], tx = w ? w[0] : S.x, tz = w ? w[1] : S.z, ax = tx - p.x, az = tz - p.z, l = Math.hypot(ax, az);
	const gap = Math.hypot(dx, dz), stopAt = F.k === 't' ? (gap < 3 && clear(F) ? 3 : 1) : 1.4;      // a crawler stops where you can see it, not behind your cover
	if (!w && gap < stopAt && Math.abs(p.y + LEVEL[F.lev].position.y - S.y) < 1.2) { o.rotation.y = Math.atan2(dx, dz); F.g.rotation.z = Math.sin(F.t * 9) * .1; if ((F.claw += dt) > 1.1) { F.claw = 0; struck(F); } return; }
	if (w && l < .25) { F.way.shift(); return; }
	o.rotation.y += turn(o.rotation.y, Math.atan2(ax, az)) * Math.min(1, dt * 5); const go = Math.min(l, F.v * (F.legs >= 1 && F.k !== 't' ? .55 : 1) * dt); if (l > .01) { p.x += ax / l * go; p.z += az / l * go; }
	p.y = footing(F, p);
	F.g.rotation.z = Math.sin(F.t * F.v * 5) * .07; F.limbs.forEach((m, n) => { m.rotation.x = Math.sin(F.t * F.v * 5 + n * PI) * .4; });
}
function clear(F) { const a = V(S.x, S.y + EYE, S.z), d = V(F.o.position.x, FY[F.lev] + .25, F.o.position.z).sub(a), l = d.length(); ray.set(a, d.normalize()); ray.far = l - .15; const hit = ray.intersectObjects(solids.filter(m => m.visible), false).length; ray.far = Infinity; return !hit; }
function apart() { const a = S.foes.filter(F => !F.dead && !F.idle && F.k !== 'g'); for (let i = 0; i < a.length; i++) for (let j = i + 1; j < a.length; j++) { if (a[i].lev !== a[j].lev) continue; const p = a[i].o.position, q = a[j].o.position, dx = q.x - p.x, dz = q.z - p.z, l = Math.hypot(dx, dz) || .01; if (l < .6) { const k = (.6 - l) / 2 / l; p.x -= dx * k; p.z -= dz * k; q.x += dx * k; q.z += dz * k; } } }

function finish() {
	S.phase = 'end'; S.black = .75; if (document.exitPointerLock) document.exitPointerLock(); say(''); onward.hidden = true;
	const sum = k => S.log.reduce((n, e) => n + e[k], 0), all = S.start === 0, sec = x => x === null ? '' : x.toFixed(1) + ' s', box = $('endP');
	box.innerHTML = `<h2>${mins(S.t)}</h2><p>${all ? `A lap of the four halls takes you about ${mins(LAP.secs)}. ` : `From stop ${S.start + 1}. `}${sum('kills')} put down, ${sum('shots')} shots, ${sum('shots') ? Math.round(100 * sum('hits') / sum('shots')) : 0}% hit, hit ${sum('hurt')} times.</p>
<table><tr><th>Stop</th><th>Time</th><th>First shot after</th><th>Shots</th><th>Hit you</th></tr>${S.log.map(e => `<tr><td>${e.i + 1}. ${e.n}</td><td>${Math.round(e.secs)} s</td><td>${sec(e.first)}</td><td>${e.shots || ''}</td><td>${e.hurt || ''}</td></tr>`).join('')}</table>
<p>Ask whoever rode it: What happened to you? What do you need? Where did you think you should shoot?</p><div class="row"><button id="againB">Ride again</button><button id="homeB">Back to the map</button></div>`;
	box.hidden = false; $('againB').onclick = () => begin(0); $('homeB').onclick = leave;
}

// ---- hands
const turnBy = (dx, dy, k) => { S.yaw -= dx * k; S.pitch = Math.max(-1.45, Math.min(1.45, S.pitch - dy * k)); S.since = 0; }, at = e => { const b = R.domElement.getBoundingClientRect(); return [(e.clientX - b.left) / b.width * 2 - 1, 1 - (e.clientY - b.top) / b.height * 2]; }, el = R.domElement;
document.addEventListener('mousemove', e => { if (S.on && locked && !S.paused) turnBy(e.movementX, e.movementY, .0021); });
document.addEventListener('pointerlockchange', () => { const had = locked; locked = document.pointerLockElement === el; if (had && !locked && S.on && !S.paused && S.phase !== 'end') pause(true); });
el.addEventListener('pointerdown', e => { if (!S.on || S.paused) return; if (locked) return e.button === 0 && fire(); drag = {x: e.clientX, y: e.clientY, far: 0}; });
el.addEventListener('pointermove', e => { if (!S.on || locked || !drag) return; const dx = e.clientX - drag.x, dy = e.clientY - drag.y; drag.far += Math.abs(dx) + Math.abs(dy); drag.x = e.clientX; drag.y = e.clientY; if (drag.far > 6) turnBy(-dx, -dy, .004); });
addEventListener('pointerup', e => { if (S.on && drag && drag.far <= 6 && e.target === el) fire(...at(e)); drag = null; });
const swap = k => { if (S.owned[k] && S.gun !== k) { S.gun = k; S.load = 0; arms.forEach((g, i) => g.visible = i === k); } };
addEventListener('keydown', e => { if (!S.on) return; const k = e.key.toLowerCase(); if (k === 'escape') { pause(!S.paused); return; } if (S.paused || S.phase === 'end') return; if (k === ' ') { S.duck = true; e.preventDefault(); } else if (k === 'r') reload(); else if (k === 'e' || k === 'enter') { e.preventDefault(); goOn(); } else if (k === '1' || k === '2') swap(k - 1); });
addEventListener('keyup', e => { if (e.key === ' ') S.duck = false; }); addEventListener('blur', () => { S.duck = false; });
const d = $('duckB'); d.onpointerdown = () => { S.duck = true; }; d.onpointerup = d.onpointerleave = d.onpointercancel = () => { S.duck = false; };
$('loadB').onclick = reload; $('swapB').onclick = () => swap(1 - S.gun); onward.onclick = goOn; $('backB').onclick = () => pause(false); $('mapB').onclick = leave;
$('skipB').onclick = () => { const n = S.phase === 'stop' ? S.stop + 1 : Math.min(STOPS.length - 1, S.stop + 1); if (n >= STOPS.length) return leave(); const log = S.log, start = S.start, t = S.t; begin(n); S.log = log.concat(S.log); S.start = start || 1; S.t += t; S.at = S.t; S.next = S.t + 1.1; };
$('go3d').onclick = () => begin(Math.max(0, MAP.now()));
// ---- ways in: with one door open at a time, how much of the space behind it can be seen from where people stand
{
	inside(true); for (const d of doors) d.m.position[d.alongX ? 'x' : 'z'] = d.c; scene.updateMatrixWorld(true);
	const walls3 = solids.filter(m => m.visible).map(m => ({m, b: new THREE.Box3().setFromObject(m)}));
	const blocked = (a, c, list) => list.some(({b}) => { let t0 = .001, t1 = .999; for (const k of ['x', 'y', 'z']) { const d = c[k] - a[k]; if (Math.abs(d) < 1e-9) { if (a[k] < b.min[k] || a[k] > b.max[k]) return false; continue; } let u = (b.min[k] - a[k]) / d, v = (b.max[k] - a[k]) / d; if (u > v) [u, v] = [v, u]; t0 = Math.max(t0, u); t1 = Math.min(t1, v); if (t0 > t1) return false; } return true; });
	const tint = [0x4fd08a, 0xffb02e, 0xff4a36].map(c => new THREE.MeshBasicMaterial({color: c, transparent: true, opacity: .8, depthWrite: false}));
	const stand = (s, off) => { const a = Math.atan2(s.look[1] - s.at[1], s.look[0] - s.at[0]), [x1, z1, x2, z2] = s.room, c = (v, l, h) => Math.max(l + .4, Math.min(h - .4, v)); return off.map(q => V(c(s.at[0] - Math.sin(a) * q, x1, x2), FY[s.f] + EYE, c(s.at[1] + Math.cos(a) * q, z1, z2))); };
	const ALONE = [-1.35, -.7, 0, .7, 1.35], FOUR = [-3.6, -2.25, -.75, .75, 2.25, 3.6];      // four people 1.5 m apart, each free to step 1.35 m aside
	for (const w of WAYS) {
		const door = doors.find(d => d.lev === w.f && Math.hypot(d.x - w.at[0], d.z - w.at[1]) < .5), list = walls3.filter(q => !door || q.m !== door.m), [x1, z1, x2, z2] = w.back, N = Math.max(3, Math.round((x2 - x1) / .4)), M = Math.max(3, Math.round((z2 - z1) / .4)), dx = (x2 - x1) / N, dz = (z2 - z1) / M; w.seen = [];
		for (const i of w.by) {
			const s = STOPS[i], one = stand(s, ALONE), four = stand(s, FOUR).concat(one), g = s.cut || (s.cut = new THREE.Group()); if (!g.parent) { scene.add(g); g.visible = false; mapOnly.push(g); s.list = []; }
			let a = 0, b = 0, deep = 0, n = 0; for (let j = 0; j < N; j++) for (let k = 0; k < M; k++) {
				const x = x1 + (j + .5) * dx, z = z1 + (k + .5) * dz, at = V(x, FY[w.f] + (w.y === undefined ? 1.3 : w.y), z); if (w.y === undefined && walls3.some(({b, m}) => m !== (door && door.m) && b.min.x < x && b.max.x > x && b.min.z < z && b.max.z > z && b.min.y < at.y && b.max.y > at.y)) continue; n++;
				const p = one.some(e => !blocked(e, at, list)), q = p || four.some(e => !blocked(e, at, list)); if (p) a++; if (q) { b++; deep = Math.max(deep, door && !door.alongX || !door && x2 - x1 > z2 - z1 ? Math.abs(x - w.at[0]) : Math.abs(z - w.at[1])); }
				const t = new THREE.Mesh(new THREE.PlaneGeometry(dx * .94, dz * .94), tint[p ? 2 : q ? 1 : 0]); t.rotation.x = -PI / 2; t.position.set(x, FY[w.f] + .05, z); g.add(t);
			}
			const r = {n: w.n, one: a / n, four: b / n, deep, hid: (n - b) * dx * dz, i, holds: w.one}; w.seen.push(r); s.list.push(r);
		}
		const worst = Math.max(...w.seen.map(q => q.four)), m = new THREE.Mesh(new THREE.ConeGeometry(.55, 1.3, 4), tint[w.seen.every(q => w.one || q.hid > 2) ? (worst > .5 ? 1 : 0) : 2]); m.position.set(w.at[0], FY[w.f] + 3.2, w.at[1]); m.rotation.x = PI; scene.add(m); mapOnly.push(m);      // green: most of it hidden; amber: over half seen; red: no room left to hide
	}
	for (const s of STOPS) { if (s.list) s.ways = s.list.map(q => `${q.n}: ${Math.round(q.four * 100)}% (you alone ${Math.round(q.one * 100)}%)`).join('<br>');
		for (const [k, f, t, lev = s.f, how] of s.foes) if (how && how.busy) { const m = new THREE.Mesh(new THREE.RingGeometry(.55, .75, 24), new THREE.MeshBasicMaterial({color: 0x59b7ff, side: THREE.DoubleSide})); m.rotation.x = -PI / 2; m.position.set(f[0], FY[lev] + .08, f[1]); scene.add(m); mapOnly.push(m); } }
	inside(false); MAP.pick(MAP.now());
}
window.RIDE = {begin, step, fire, goOn, leave, get S() { return S; }, WAY};      // for checking it without hands
}
