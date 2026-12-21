const fs = require('fs'),
  { Resvg } = require('@resvg/resvg-js');
const root = require('node:path').resolve(process.argv[2]);
const png = (file) => 'data:image/png;base64,' + fs.readFileSync(file).toString('base64');
const groups = require('./groups.json');
const size = 398,
  gap = 18,
  gapBig = 48,
  m = 60,
  half = 3 * size + 2 * gap,
  W = 2 * m + 2 * half + gapBig,
  H = 220 + groups.length*550;
const ink = '#151A22',
  orange = '#F35422',
  muted = '#626C76';
let svg =
  '<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="' +
  W +
  '" height="' +
  H +
  '" font-family="Hiragino Sans GB" fill="' +
  ink +
  '"><rect width="100%" height="100%" fill="#fff"/>';
function txt(v, x, y, s, fill = ink, weight = '400', anchor = 'start', font = 'Hiragino Sans GB', track = 0) {
  svg +=
    '<text x="' +
    x +
    '" y="' +
    y +
    '" font-family="' +
    font +
    '" font-weight="' +
    weight +
    '" fill="' +
    fill +
    '" font-size="' +
    s +
    '" text-anchor="' +
    anchor +
    '" letter-spacing="' +
    track +
    '">' +
    v +
    '</text>';
}
function pic(file, x, y, l, attrs = '') {
  svg +=
    '<image x="' +
    x +
    '" y="' +
    y +
    '" width="' +
    l +
    '" height="' +
    l +
    '" href="' +
    png(file) +
    '" ' +
    attrs +
    '/>';
}
pic(__dirname + '/mark.png', m, 43, 88);
txt('肌感', m + 112, 108, 60, ink, '700');
txt('健身器械库', m + 282, 108, 60, ink, '700');
svg += '<rect x="' + (m + 253) + '" y="59" width="3" height="57" fill="#D9DDE2"/>';
txt('MUSCLE SENSE   /   EQUIPMENT', W - m, 73, 26, ink, '700', 'end', 'Helvetica', 2);
txt(groups.length*6 + ' 件模型   ·   BLEND   /   GLB   /   USDZ', W - m, 120, 27, muted, '400', 'end');
svg += '<path stroke="#E0E2E6" stroke-width="2" d="M60 167H' + (W - 60) + '"/>';
for (let i = 0; i < groups.length; i++) {
  const [title, ...models] = groups[i];
  const left = m,
    top = 204 + i * 550;
  svg += '<rect x="' + left + '" y="' + (top + 2) + '" width="8" height="32" rx="3" fill="' + orange + '"/>';
  txt(title, left + 23, top + 31, 33, ink, '700');
  for (let j = 0; j < models.length; j++) {
    const idx = i * 6 + j + 1,
      id = models[j],
      entry = JSON.parse(fs.readFileSync(root + '/info/' + id + '.json', 'utf8')),
      x = left + j * (size + gap) + (j>=3?gapBig-gap:0),
      y = top + 55;
    svg +=
      '<clipPath id="r' +
      idx +
      '"><rect x="' +
      x +
      '" y="' +
      y +
      '" width="' +
      size +
      '" height="' +
      size +
      '" rx="18"/></clipPath>';
    pic(root + '/renders/' + id + '.png', x, y, size, 'clip-path="url(#r' + idx + ')"');
    txt(String(idx).padStart(2, '0'), x + 2, y + size + 45, 23, '#838B94', '400', 'start', 'Helvetica');
    txt(entry.name, x + 44, y + size + 46, 29, ink, '700');
  }
}
svg += '</svg>';
fs.writeFileSync(
  root + '/MuscleSense-Gym.png',
  new Resvg(svg, {
    font: {
      loadSystemFonts: false,
      fontFiles: ['/System/Library/Fonts/Hiragino Sans GB.ttc', '/System/Library/Fonts/Helvetica.ttc'],
      defaultFontFamily: 'Hiragino Sans GB',
    },
  })
    .render()
    .asPng(),
);
