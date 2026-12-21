const fs = require('node:fs'),
  validator = require('gltf-validator');
async function check(dir) {
  for (const name of fs.readdirSync(dir).filter((s) => s.endsWith('.glb'))) {
    const file = dir + '/' + name;
    const data = fs.readFileSync(file);
    const v = await validator.validateBytes(new Uint8Array(data), { uri: file, maxIssues: 100 });
    const { numErrors, numWarnings, numInfos, messages } = v.issues;
    console.log(
      name,
      v.info.totalTriangleCount,
      'triangles',
      numErrors,
      'errors',
      numWarnings,
      'warnings',
      numInfos,
      'info',
      Array.from(new Set(messages.map((m) => m.code))).join(','),
    );
    if (numErrors + numWarnings) console.log(messages.filter((m) => m.severity < 2).slice(0, 2));
    if (numErrors > 0) process.exitCode = 1;
  }
}
check(require('node:path').resolve(process.argv[2], 'glb'));
