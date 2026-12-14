// Regenera los íconos PNG de la llama UES (relación de aspecto intacta, margen controlado).
// Uso: NODE_PATH=$(npm root -g) node scripts/generar_iconos.js
// Requiere playwright con Chromium (renderiza el SVG vectorial).
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const raiz = path.join(__dirname, '..');
const svg = fs.readFileSync(path.join(raiz, 'assets/brand/ues_isotipo.svg'), 'utf8');
const rutas = svg.match(/<path[^>]*\/>/g).join('');
const VB_W = 136.08, VB_H = 356.0;

// fondo: color o null (transparente); alto: fracción del lienzo que ocupa la llama.
const piezas = [
  ['assets/brand/icono_app.png', 1024, '#FFFFFF', 0.72],
  ['assets/brand/icono_adaptivo_fg.png', 1024, null, 0.56],
  ['assets/brand/icono_web.png', 512, null, 0.80],
  ['web/icons/Icon-192.png', 192, '#FFFFFF', 0.76],
  ['web/icons/Icon-512.png', 512, '#FFFFFF', 0.76],
  ['web/icons/Icon-maskable-192.png', 192, '#FFFFFF', 0.56],
  ['web/icons/Icon-maskable-512.png', 512, '#FFFFFF', 0.56],
  ['web/favicon.png', 64, null, 0.92],
];

(async () => {
  const nav = await chromium.launch();
  for (const [destino, lado, fondo, frac] of piezas) {
    const alto = lado * frac;
    const ancho = alto * VB_W / VB_H;
    const pag = await nav.newPage({ viewport: { width: lado, height: lado } });
    await pag.setContent(`<body style="margin:0;background:${fondo ?? 'transparent'}">
      <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${VB_W} ${VB_H}"
        style="position:absolute;left:${(lado - ancho) / 2}px;top:${(lado - alto) / 2}px;width:${ancho}px;height:${alto}px">${rutas}</svg></body>`);
    await pag.screenshot({ path: path.join(raiz, destino), omitBackground: fondo == null });
    await pag.close();
  }
  await nav.close();
})();
