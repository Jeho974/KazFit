// Dessine l'icône originale : pignon de kaz créole, barre d'haltères en guise d'avant-toit, lambrequin dessous.
// Usage : node Tools/icone.js
const { chromium } = require('playwright')
const sortie = 'App/Resources/Assets.xcassets/AppIcon.appiconset/'
const dessin = (fond, toit, barre, soleil) => {
  let lam = ''
  for (let i = 0; i < 7; i++) {
    const x = 253 + i * 74
    lam += `<path d="M${x} 640h74v58a37 37 0 0 1-74 0z" fill="${i % 2 ? soleil : toit}"/>`
  }
  return `<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
  <rect width="1024" height="1024" fill="${fond}"/>
  <path d="M512 236 L800 520 H224 Z" fill="${toit}"/>
  <circle cx="512" cy="430" r="52" fill="${fond}"/>
  ${lam}
  <rect x="96" y="552" width="832" height="56" rx="28" fill="${barre}"/>
  <rect x="140" y="452" width="62" height="256" rx="24" fill="${barre}"/>
  <rect x="822" y="452" width="62" height="256" rx="24" fill="${barre}"/>
  </svg>`
}
;(async () => {
  const b = await chromium.launch(), p = await b.newPage({ viewport: { width: 1024, height: 1024 } })
  for (const [n, ...c] of [
    ['icone', '#C92A16', '#FFFFFF', '#1B0F0C', '#FFC93C'],
    ['icone-sombre', '#0B1413', '#FF6B4A', '#F4F6F3', '#FFC93C'],
    ['icone-teintee', '#000000', '#FFFFFF', '#BDBDBD', '#7A7A7A'],
  ]) {
    await p.setContent(`<style>body{margin:0}svg{display:block}</style>${dessin(...c)}`)
    await p.screenshot({ path: `${sortie}${n}.png` })
  }
  await b.close()
})()
