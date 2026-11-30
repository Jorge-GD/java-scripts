/* Panel de migracion: lo usa panel.html. Arriba, las funciones puras (con test en
   tests/panel/probar-panel.mjs); abajo, el pintado. Todo lo que viene del usuario o
   del plan entra en la pagina con textContent (el ayudante h), nunca con innerHTML. */
(function () {
  'use strict';

  const CLAVE = 'java-scripts-panel-v1';
  const CAMPOS = ['nombre', 'original', 'migrado', 'inventario', 'jdk', 'configmap', 'datos'];
  const ESTADOS = ['curso', 'hecho', 'saltado', 'pendiente'];
  const ETIQUETAS_COMANDO = { pasada: 'Pasada', prueba: 'Prueba completa', cierre: 'Cierre', configmap: 'Configmap', caso: 'Un caso', donde: 'Dónde estoy' };
  const DONDE_TEXTO = { rescate: 'rescate', migrado: 'el migrado', configmap: 'el repo de configmap', ventana: 'la misma ventana' };
  const DONDE_CORTO = { rescate: 'rescate', migrado: 'migrado', configmap: 'configmap', ventana: 'misma ventana' };
  const CLASE_CHIP = { 'Terminado': 'ok', 'Espera mi aviso': 'wait', 'En marcha': 'warn', 'Siguiente': 'go' };
  // Las rutas que vigila avisosRutas; el JDK no entra en «misma carpeta»: varios batch comparten el suyo.
  const RUTAS = [['original', 'El original'], ['migrado', 'El migrado'], ['inventario', 'El inventario'], ['jdk', 'El JDK'], ['configmap', 'El repo de configmap'], ['datos', 'La carpeta de datos']];

  // ---------- Funciones puras ----------

  const texto = (v) => (v == null ? '' : String(v).trim());
  const campo = (batch, k) => texto(batch && batch[k]);
  const sinBarra = (r) => texto(r).replace(/[\\/]+$/, '');
  const ultimo = (r) => sinBarra(r).split(/[\\/]/).pop();
  const clave = (r) => sinBarra(r).replace(/\//g, '\\').toLowerCase();
  const numeros = (objeto) => Object.keys(objeto || {}).sort((a, b) => a - b);
  const esObjeto = (v) => v !== null && typeof v === 'object' && !Array.isArray(v);

  // La carpeta de datos: la escrita o, si no hay, <migrado>\migracion-<carpeta del migrado> (un supuesto).
  function datosBatch(batch) {
    const datos = campo(batch, 'datos');
    const migrado = sinBarra(campo(batch, 'migrado'));
    if (datos) return { ruta: datos, supuesto: false };
    if (migrado) return { ruta: migrado + '\\migracion-' + ultimo(migrado), supuesto: true };
    return { ruta: '', supuesto: false };
  }

  function valoresMarcas(batch) {
    return {
      original: campo(batch, 'original'),
      migrado: campo(batch, 'migrado'),
      inventario: campo(batch, 'inventario'),
      configmap: campo(batch, 'configmap'),
      jdk: campo(batch, 'jdk'),
      batch: ultimo(datosBatch(batch).ruta).replace(/^migracion-/, '')
    };
  }

  // El texto en trozos: 'texto', 'relleno' (marca con valor) o 'falta' (marca sin valor). Solo cambia las seis marcas.
  function partes(t, batch) {
    const valores = valoresMarcas(batch);
    const re = /<(original|migrado|inventario|configmap|jdk|batch)>/g;
    const trozos = [];
    let fin = 0;
    let m;
    while ((m = re.exec(t)) !== null) {
      if (m.index > fin) trozos.push({ t: t.slice(fin, m.index), tipo: 'texto' });
      trozos.push(valores[m[1]] ? { t: valores[m[1]], tipo: 'relleno' } : { t: m[0], tipo: 'falta' });
      fin = re.lastIndex;
    }
    if (fin < t.length) trozos.push({ t: t.slice(fin), tipo: 'texto' });
    return trozos;
  }

  function rellenar(t, batch) {
    const trozos = partes(t, batch);
    const faltan = [];
    trozos.forEach((x) => { if (x.tipo === 'falta' && !faltan.includes(x.t)) faltan.push(x.t); });
    return { texto: trozos.map((x) => x.t).join(''), faltan };
  }

  // Los comandos. -Legacy y -Migrado salen siempre del mismo batch; sin uno de los dos no hay comando.
  function comando(tipo, batch, extra) {
    const original = campo(batch, 'original');
    const migrado = campo(batch, 'migrado');
    if (!original) return { texto: '', motivo: 'Falta el original (-Legacy)' };
    if (!migrado) return { texto: '', motivo: 'Falta el migrado (-Migrado)' };
    const par = '-Legacy "' + original + '" -Migrado "' + migrado + '"';
    const jdk = campo(batch, 'jdk') ? ' -JavaLegacy "' + campo(batch, 'jdk') + '"' : '';
    const inventario = campo(batch, 'inventario') ? ' -Inventario "' + campo(batch, 'inventario') + '"' : '';
    const e = extra || {};
    const comandos = {
      pasada: '.\\migracion.ps1 ' + par + jdk,
      prueba: '.\\prueba-local.ps1 ' + par + jdk,
      cierre: '.\\migracion.ps1 ' + par + ' -Cierre',
      configmap: '.\\migracion.ps1 ' + par + ' -ConfigMap' + inventario,
      caso: '.\\prueba-local.ps1 ' + par + ' -Job ' + (texto(e.job) || '<job>') + ' -Caso ' + (texto(e.caso) || '<caso>'),
      donde: '.\\donde-estoy.ps1 -Migrado "' + migrado + '"'
    };
    return typeof comandos[tipo] === 'string' ? { texto: comandos[tipo], motivo: '' } : { texto: '', motivo: 'Comando desconocido: ' + tipo };
  }

  function carpeta(donde, batch) {
    if (donde === 'rescate') return campo(batch, 'migrado') ? sinBarra(campo(batch, 'migrado')) + '-rescate' : '';
    if (donde === 'migrado') return campo(batch, 'migrado');
    if (donde === 'configmap') return campo(batch, 'configmap');
    return '';
  }

  // Un paso vale lo que diga el estado; si no dice nada, lo que diga el plan (hecho: true) o pendiente.
  function valorPaso(paso, estado) {
    return (estado && estado[paso.id]) || (paso.hecho ? 'hecho' : 'pendiente');
  }
  function sinHacer(paso, estado) {
    const v = valorPaso(paso, estado);
    return v !== 'hecho' && v !== 'saltado';
  }
  const pasoActual = (pasos, estado) => pasos.find((p) => !p.aLaVez && sinHacer(p, estado)) || null;
  const aLaVez = (pasos, estado) => pasos.filter((p) => p.aLaVez && sinHacer(p, estado));

  function chip(pasos, estado) {
    const actual = pasoActual(pasos, estado);
    if (!actual) return aLaVez(pasos, estado).length ? 'Siguiente' : 'Terminado';
    if (actual.tipo === 'espera') return 'Espera mi aviso';
    return valorPaso(actual, estado) === 'curso' ? 'En marcha' : 'Siguiente';
  }

  // batches: { '1': {original, migrado...}, ... }. Cada aviso dice a que batch afecta.
  function avisosRutas(batches) {
    const avisos = [];
    const vistas = {};
    numeros(batches).forEach((n) => {
      const b = batches[n];
      const original = campo(b, 'original');
      const migrado = campo(b, 'migrado');
      if (migrado && /-rescate$/i.test(sinBarra(migrado))) {
        avisos.push({ batches: [n], texto: 'Batch ' + n + ': el migrado acaba en -rescate. Pon la carpeta del migrado, no la de rescate.' });
      }
      if (original && migrado && clave(original) === clave(migrado)) {
        avisos.push({ batches: [n], texto: 'Batch ' + n + ': el original y el migrado son la misma carpeta.' });
      }
      RUTAS.forEach(([k, nombre]) => {
        const ruta = campo(b, k);
        if (!ruta) return;
        if (!/^([A-Za-z]:|\\\\)/.test(ruta)) {
          avisos.push({ batches: [n], texto: 'Batch ' + n + ': ' + nombre + ' no empieza por letra y dos puntos (C:) ni por \\\\: ' + ruta });
        }
        if (k === 'jdk') return;
        const v = (vistas[clave(ruta)] = vistas[clave(ruta)] || { ruta, batches: [] });
        if (!v.batches.includes(n)) v.batches.push(n);
      });
    });
    Object.values(vistas).filter((v) => v.batches.length > 1).forEach((v) => {
      avisos.push({ batches: v.batches, texto: 'La misma carpeta está en dos batch (' + v.batches.join(' y ') + '): ' + v.ruta });
    });
    return avisos;
  }

  // C:\a b\c.html -> file:///C:/a%20b/c.html ; \\servidor\carpeta -> file://servidor/carpeta
  function urlFichero(ruta) {
    const r = texto(ruta).replace(/\\/g, '/');
    const codificada = encodeURI(r).replace(/#/g, '%23').replace(/\?/g, '%3F');
    return r.startsWith('//') ? 'file:' + codificada : 'file:///' + codificada;
  }

  // Lo guardado, desde un texto JSON (localStorage o una copia pegada). null si no sirve.
  function estadoDesdeTexto(t) {
    let o;
    try { o = JSON.parse(t); } catch (e) { return null; }
    if (!esObjeto(o)) return null;
    const salida = { sel: typeof o.sel === 'string' ? o.sel : '', batches: {}, estado: {} };
    const esNumero = (n) => /^\d+$/.test(n);
    Object.keys(esObjeto(o.batches) ? o.batches : {}).filter(esNumero).forEach((n) => {
      if (!esObjeto(o.batches[n])) return;
      salida.batches[n] = {};
      CAMPOS.forEach((k) => { if (typeof o.batches[n][k] === 'string') salida.batches[n][k] = o.batches[n][k]; });
    });
    Object.keys(esObjeto(o.estado) ? o.estado : {}).filter(esNumero).forEach((n) => {
      salida.estado[n] = {};
      Object.keys(esObjeto(o.estado[n]) ? o.estado[n] : {}).forEach((id) => {
        if (ESTADOS.includes(o.estado[n][id])) salida.estado[n][id] = o.estado[n][id];
      });
    });
    return salida;
  }

  // El batch de los datos de la herramienta (panel-datos.js) cuyo migrado es el de este: sin mayusculas, sin \ final y con / como \. null si no esta.
  function buscarEncontrado(batch, datos) {
    const k = clave(campo(batch, 'migrado'));
    const lista = datos && Array.isArray(datos.batches) ? datos.batches : [];
    return (k && lista.find((e) => e && clave(e.migrado) === k)) || null;
  }

  // El batch con las siete carpetas de lo encontrado: el usuario lo ha elegido, asi que manda. Con el jdk vacio queda vacio: la herramienta
  // usa el que guardo el batch y los comandos salen sin -JavaLegacy.
  function aplicarDatos(batch, encontrado) {
    const nuevo = Object.assign({}, batch);
    if (encontrado) CAMPOS.forEach((k) => { nuevo[k] = texto(encontrado[k]); });
    return nuevo;
  }

  // Lo que dice la herramienta de un batch encontrado, listo para pintar: filas [etiqueta, valor], el siguiente paso y su comando (lineas unidas).
  // Lo que no esta sale como «—»; un 0 es un 0.
  function datosHerramienta(e) {
    const f = e || {};
    const cm = esObjeto(f.cm) ? f.cm : null;
    const prueba = esObjeto(f.prueba) ? f.prueba : null;
    const cierre = esObjeto(f.cierre) ? f.cierre : null;
    const dato = (v) => (v == null || v === '' ? '—' : String(v));
    const deCm = (k) => (cm ? dato(cm[k]) : '—');
    const sha = cierre ? texto(cierre.sha).slice(0, 7) : '';
    return {
      siguiente: dato(f.siguiente),
      comando: (Array.isArray(f.comando) ? f.comando : []).join('\n'),
      filas: [
        ['Punto', dato(f.punto)],
        ['Rama', dato(f.rama)],
        ['Commits de rescate sin juntar', dato(f.sinJuntar)],
        ['Prueba en local', prueba ? 'commit ' + dato(prueba.commit) + ' · casos ' + dato(prueba.casos) + ' · distintos ' + dato(prueba.distintos) + ' · sin preparar ' + dato(prueba.sinPreparar) : '—'],
        ['Cierre', cierre ? (cierre.hecho ? 'hecho' : 'no hecho') + (sha ? ' · ' + sha : '') : '—'],
        ['Configmap', dato(f.configmap)],
        ['<PENDIENTE> que quedan', deCm('pendientes')],
        ['Cambios sin commit', cm && Array.isArray(cm.sinCommit) ? String(cm.sinCommit.length) : '—'],
        ['Commits sin push', deCm('sinPush')],
        ['Último commit', deCm('ultimo')]
      ]
    };
  }

  const numerosBatch = (plan, guardado) => numeros(Object.assign({}, plan && plan.pasos, guardado && guardado.batches));
  const pasosDe = (plan, n) => (plan.pasos && plan.pasos[n]) || plan.porDefecto || [];
  const buscarPrompt = (plan, n) => (plan.prompts || []).find((p) => String(p.n) === String(n)) || null;

  const Panel = {
    rellenar, partes, datosBatch, comando, carpeta, valorPaso, pasoActual, aLaVez, chip, avisosRutas, urlFichero, estadoDesdeTexto,
    buscarEncontrado, aplicarDatos, datosHerramienta, numerosBatch, pasosDe, buscarPrompt
  };
  if (typeof window !== 'undefined') window.Panel = Panel;
  if (typeof module !== 'undefined' && module.exports) module.exports = Panel;

  // ---------- Pintado ----------

  if (typeof document === 'undefined') return;

  const PLAN_VACIO = { fecha: '?', prompts: [], pasos: {}, porDefecto: [] };
  const plan = window.PLAN || PLAN_VACIO;
  const DATOS = window.DATOS && Array.isArray(window.DATOS.batches) ? window.DATOS : null;   // panel-datos.js: lo que ya sabe la herramienta
  const $ = (id) => document.getElementById(id);
  const extras = {};   // job y caso de «Un caso», por batch; no se guardan
  const mensajes = {}; // «Hecho. Mándame la foto.», por batch; no se guarda
  const refs = {};     // trozos del formulario que se repintan al escribir
  let sinGuardar = false;
  let g = cargar();

  // h('div', {class: 'x', onclick: f}, hijos...): crea un nodo; los textos entran como nodos de texto.
  function h(etiqueta, props, ...hijos) {
    const el = document.createElement(etiqueta);
    Object.keys(props || {}).forEach((k) => {
      const v = props[k];
      if (v == null || v === false) return;
      if (k === 'class') el.className = v;
      else if (k.startsWith('on')) el.addEventListener(k.slice(2), v);
      else if (k === 'value' || k === 'checked' || k === 'disabled') el[k] = v;
      else el.setAttribute(k, v);
    });
    hijos.flat(Infinity).forEach((c) => { if (c != null && c !== false) el.append(c); });
    return el;
  }

  function btn(etiqueta, o) {
    return h('button', {
      type: 'button', class: 'btn' + (o.clase ? ' ' + o.clase : ''), 'data-clave': o.clave, 'data-etiqueta': etiqueta,
      disabled: o.disabled, title: o.title, onclick: (e) => { e.stopPropagation(); o.alClic(); }
    }, etiqueta);
  }

  // ---- Lo guardado ----

  function cargar() {
    const vacio = { sel: '', batches: {}, estado: {} };
    try { return estadoDesdeTexto(localStorage.getItem(CLAVE)) || vacio; } catch (e) { return vacio; }
  }
  function guardar() {
    try { localStorage.setItem(CLAVE, JSON.stringify(g)); } catch (e) { sinGuardar = true; }
  }
  const batchDe = (n) => g.batches[n] || {};
  const estadoDe = (n) => g.estado[n] || {};
  function escribirCampo(n, k, v) { (g.batches[n] = g.batches[n] || {})[k] = v; guardar(); }
  function poner(n, id, valor) { (g.estado[n] = g.estado[n] || {})[id] = valor; mensajes[n] = ''; guardar(); }
  function seleccionado() {
    const ns = numerosBatch(plan, g);
    return ns.includes(g.sel) ? g.sel : (ns[0] || '');
  }

  // ---- Copiar ----

  function copiar(t) {
    const alternativa = () => {
      try {
        const area = h('textarea', { style: 'position:fixed;opacity:0' });
        area.value = t;
        document.body.append(area);
        area.select();
        const ok = document.execCommand('copy');
        area.remove();
        return ok;
      } catch (e) { return false; }
    };
    if (navigator.clipboard && navigator.clipboard.writeText) return navigator.clipboard.writeText(t).then(() => true, alternativa);
    return Promise.resolve(alternativa());
  }

  function marcarCopiado(claveBoton) {
    const botones = [...document.querySelectorAll('[data-clave]')].filter((b) => b.dataset.clave === claveBoton);
    botones.forEach((b) => { b.textContent = 'Copiado'; });
    setTimeout(() => botones.forEach((b) => { b.textContent = b.dataset.etiqueta; }), 1500);
  }

  // Copia; despues (si lo hay) cambia el estado y repinta; el botón dice «Copiado» 1,5 s. Si no se puede copiar: cuadro a mano.
  function copiarYMarcar(t, claveBoton, despues) {
    copiar(t).then((ok) => {
      if (despues) despues();
      if (ok) marcarCopiado(claveBoton); else cuadroManual(t);
    });
  }

  function abrirDialogo(titulo, ...contenido) {
    const d = $('dlg');
    d.replaceChildren(h('div', { class: 'dlg-cab' }, h('h3', {}, titulo), btn('Cerrar', { alClic: () => d.close() })), ...contenido);
    if (!d.open) d.showModal();
  }

  function cuadroManual(t) {
    const area = h('textarea', { class: 'manual', readonly: '' });
    area.value = t;
    abrirDialogo('Copiar a mano', h('p', { class: 'nota' }, 'Pulsa Ctrl+C.'), area);
    area.focus();
    area.select();
  }

  // ---- Piezas de la pantalla ----

  function rotulo(p) {
    if (p.tipo === 'prompt') {
      const pr = buscarPrompt(plan, p.prompt);
      return p.prompt + ' ' + (pr ? pr.titulo : '(no está en el plan)');
    }
    return p.tipo === 'comando' ? ETIQUETAS_COMANDO[p.comando] || p.comando : p.texto || 'Espera';
  }

  // El rotulo como nodos: el número del prompt va en su chapa azul.
  function titulo(p) {
    if (p.tipo !== 'prompt') return [rotulo(p)];
    return [h('span', { class: 'nprompt' }, p.prompt), rotulo(p).slice(String(p.prompt).length)];
  }

  function dondeDe(p) {
    const pr = p.tipo === 'prompt' ? buscarPrompt(plan, p.prompt) : null;
    return p.donde || (pr && pr.donde) || '';
  }

  // Lo que se copia de un paso de prompt o de comando (null si es de espera).
  function textoPaso(n, p) {
    if (p.tipo === 'comando') return comando(p.comando, batchDe(n), extras[n]);
    if (p.tipo !== 'prompt') return null;
    const pr = buscarPrompt(plan, p.prompt);
    return pr ? { texto: rellenar(pr.texto, batchDe(n)).texto, motivo: '' } : { texto: '', motivo: 'El prompt ' + p.prompt + ' no está en el plan' };
  }

  // Copiar un paso lo pone «en curso» si estaba pendiente.
  function botonCopiar(n, p, etiqueta, claveBoton, clase) {
    const t = textoPaso(n, p);
    return btn(etiqueta, {
      clave: claveBoton, clase, disabled: !t.texto, title: t.motivo,
      alClic: () => copiarYMarcar(t.texto, claveBoton, () => {
        if (valorPaso(p, estadoDe(n)) === 'pendiente') poner(n, p.id, 'curso');
        refrescar();
      })
    });
  }

  function cambiar(n, id, valor, mensaje) {
    poner(n, id, valor);
    if (mensaje) mensajes[n] = mensaje;
    refrescar();
  }

  function enlace(etiqueta, ruta) {
    return h('a', { href: urlFichero(ruta), target: '_blank', rel: 'noopener', onclick: (e) => e.stopPropagation() }, etiqueta);
  }

  // ---- Tablero ----

  function bloqueAhora(n, pasos, est) {
    const p = pasoActual(pasos, est);
    if (!p) return h('div', { class: 'sig' }, h('span', { class: 'eyebrow' }, 'Ahora'), h('span', { class: 't' }, 'Nada pendiente.'));
    const curso = valorPaso(p, est) === 'curso';
    const t = textoPaso(n, p);
    const donde = dondeDe(p);
    const claveBoton = 'ahora-' + n;
    const botones = [];
    if (p.tipo === 'espera') {
      botones.push(btn('Ya me lo has dicho', { alClic: () => cambiar(n, p.id, 'hecho') }));
    } else if (curso) {
      botones.push(btn('Ha acabado', { alClic: () => cambiar(n, p.id, 'hecho', 'Hecho. Mándame la foto.') }));
      botones.push(botonCopiar(n, p, 'Copiar otra vez', claveBoton));
    } else {
      botones.push(botonCopiar(n, p, p.tipo === 'prompt' ? 'Copiar prompt' : 'Copiar comando', claveBoton, 'pri'));
      if (p.tipo === 'prompt' && carpeta(donde, batchDe(n))) {
        botones.push(btn('Copiar carpeta', { clave: 'carpeta-' + n, alClic: () => copiarYMarcar(carpeta(donde, batchDe(n)), 'carpeta-' + n) }));
      }
    }
    if (p.opcional) botones.push(btn('Saltar', { alClic: () => cambiar(n, p.id, 'saltado') }));
    return h('div', { class: 'sig' },
      h('span', { class: 'eyebrow' }, 'Ahora'),
      h('span', { class: 't' }, titulo(p)),
      donde ? h('span', { class: 'donde' }, 'en ', h('b', {}, DONDE_TEXTO[donde] || donde)) : null,
      t && !t.texto ? h('span', { class: 'motivo' }, t.motivo) : null,
      h('div', { class: 'fila' }, botones));
  }

  function lineaALaVez(n, p) {
    const donde = dondeDe(p);
    return h('div', { class: 'alavez' },
      p.tipo === 'prompt' ? h('span', { class: 'nprompt' }, p.prompt) : rotulo(p),
      (DONDE_CORTO[donde] ? DONDE_CORTO[donde] + ', ' : '') + 'a la vez',
      p.tipo === 'espera' ? null : botonCopiar(n, p, 'Copiar', 'alavez-' + n + '-' + p.id, 'peq'),
      h('input', {
        type: 'checkbox', title: 'Hecho', 'aria-label': 'Hecho', onclick: (e) => e.stopPropagation(),
        onchange: (e) => cambiar(n, p.id, e.target.checked ? 'hecho' : 'pendiente')
      }));
  }

  function tarjeta(n, elegida) {
    const b = batchDe(n);
    const pasos = pasosDe(plan, n);
    const est = estadoDe(n);
    const etiqueta = chip(pasos, est);
    const actual = pasoActual(pasos, est);
    const datos = datosBatch(b).ruta;
    const cm = campo(b, 'configmap');
    const encontrado = buscarEncontrado(b, DATOS);
    return h('article', { class: 'card bt' + (elegida ? ' sel' : ''), tabindex: '0', onclick: () => elegir(n), onkeydown: (e) => { if (e.key === 'Enter' && e.target === e.currentTarget) elegir(n); } },
      h('div', { class: 'cab' }, h('span', { class: 'eyebrow' }, 'Batch ' + n), h('span', { class: 'chip ' + CLASE_CHIP[etiqueta] }, etiqueta)),
      h('h2', { class: campo(b, 'nombre') ? '' : 'sinnombre' }, campo(b, 'nombre') || 'Sin nombre'),
      encontrado ? h('div', { class: 'nota carpeta' }, encontrado.nombre) : null,
      h('div', { class: 'puntos' }, pasos.filter((p) => !p.aLaVez).map((p) => {
        const v = valorPaso(p, est);
        return h('i', { class: v === 'hecho' ? 'si' : v === 'saltado' ? 'salt' : p === actual ? 'ahora' : '', title: rotulo(p) });
      })),
      mensajes[n] ? h('div', { class: 'foto' }, mensajes[n]) : null,
      bloqueAhora(n, pasos, est),
      aLaVez(pasos, est).map((p) => lineaALaVez(n, p)),
      encontrado ? h('div', { class: 'nota herramienta' }, 'Herramienta: ' + (texto(encontrado.punto) || '—')) : null,
      datos || cm ? h('div', { class: 'enlaces' }, datos ? enlace('Informe', sinBarra(datos) + '\\index.html') : null, cm ? enlace('PENDIENTE.md', sinBarra(cm) + '\\PENDIENTE.md') : null) : null);
  }

  function pintarTablero() {
    const ns = numerosBatch(plan, g);
    const sel = seleccionado();
    $('tablero').replaceChildren(...(ns.length ? ns.map((n) => tarjeta(n, n === sel)) : [h('p', { class: 'nota' }, 'Aún no hay ningún batch. Pulsa «+ Batch».')]));
    $('detalle').hidden = !ns.length;
  }

  // ---- Detalle: carpetas ----

  // Con DATOS, un desplegable con los batch que ha encontrado la herramienta: al elegir uno, sus carpetas pasan a este batch y se guardan.
  function selectorDatos(n) {
    if (!DATOS) return h('span', { class: 'nota' }, 'Para rellenarlo solo: .\\donde-estoy.ps1 -Panel y recarga esta página.');
    const lista = DATOS.batches;
    return h('div', { class: 'campo' },
      h('label', {}, 'Rellenar con un batch encontrado'),
      h('select', {
        disabled: !lista.length, 'aria-label': 'Rellenar con un batch encontrado',
        onchange: (e) => {
          if (!lista[e.target.value]) return;
          g.batches[n] = aplicarDatos(batchDe(n), lista[e.target.value]);
          guardar();
          pintar();
        }
      }, h('option', { value: '' }, lista.length ? 'Elige uno…' : 'La herramienta no ha encontrado ninguno'), lista.map((e, i) => h('option', { value: String(i) }, texto(e.nombre) || 'Sin nombre'))));
  }

  function pintarCarpetas() {
    const n = seleccionado();
    if (!n) return;
    const b = batchDe(n);
    const caja = (k, etiqueta, ejemplo, extra) => {
      const input = h('input', {
        type: 'text', value: b[k] || '', placeholder: ejemplo, spellcheck: 'false', autocomplete: 'off',
        oninput: (e) => { escribirCampo(n, k, e.target.value); refrescar(); }
      });
      if (k === 'datos') refs.inputDatos = input;
      return h('div', { class: 'campo' }, h('label', {}, etiqueta), input, extra);
    };
    refs.titulo = h('h3', {});
    refs.rescate = h('span', { class: 'deriv' });
    refs.datos = h('span', { class: 'deriv' });
    refs.avisos = h('div', { class: 'avisos' });
    $('col-carpetas').replaceChildren(refs.titulo,
      h('div', { class: 'form' },
        selectorDatos(n),
        caja('nombre', 'Nombre del batch', 'Pedidos'),
        caja('original', 'Original (-Legacy)', 'C:\\trabajo\\originales\\pedidos'),
        caja('migrado', 'Migrado (-Migrado)', 'C:\\trabajo\\migrados\\batch-pedidos', refs.rescate),
        caja('inventario', 'Inventario (-Inventario)', 'C:\\trabajo\\inventarios\\pedidos'),
        caja('jdk', 'JDK del original (-JavaLegacy, puede ir vacío: la herramienta usa el que guardó el batch)', 'C:\\Java\\jdk8'),
        caja('configmap', 'Repo de configmap', 'C:\\trabajo\\migrados\\cm-batch-pedidos'),
        caja('datos', 'Carpeta de datos (migracion-…)', '', refs.datos),
        refs.avisos,
        h('span', { class: 'nota' }, 'Se guarda solo en este navegador. No va a git.'),
        sinGuardar ? h('span', { class: 'aviso' }, 'Este navegador no deja guardar: al recargar se pierde. Haz una copia de seguridad.') : null));
    pintarDeriv();
  }

  // Lo que se deduce de lo escrito; se repinta en cada tecla sin tocar los campos.
  function pintarDeriv() {
    const n = seleccionado();
    if (!n || !refs.titulo) return;
    const b = batchDe(n);
    const datos = datosBatch(b);
    refs.titulo.textContent = (campo(b, 'nombre') || 'Batch ' + n) + ' · sus carpetas';
    refs.rescate.textContent = campo(b, 'migrado') ? 'Rescate: ' + carpeta('rescate', b) : '';
    refs.datos.textContent = !datos.ruta ? '' : datos.supuesto ? 'Supuesto: ' + datos.ruta + '. Escribe la carpeta si es otra.' : 'Datos: ' + datos.ruta;
    refs.inputDatos.placeholder = datos.supuesto ? datos.ruta : '<migrado>\\migracion-<carpeta>';
    refs.avisos.replaceChildren(...avisosRutas(g.batches).filter((a) => a.batches.includes(n)).map((a) => h('div', { class: 'aviso' }, a.texto)));
  }

  // ---- Detalle: pasos ----

  function filaPaso(n, p, est, actual) {
    const v = valorPaso(p, est);
    const cerrado = v === 'hecho' || v === 'saltado';
    const donde = dondeDe(p);
    const detalle = [p.tipo === 'prompt' && donde ? 'en ' + (DONDE_TEXTO[donde] || donde) : '', p.aLaVez ? 'a la vez' : '', p.opcional ? 'opcional' : '',
      v === 'saltado' ? 'saltado' : v === 'curso' ? 'en marcha' : '', p.nota || ''].filter(Boolean).join(' · ');
    const claseCaja = v === 'hecho' ? ' si' : v === 'saltado' ? ' salt' : v === 'curso' || p === actual ? ' ahora' : '';
    return h('div', { class: 'paso' + (cerrado ? ' hecho' : '') },
      h('button', {
        type: 'button', class: 'caja' + claseCaja, title: cerrado ? 'Deshacer' : 'Marcar como hecho', 'aria-label': cerrado ? 'Deshacer' : 'Marcar como hecho',
        onclick: () => cambiar(n, p.id, cerrado ? 'pendiente' : 'hecho')
      }, v === 'hecho' ? '✓' : v === 'saltado' ? '–' : ''),
      h('div', {}, h('div', { class: 't' }, titulo(p)), detalle ? h('div', { class: 'd' }, detalle) : null),
      h('div', { class: 'acciones' },
        p.tipo === 'espera' ? null : botonCopiar(n, p, 'Copiar', 'paso-' + n + '-' + p.id, p === actual && !cerrado ? 'pri' : ''),
        cerrado ? btn('Deshacer', { alClic: () => cambiar(n, p.id, 'pendiente') }) : null));
  }

  // El prompt actual relleno: lo puesto en amarillo, lo que falta en rojo.
  function vistaPrevia(n, pasos, est, actual) {
    const paso = actual && actual.tipo === 'prompt' ? actual : pasos.find((p) => p.tipo === 'prompt' && sinHacer(p, est));
    const pr = paso && buscarPrompt(plan, paso.prompt);
    if (!pr) return null;
    const faltan = rellenar(pr.texto, batchDe(n)).faltan;
    return h('div', { class: 'vista' },
      h('div', { class: 'eyebrow' }, 'Vista previa · prompt ' + paso.prompt),
      h('div', { class: 'prev' }, partes(pr.texto, batchDe(n)).map((x) => (x.tipo === 'texto' ? x.t : h('span', { class: x.tipo === 'relleno' ? 'relleno' : 'falta' }, x.t)))),
      faltan.length ? h('div', { class: 'aviso' }, 'Faltan por rellenar: ' + faltan.join(' ')) : null);
  }

  function pintarPasos() {
    const n = seleccionado();
    if (!n) return;
    const pasos = pasosDe(plan, n);
    const est = estadoDe(n);
    const actual = pasoActual(pasos, est);
    $('col-pasos').replaceChildren(h('h3', {}, 'Pasos'), ...pasos.map((p) => filaPaso(n, p, est, actual)), ...[vistaPrevia(n, pasos, est, actual)].filter(Boolean));
  }

  // ---- Detalle: comandos ----

  const conMarcas = (t) => t.split(/(<(?:job|caso)>)/).map((x) => (/^<(job|caso)>$/.test(x) ? h('span', { class: 'falta' }, x) : x));

  function filaComando(n, tipo) {
    const t = comando(tipo, batchDe(n), extras[n]);
    const claveBoton = 'cmd-' + tipo;
    return h('div', { class: 'cmd' + (t.texto ? '' : ' vacio') },
      h('span', { class: 'lbl' }, ETIQUETAS_COMANDO[tipo]),
      h('code', { title: t.texto || t.motivo }, t.texto ? conMarcas(t.texto) : t.motivo),
      btn('Copiar', { clave: claveBoton, disabled: !t.texto, alClic: () => copiarYMarcar(t.texto, claveBoton) }));
  }

  // «Un caso» lleva dos campos cortos; al escribir solo se rehace su fila, para no perder el cursor.
  function grupoCaso(n) {
    const grupo = h('div', { class: 'grupo' }, filaComando(n, 'caso'));
    const entrada = (k) => h('input', {
      type: 'text', value: (extras[n] || {})[k] || '', placeholder: k, spellcheck: 'false', 'aria-label': k,
      oninput: (e) => {
        extras[n] = Object.assign({}, extras[n], { [k]: e.target.value });
        grupo.firstChild.replaceWith(filaComando(n, 'caso'));
        pintarTablero();
        pintarPasos();
      }
    });
    grupo.append(h('div', { class: 'casos' }, entrada('job'), entrada('caso')));
    return grupo;
  }

  function pintarComandos() {
    const n = seleccionado();
    if (!n) return;
    $('col-comandos').replaceChildren(h('h3', {}, 'Comandos'),
      h('div', { class: 'cmds' }, ['pasada', 'prueba', 'cierre', 'configmap'].map((t) => filaComando(n, t)), grupoCaso(n), filaComando(n, 'donde')),
      h('span', { class: 'nota' }, '-Legacy y -Migrado salen siempre del mismo batch.'));
  }

  // ---- Detalle: segun la herramienta ----

  function pintarHerramienta() {
    const n = seleccionado();
    if (!n) return;
    const encontrado = buscarEncontrado(batchDe(n), DATOS);
    const titulo = h('h3', {}, 'Según la herramienta', DATOS ? h('span', { class: 'nota' }, ' · datos del ' + texto(DATOS.fecha)) : null);
    if (!encontrado) {
      $('col-herramienta').replaceChildren(titulo, h('p', { class: 'nota' }, 'No está en los datos de la herramienta: lanza .\\donde-estoy.ps1 -Panel.'));
      return;
    }
    const d = datosHerramienta(encontrado);
    $('col-herramienta').replaceChildren(titulo,
      h('div', { class: 'herr' }, d.filas.map(([etiqueta, valor]) => h('div', { class: 'dato' }, h('span', { class: 'eyebrow' }, etiqueta), h('span', { class: 'v' }, valor)))),
      h('div', { class: 'siguiente' },
        h('span', { class: 'eyebrow' }, 'Siguiente paso'),
        h('span', { class: 'v' }, d.siguiente),
        d.comando ? h('div', { class: 'cmd' }, h('code', {}, d.comando), btn('Copiar', { clave: 'herr-' + n, alClic: () => copiarYMarcar(d.comando, 'herr-' + n) })) : null));
  }

  // ---- Cabecera ----

  function dialogoPrompts() {
    const n = seleccionado();
    const b = batchDe(n);
    abrirDialogo('Todos los prompts',
      h('p', { class: 'nota' }, n ? 'Rellenos con el batch ' + n + ' (' + (campo(b, 'nombre') || 'Sin nombre') + '). Elige otro batch en el tablero para cambiarlo.' : 'No hay batch: se copian con las marcas sin rellenar.'),
      h('div', { class: 'lista' }, plan.prompts.map((pr) => {
        const claveBoton = 'todos-' + pr.n;
        return h('div', { class: 'pr' },
          h('div', {}, h('div', { class: 't' }, h('span', { class: 'nprompt' }, pr.n), ' ' + pr.titulo), h('div', { class: 'd' }, 'en ' + (DONDE_TEXTO[pr.donde] || pr.donde))),
          btn('Copiar', { clave: claveBoton, alClic: () => copiarYMarcar(rellenar(pr.texto, b).texto, claveBoton) }));
      })));
  }

  function copiaDeSeguridad() {
    const json = JSON.stringify(g);
    copiar(json).then((ok) => {
      const area = h('textarea', { class: 'manual' });
      area.value = json;
      const error = h('p', { class: 'aviso', hidden: '' });
      abrirDialogo('Copia de seguridad',
        h('p', { class: 'nota' }, (ok ? 'Copiado al portapapeles. ' : 'Pulsa Ctrl+C. ') + 'Para recuperar una copia, pégala encima y pulsa «Recuperar».'),
        area, error,
        h('div', { class: 'fila' }, btn('Recuperar', {
          clase: 'pri',
          alClic: () => {
            const recuperado = estadoDesdeTexto(area.value);
            error.hidden = !!recuperado;
            error.textContent = recuperado ? '' : 'Eso no es una copia válida.';
            if (!recuperado) return;
            g = recuperado;
            guardar();
            $('dlg').close();
            pintar();
          }
        })));
      area.focus();
      area.select();
    });
  }

  function nuevoBatch() {
    const ns = numerosBatch(plan, g).map(Number);
    const n = String((ns.length ? Math.max(...ns) : 0) + 1);
    g.batches[n] = {};
    g.sel = n;
    guardar();
    pintar();
  }

  function elegir(n) {
    if (n === g.sel) return;
    g.sel = n;
    guardar();
    pintar();
  }

  // Repinta todo menos el formulario (para no perder el cursor mientras se escribe).
  function refrescar() {
    pintarTablero();
    pintarPasos();
    pintarComandos();
    pintarHerramienta();
    pintarDeriv();
  }

  function pintar() {
    pintarCarpetas();
    refrescar();
  }

  $('fecha').textContent = plan.fecha;
  $('datos-herramienta').textContent = DATOS ? 'Datos de la herramienta: ' + texto(DATOS.fecha) : 'sin datos de la herramienta';
  $('aviso-plan').hidden = plan !== PLAN_VACIO;
  $('b-prompts').addEventListener('click', dialogoPrompts);
  $('b-batch').addEventListener('click', nuevoBatch);
  $('b-copia').addEventListener('click', copiaDeSeguridad);
  pintar();
})();
