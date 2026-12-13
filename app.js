'use strict';

// ---------- quantities: parse, scale, format ----------
const UNI = { '½': 0.5, '¼': 0.25, '¾': 0.75, '⅓': 1 / 3, '⅔': 2 / 3 };
const NUM = String.raw`(?:\d+\s+\d+\/\d+|\d+\/\d+|\d+\s?[½¼¾⅓⅔]|\d+(?:[.,]\d+)?|[½¼¾⅓⅔])`;

function parseNum(s) {
  s = s.trim().replace(',', '.');
  let m;
  if ((m = s.match(/^(\d+)\s+(\d+)\/(\d+)$/))) return +m[1] + m[2] / m[3];
  if ((m = s.match(/^(\d+)\/(\d+)$/))) return m[1] / m[2];
  if ((m = s.match(/^(\d*)\s?([½¼¾⅓⅔])$/))) return (+m[1] || 0) + UNI[m[2]];
  return parseFloat(s);
}

function fmt(v) {
  const r = Math.round(v * 100) / 100;
  if (Number.isInteger(r)) return String(r);
  const whole = Math.floor(r), frac = r - whole;
  const near = Object.entries(UNI).find(([, f]) => Math.abs(f - frac) < 0.02);
  if (near && r < 20) return whole ? `${whole} ${near[0]}` : near[0];
  return String(r).replace('.', ',');
}

const WORDS = { meia: 0.5, meio: 0.5, uma: 1, um: 1 };

// Singular/plural of the words that usually follow a quantity.
const PLURAL = {
  colher: 'colheres', chávena: 'chávenas', xícara: 'xícaras', lata: 'latas', pitada: 'pitadas',
  embalagem: 'embalagens', pacote: 'pacotes', caneca: 'canecas', casca: 'cascas', copo: 'copos',
  frasco: 'frascos', molho: 'molhos', dente: 'dentes', pau: 'paus', pauzinho: 'pauzinhos',
  folha: 'folhas', posta: 'postas', rolo: 'rolos', raminho: 'raminhos', cálice: 'cálices',
  limão: 'limões', laranja: 'laranjas', ovo: 'ovos', gema: 'gemas', clara: 'claras',
  cebola: 'cebolas', cenoura: 'cenouras', maçã: 'maçãs', tomate: 'tomates', pêssego: 'pêssegos',
  tortilha: 'tortilhas', garrafa: 'garrafas', saqueta: 'saquetas', fatia: 'fatias', litro: 'litros',
};
const SINGULAR = Object.fromEntries(Object.entries(PLURAL).map(([s, p]) => [p, s]));
// Adjusts the first word of `rest` to agree with the quantity `v`.
function agree(rest, v) {
  return rest.replace(/^(\s+)([\p{L}]+)/u, (m, sp, w) => {
    const lw = w.toLowerCase(), cap = (s) => (w[0] === w[0].toUpperCase() ? s[0].toUpperCase() + s.slice(1) : s);
    if (v > 1 && PLURAL[lw]) return sp + cap(PLURAL[lw]);
    if (v <= 1 && SINGULAR[lw]) return sp + cap(SINGULAR[lw]);
    return m;
  });
}

// Scales the quantities in one ingredient line. Lines without a clear
// quantity ("Sal q.b.", "Raspa de limão") are returned unchanged.
function scaleLine(line, k) {
  if (k === 1) return line;
  const sc = (n) => fmt(parseNum(n) * k);
  let out = line, done = false;

  // 1. leading amount: "250 g", "1 1/2 chávenas", "½ l", "Meia chávena"
  out = out.replace(new RegExp(`^(\\s*)(${NUM})(?=\\s|$)(.*)$`), (_, sp, n, rest) => {
    done = true;
    return sp + sc(n) + agree(rest, parseNum(n) * k);
  });
  if (!done) {
    out = out.replace(/^(\s*)(meia|meio)\b(.*)$/i, (_, sp, w, rest) => {
      done = true;
      const v = WORDS[w.toLowerCase()] * k;
      return sp + fmt(v) + agree(rest, v);
    });
  }
  // 2. alternatives after a leading amount: "5 ou 6 maçãs", "2 chávenas ... ou 3 cenouras"
  if (done) out = out.replace(new RegExp(`(\\sou\\s)(${NUM})(?=\\s)`, 'g'), (_, a, n) => a + sc(n));
  // 3. amounts in brackets that start with a number: "(360 ml)", "(2 pacotes)", "(300)"
  out = out.replace(new RegExp(`\\((${NUM})(?=[\\s)])`, 'g'), (_, n) => '(' + sc(n));
  // 4. "com 75 g de chocolate"
  out = out.replace(new RegExp(`(\\scom\\s)(${NUM})(?=\\s)`, 'g'), (_, a, n) => a + sc(n));
  // 5. no leading amount: "Raspa de 1 limão", "Sumo de meia laranja", "Raspa de uma laranja"
  if (!done) {
    out = out.replace(new RegExp(`(\\sd[eao]\\s)(${NUM}|meia|meio|uma|um)(\\s.*)$`, 'i'), (m, a, n, rest) => {
      const w = WORDS[n.toLowerCase()];
      const v = (w !== undefined ? w : parseNum(n)) * k;
      return a + fmt(v) + agree(rest, v);
    });
  }
  return out;
}

// ---------- helpers ----------
const $ = (s, el = document) => el.querySelector(s);
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const slugify = (s) => s.normalize('NFD').replace(/\p{Mn}/gu, '').toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
const norm = (s) => s.normalize('NFD').replace(/\p{Mn}/gu, '').toLowerCase();
const mins = (m) => (m >= 60 ? `${Math.floor(m / 60)} h${m % 60 ? ' ' + (m % 60) + ' min' : ''}` : `${m} min`);

const CAT_ICON = {
  'Bolos': '🎂', 'Sobremesas': '🍮', 'Bolinhos e biscoitos': '🍪', 'Pratos principais': '🍝',
  'Salgados': '🥧', 'Sopas': '🍲', 'Pão e massas': '🥖', 'Receitas do Zé': '👨‍🍳',
};
const icon = (c) => CAT_ICON[c] || '🍽️';

let RECIPES = [];
let query = '';

// ---------- views ----------
function renderMenu(active) {
  const counts = {};
  RECIPES.forEach((r) => (counts[r.category] = (counts[r.category] || 0) + 1));
  const cats = Object.keys(counts).sort((a, b) => a.localeCompare(b, 'pt'));
  const item = (href, label, n, on, ic) =>
    `<li><a href="${href}" class="${on ? 'active' : ''}"${on ? ' aria-current="page"' : ''}><span class="ic" aria-hidden="true">${ic}</span><span class="lbl">${esc(label)}</span><span class="n">${n}</span></a></li>`;
  $('#cats').innerHTML =
    item('#/', 'Todas', RECIPES.length, active === null, '📖') +
    cats.map((c) => item(`#/categoria/${slugify(c)}`, c, counts[c], active === c, icon(c))).join('');
}

function photo(r, cls) {
  if (r.photo && r.photo.url) {
    return `<img class="${cls}" src="${esc(r.photo.url)}" alt="${esc(r.name)}" loading="lazy" onerror="this.replaceWith(Object.assign(document.createElement('div'),{className:'${cls} ph',textContent:'${icon(r.category)}'}))">`;
  }
  return `<div class="${cls} ph" aria-hidden="true">${icon(r.category)}</div>`;
}

function renderList(cat) {
  renderMenu(cat);
  const q = norm(query.trim());
  let list = cat ? RECIPES.filter((r) => r.category === cat) : RECIPES;
  if (q) list = list.filter((r) => norm([r.name, r.category, ...r.keywords, ...r.ingredients].join(' ')).includes(q));
  list = [...list].sort((a, b) => a.name.localeCompare(b.name, 'pt'));
  const title = cat || 'Todas as receitas';
  $('#main').innerHTML = `
    <header class="list-head">
      <h1>${esc(title)}</h1>
      <p class="muted">${list.length} ${list.length === 1 ? 'receita' : 'receitas'}${q ? ` para “${esc(query.trim())}”` : ''}</p>
    </header>
    ${list.length ? `<ul class="grid">${list.map((r) => `
      <li><a class="card" href="#/receita/${r.slug}">
        ${photo(r, 'card-img')}
        <div class="card-body">
          <span class="chip">${esc(r.category)}</span>
          <h2>${esc(r.name)}</h2>
          <p class="muted small">${[r.total ? '⏱ ' + mins(r.total) : '', r.yield > 1 ? '🍽 ' + r.yield : '', r.empty ? 'sem detalhes' : r.ingredients.filter((i) => !i.startsWith('##')).length + ' ingredientes'].filter(Boolean).join(' · ')}</p>
        </div>
      </a></li>`).join('')}</ul>` : '<p class="empty">Nenhuma receita encontrada.</p>'}`;
}

function renderRecipe(slug) {
  const r = RECIPES.find((x) => x.slug === slug);
  if (!r) return renderList(null);
  renderMenu(r.category);
  document.title = `${r.name} · Receitas da Tina`;
  const meta = [
    r.prep ? ['Preparação', mins(r.prep)] : null,
    r.cook ? ['Cozedura', mins(r.cook)] : null,
    r.total ? ['Total', mins(r.total)] : null,
  ].filter(Boolean);
  const p = r.photo || {};
  const credit = p.source
    ? `Foto ilustrativa: <a href="${esc(p.source)}" target="_blank" rel="noopener">${esc(p.title || 'imagem')}</a>` +
      (p.creator ? ` por ${esc(p.creator)}` : '') +
      (p.license ? `, ${p.license_url ? `<a href="${esc(p.license_url)}" target="_blank" rel="noopener">${esc(p.license)}</a>` : esc(p.license)}` : '')
    : '';
  $('#main').innerHTML = `
    <article class="recipe">
      <a class="back" href="#/categoria/${slugify(r.category)}">← ${esc(r.category)}</a>
      <figure class="hero">${photo(r, 'hero-img')}${credit ? `<figcaption>${credit}</figcaption>` : ''}</figure>
      <h1>${esc(r.name)}</h1>
      ${meta.length || r.tools.length ? `<dl class="meta">${meta.map(([k, v]) => `<div><dt>${k}</dt><dd>${v}</dd></div>`).join('')}${r.tools.length ? `<div><dt>Utensílios</dt><dd>${r.tools.map(esc).join(', ')}</dd></div>` : ''}</dl>` : ''}
      ${r.empty ? '<p class="empty">Esta receita ainda não tem ingredientes nem preparação.</p>' : `
      <div class="cols">
        <section class="ingredients">
          <div class="ing-head">
            <h2>Ingredientes</h2>
            <div class="mult" role="group" aria-label="Multiplicar quantidades">
              ${[0.5, 1, 2, 3].map((k) => `<button type="button" data-k="${k}" aria-pressed="${k === 1}">${k === 0.5 ? '½' : '×' + k}</button>`).join('')}
            </div>
          </div>
          <p class="muted small" id="yield"></p>
          <ul id="ing"></ul>
        </section>
        <section class="steps">
          <h2>Preparação</h2>
          ${r.steps.length ? `<ol>${r.steps.map((s) => `<li>${esc(s)}</li>`).join('')}</ol>` : '<p class="muted">A preparação não consta da receita original.</p>'}
        </section>
      </div>`}
      ${r.description ? `<section class="notes"><h2>Notas</h2><p>${esc(r.description)}</p></section>` : ''}
      ${r.url ? `<p class="small"><a href="${esc(r.url)}" target="_blank" rel="noopener">Receita original ↗</a></p>` : ''}
    </article>`;
  if (!r.empty) {
    const draw = (k) => {
      $('#ing').innerHTML = r.ingredients.map((i) =>
        i.startsWith('##') ? `<li class="sub">${esc(i.replace(/^#+\s*/, ''))}</li>` : `<li>${esc(scaleLine(i, k))}</li>`).join('');
      const y = r.yield * k;
      $('#yield').textContent = r.yield > 1 ? `Rende: ${fmt(y)} ${y === 1 ? 'porção' : 'porções'}` : (k === 1 ? 'Receita base' : `Quantidades ${k === 0.5 ? 'para meia receita' : 'para ' + k + ' receitas'}`);
      document.querySelectorAll('.mult button').forEach((b) => b.setAttribute('aria-pressed', String(+b.dataset.k === k)));
    };
    document.querySelectorAll('.mult button').forEach((b) => b.addEventListener('click', () => draw(+b.dataset.k)));
    draw(1);
  }
  window.scrollTo(0, 0);
}

// ---------- routing ----------
function route() {
  const h = decodeURIComponent(location.hash.replace(/^#\/?/, ''));
  const [kind, val] = h.split('/');
  document.body.classList.remove('menu-open');
  if (kind === 'receita' && val) return renderRecipe(val);
  document.title = 'Receitas da Tina';
  if (kind === 'categoria' && val) {
    const cat = [...new Set(RECIPES.map((r) => r.category))].find((c) => slugify(c) === val) || null;
    return renderList(cat);
  }
  renderList(null);
}

async function init() {
  try {
    RECIPES = await (await fetch('data/recipes.json', { cache: 'no-cache' })).json();
  } catch (e) {
    $('#main').innerHTML = '<p class="empty">Não foi possível carregar as receitas (data/recipes.json).</p>';
    return;
  }
  $('#search').addEventListener('input', (e) => {
    query = e.target.value;
    if (location.hash.startsWith('#/receita/')) location.hash = '#/';
    else route();
  });
  $('#menu-btn').addEventListener('click', () => document.body.classList.toggle('menu-open'));
  window.addEventListener('hashchange', route);
  route();
}

if (typeof window !== 'undefined') init();
if (typeof module !== 'undefined') module.exports = { scaleLine, fmt, parseNum };
