// The File transfer page's plain functions, run in node without a browser (docs/FILE-TRANSFER.md). usage: node tests/test_transfer_page.js
const fs = require("fs"), path = require("path"), vm = require("vm");
const html = fs.readFileSync(path.join(__dirname, "../image/br2-external/board/r36s/overlay/usr/share/pockette/transfer/page.html"), "utf8");
const scripts = [...html.matchAll(/<script>([\s\S]*?)<\/script>/g)];
let failed = 0;
const eq = (what, got, want) => { if (JSON.stringify(got) !== JSON.stringify(want)) { failed++; console.log("FAIL " + what + ": " + JSON.stringify(got) + " is not " + JSON.stringify(want)); } };
eq("one script", scripts.length, 1);
const w = vm.createContext({});
vm.runInContext(scripts[0][1], w);   // no document: only the functions are defined
eq("sizes", [0, 999, 1000, 9940, 45600, 999499, 1e6, 4.7e9].map(w.human), ["0 B", "999 B", "1.0 kB", "9.9 kB", "46 kB", "999 kB", "1.0 MB", "4.7 GB"]);
eq("time left", [3, 58, 120, 7200, Infinity].map(w.howLong), ["about 5 s left", "about 60 s left", "about 2 min left", "about 2.0 h left", ""]);
eq("junk", ["a/.DS_Store", "._x", "__MACOSX/y", "Thumbs.db", "a/b.mod", ".hidden", "x._y"].map(w.isJunk), [true, true, true, true, false, false, false]);
eq("order", [{ name: "b10" }, { name: "B2" }, { name: "z", dir: true }, { name: "a" }].sort(w.order).map((x) => x.name), ["z", "a", "B2", "b10"]);
eq("join", [w.join("", "a"), w.join("a/b", "c")], ["a", "a/b/c"]);
const ids = new Set([...html.matchAll(/ id="([^"]+)"/g)].map((m) => m[1]));
eq("every element the script asks for is on the page", [...scripts[0][1].matchAll(/\$\("([^"]+)"\)/g)].map((m) => m[1]).filter((i) => !ids.has(i)), []);
eq("names are never put in as HTML", /innerHTML|insertAdjacentHTML|document\.write/.test(html), false);
if (failed) process.exit(1);
console.log("ok: test_transfer_page.js");
