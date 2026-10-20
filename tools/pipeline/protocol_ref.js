// Shared helper: read client_master/tools/protocol files at a git ref without touching the working checkout.
// Default ref = the submodule commit client_master pins (git ls-tree HEAD tools/protocol).
const fs = require("fs");
const os = require("os");
const path = require("path");
const { execFileSync } = require("child_process");

function pinnedRef(src) {
	return execFileSync("git", ["ls-tree", "HEAD", "tools/protocol"], { cwd: src }).toString().trim().split(/\s+/)[2];
}

/** Extract `paths` of tools/protocol at `ref` into a new temp dir; returns the dir (caller removes it). */
function extractProtocol(src, ref, paths) {
	const protocol = path.join(src, "tools/protocol");
	const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "ica-protocol-"));
	const files = execFileSync("git", ["ls-tree", "-r", "--name-only", ref, "--", ...paths], { cwd: protocol })
		.toString().split("\n").filter(Boolean);
	for (const f of files) {
		const dst = path.join(tmp, f);
		fs.mkdirSync(path.dirname(dst), { recursive: true });
		fs.writeFileSync(dst, execFileSync("git", ["show", `${ref}:${f}`], { cwd: protocol, maxBuffer: 1 << 28 }));
	}
	return tmp;
}

module.exports = { pinnedRef, extractProtocol };
