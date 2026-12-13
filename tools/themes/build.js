// Builds the tracker theme art from art.html (the design canvas's look data):
//   node build.js <svgOutDir> <luaOut>
// writes one SVG per texture into svgOutDir and the look table to luaOut (UI/ThemeData.lua).
// build.sh then rasterizes the SVGs into Art/Themes/*.tga.
const fs = require("fs");
const path = require("path");
const [, , svgDir, luaOut] = process.argv;
const src = fs.readFileSync(path.join(__dirname, "art.html"), "utf8");
const js = src.match(/data-dc-script[^>]*>([\s\S]*?)<\/script>/)[1];
global.DCLogic = class { constructor() { this.props = {}; } };
eval(js + ";globalThis.Component = Component");
const v = new globalThis.Component().renderVals();

const TOKENS = { Warrior: "WARRIOR", Paladin: "PALADIN", Hunter: "HUNTER", Rogue: "ROGUE", Priest: "PRIEST",
  Shaman: "SHAMAN", Mage: "MAGE", Warlock: "WARLOCK", Druid: "DRUID" };
const P = (o, n, pre) => Array.from({ length: n }, (_, i) => {
  const k = o[pre + (i + 1)];
  return `<path d="${k.d}" fill="${k.f}" stroke="${k.s}" stroke-width="${k.w}" opacity="${k.o}" stroke-linejoin="round"/>`;
}).join("");
const svg = (w, h, vb, defs, body) =>
  `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="${vb}">${defs}${body}</svg>`;
const write = (name, text) => fs.writeFileSync(path.join(svgDir, name + ".svg"), text);
const hex = s => (s.match(/#[0-9a-fA-F]{6}/g) || []);
const lua = s => '"' + String(s).replace(/\\/g, "\\\\").replace(/"/g, '\\"') + '"';

const looks = [];
for (const c of v.classes) {
  const token = TOKENS[c.name];
  let tab = 0;
  c.specs.forEach((s, i) => {
    let faction = null;
    if (/Alliance/.test(s.chip)) faction = "Alliance";
    else if (/Horde/.test(s.chip)) { faction = "Horde"; tab--; }
    const key = (token + "_" + tab + (faction === "Horde" ? "_horde" : "")).toLowerCase();
    const defs = `<defs><linearGradient id="${s.gid}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${s.metalHi}"/>` +
      `<stop offset="0.45" stop-color="${s.metal}"/><stop offset="1" stop-color="${s.metalLo}"/></linearGradient></defs>`;
    // Emblem: 100-unit grid with a small margin. Corner: 44-unit grid, top-left piece.
    // Plate: the 140x34 top ornament with the emblem in its medallion, 4:1.
    write(key + "_emblem", svg(128, 128, "-4 -4 108 108", defs, P(s, 8, "e")));
    write(key + "_corner", svg(64, 64, "-2 -2 48 48", defs, P(s, 5, "k")));
    write(key + "_plate", svg(256, 64, "-14 -7 168 42", defs, P(s, 3, "p") +
      `<circle cx="70" cy="17" r="14" fill="#0d0e11" stroke="${s.mFill}" stroke-width="2.5"/>` +
      `<svg x="57" y="4" width="26" height="26" viewBox="0 0 100 100">${P(s, 8, "e")}</svg>`));
    const base = hex(s.panel);
    const p = s.parts;
    looks.push(`  { key = ${lua(key)}, class = ${lua(token)}, tab = ${tab}${faction ? ", faction = " + lua(faction) : ""},` +
      ` name = ${lua(s.spec)}, chip = ${lua(s.chip)}${s.role ? ", role = " + lua(s.role) : ""},\n` +
      `    metal = ${lua(s.metal)}, metalHi = ${lua(s.metalHi)}, metalLo = ${lua(s.metalLo)}, glow = ${lua(s.glow)},` +
      ` glowDeep = ${lua(s.glowDeep)}, gem = ${lua(s.gem)}, base = { ${lua(base[0] || "#121317")}, ${lua(base[1] || base[0] || "#0d0e11")} },\n` +
      `    fx = ${lua(p[0].anim)}, fxColors = { ${[0, 1, 2].map(i => lua(p[i].color)).join(", ")} }, fxTime = ${parseFloat(p[0].dur)},\n` +
      `    feel = ${lua(s.feel)} },`);
    tab++;
  });
}

// Shared white pieces, tinted in game: the crest ring and disc, role badges, particles.
const ROLE = { tank: "M12 3l7 3v5c0 4-3 7-7 9-4-2-7-5-7-9V6z", healer: "M10 4h4v6h6v4h-6v6h-4v-6H4v-4h6z",
  damage: "M14 3h7v7l-9 9-3-3zM6 15l3 3M4 20l3-3" };
write("crest_ring", svg(64, 64, "0 0 36 36", "", `<circle cx="18" cy="18" r="16" fill="none" stroke="#fff" stroke-width="2"/>` +
  `<path d="M18 0.5L19.6 3L18 5.5L16.4 3ZM18 30.5L19.6 33L18 35.5L16.4 33ZM0.5 18L3 16.4L5.5 18L3 19.6ZM30.5 18L33 16.4L35.5 18L33 19.6Z" fill="#fff"/>`));
write("crest_disc", svg(64, 64, "0 0 36 36", "", `<circle cx="18" cy="18" r="13" fill="#141414" stroke="#fff" stroke-width="1.2"/>`));
for (const [k, d] of Object.entries(ROLE)) {
  write("role_" + k, svg(32, 32, "-2 -2 28 28", "", `<circle cx="12" cy="12" r="11" fill="#0d0e11" stroke="#fff" stroke-width="2"/>` +
    `<g transform="translate(5.5 5.5) scale(0.54)"><path d="${d}" fill="#fff" stroke="#fff" stroke-width="1.2" stroke-linejoin="round"/></g>`));
}
const soft = `<defs><radialGradient id="g"><stop offset="0" stop-color="#fff"/><stop offset="0.45" stop-color="#fff" stop-opacity="0.8"/>` +
  `<stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient></defs>`;
write("fx_dot", svg(32, 32, "0 0 32 32", soft, `<circle cx="16" cy="16" r="16" fill="url(#g)"/>`));
write("fx_leaf", svg(32, 32, "0 0 32 32", "", `<path d="M3 16C9 4 23 4 29 16C23 28 9 28 3 16Z" fill="#fff"/>`));
// Rune: a small soft diamond with a bright core.
write("fx_rune", svg(32, 32, "0 0 32 32", soft, `<path d="M16 3L29 16L16 29L3 16Z" fill="url(#g)"/><path d="M16 10L22 16L16 22L10 16Z" fill="#fff"/>`));
write("fx_streak", svg(64, 16, "0 0 64 16", `<defs><linearGradient id="s"><stop offset="0" stop-color="#fff" stop-opacity="0"/>` +
  `<stop offset="1" stop-color="#fff"/></linearGradient></defs>`, `<rect x="0" y="5" width="64" height="6" rx="3" fill="url(#s)"/>`));

// Edge glow: bright on the left, fading to nothing; tinted and turned for each edge in game.
write("glow_edge", svg(32, 32, "0 0 32 32", `<defs><linearGradient id="e"><stop offset="0" stop-color="#fff"/>` +
  `<stop offset="0.35" stop-color="#fff" stop-opacity="0.45"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient></defs>`,
  `<rect width="32" height="32" fill="url(#e)"/>`));

fs.writeFileSync(luaOut,
`-- Coffey's Leveling Guide tracker themes: one look per class (levels 1-9) and per talent tree.
-- Generated by tools/themes/build.sh from tools/themes/art.html; edit the art there, not here.
-- tab 0 is the class look; 1-3 are the talent trees in the game's order. Colors are hex.
local ADDON, ns = ...
ns.THEME_LOOKS = {
${looks.join("\n")}
}
`);
console.log(looks.length + " looks");
