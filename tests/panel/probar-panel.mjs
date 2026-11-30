// Tests de las funciones puras de panel.js. Se corren con:
//   node --test tests/panel/probar-panel.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import { readFileSync } from 'node:fs';
import vm from 'node:vm';

const require = createRequire(import.meta.url);
const Panel = require('../../panel.js');

// Un batch completo con rutas de Windows con espacios.
const B = {
  nombre: 'Avisos',
  original: 'C:\\trabajo\\originales\\avisos java8',
  migrado: 'C:\\trabajo\\migrados\\batch-avisos',
  inventario: 'C:\\trabajo\\inventarios\\avisos',
  jdk: 'C:\\Java\\jdk8u402',
  configmap: 'C:\\trabajo\\migrados\\cm-batch-avisos',
  datos: ''
};
const sin = (campos) => ({ ...B, ...campos });

function cargarPlan() {
  const ventana = {};
  vm.runInNewContext(readFileSync(new URL('./plan-prueba.js', import.meta.url), 'utf8'), { window: ventana });
  return ventana.PLAN;
}

// ---- rellenar ----

test('rellenar cambia las seis marcas', () => {
  const t = '<original>|<migrado>|<inventario>|<configmap>|<jdk>|<batch>';
  const r = Panel.rellenar(t, sin({ datos: 'C:\\x\\migracion-avisos-xl' }));
  assert.equal(r.texto, [B.original, B.migrado, B.inventario, B.configmap, B.jdk, 'avisos-xl'].join('|'));
  assert.deepEqual(r.faltan, []);
});

test('rellenar deja <PENDIENTE>, <job>, <caso> y <fichero> como estan', () => {
  const t = 'x <PENDIENTE> <job> <caso> <fichero> <otra cosa> y <Migrado>';
  const r = Panel.rellenar(t, B);
  assert.equal(r.texto, t);
  assert.deepEqual(r.faltan, []);
});

test('rellenar: un campo vacio deja su marca y sale en la lista de las que faltan', () => {
  const r = Panel.rellenar('a <inventario> b <jdk> c <inventario>', sin({ inventario: '', jdk: '   ' }));
  assert.equal(r.texto, 'a <inventario> b <jdk> c <inventario>');
  assert.deepEqual(r.faltan, ['<inventario>', '<jdk>']);
});

test('rellenar: una ruta con barras y espacios queda tal cual', () => {
  const r = Panel.rellenar('en <original>.', B);
  assert.equal(r.texto, 'en C:\\trabajo\\originales\\avisos java8.');
});

test('rellenar: <batch> sale de datos sin migracion-, o del supuesto si datos esta vacio', () => {
  assert.equal(Panel.rellenar('<batch>', sin({ datos: 'D:\\m\\migracion-pedidos' })).texto, 'pedidos');
  assert.equal(Panel.rellenar('<batch>', B).texto, 'batch-avisos');
  assert.equal(Panel.rellenar('<batch>', sin({ migrado: '', datos: '' })).texto, '<batch>');
});

test('partes separa lo puesto, lo que falta y el texto', () => {
  const p = Panel.partes('en <migrado> y <inventario>.', sin({ inventario: '' }));
  assert.deepEqual(p, [
    { t: 'en ', tipo: 'texto' },
    { t: B.migrado, tipo: 'relleno' },
    { t: ' y ', tipo: 'texto' },
    { t: '<inventario>', tipo: 'falta' },
    { t: '.', tipo: 'texto' }
  ]);
});

test('datosBatch: lo escrito manda; si no, es un supuesto con el nombre de la carpeta del migrado', () => {
  assert.deepEqual(Panel.datosBatch(sin({ datos: 'D:\\m\\migracion-otro' })), { ruta: 'D:\\m\\migracion-otro', supuesto: false });
  assert.deepEqual(Panel.datosBatch(B), { ruta: B.migrado + '\\migracion-batch-avisos', supuesto: true });
  assert.deepEqual(Panel.datosBatch(sin({ migrado: B.migrado + '\\' })), { ruta: B.migrado + '\\migracion-batch-avisos', supuesto: true });
  assert.deepEqual(Panel.datosBatch(sin({ migrado: '' })), { ruta: '', supuesto: false });
});

// ---- comando ----

const O = '"' + B.original + '"';
const M = '"' + B.migrado + '"';

test('comando pasada: con y sin JDK', () => {
  assert.equal(Panel.comando('pasada', B).texto, `.\\migracion.ps1 -Legacy ${O} -Migrado ${M} -JavaLegacy "${B.jdk}"`);
  assert.equal(Panel.comando('pasada', sin({ jdk: '' })).texto, `.\\migracion.ps1 -Legacy ${O} -Migrado ${M}`);
});

test('comando prueba: con y sin JDK', () => {
  assert.equal(Panel.comando('prueba', B).texto, `.\\prueba-local.ps1 -Legacy ${O} -Migrado ${M} -JavaLegacy "${B.jdk}"`);
  assert.equal(Panel.comando('prueba', sin({ jdk: '' })).texto, `.\\prueba-local.ps1 -Legacy ${O} -Migrado ${M}`);
});

test('comando cierre', () => {
  assert.equal(Panel.comando('cierre', B).texto, `.\\migracion.ps1 -Legacy ${O} -Migrado ${M} -Cierre`);
  assert.equal(Panel.comando('cierre', sin({ jdk: '', inventario: '' })).texto, `.\\migracion.ps1 -Legacy ${O} -Migrado ${M} -Cierre`);
});

test('comando configmap: con y sin inventario', () => {
  assert.equal(Panel.comando('configmap', B).texto, `.\\migracion.ps1 -Legacy ${O} -Migrado ${M} -ConfigMap -Inventario "${B.inventario}"`);
  assert.equal(Panel.comando('configmap', sin({ inventario: '' })).texto, `.\\migracion.ps1 -Legacy ${O} -Migrado ${M} -ConfigMap`);
});

test('comando caso: con job y caso, y sin ellos deja las marcas', () => {
  assert.equal(Panel.comando('caso', B, { job: 'avisosJob', caso: 'caso-01' }).texto,
    `.\\prueba-local.ps1 -Legacy ${O} -Migrado ${M} -Job avisosJob -Caso caso-01`);
  assert.equal(Panel.comando('caso', B).texto, `.\\prueba-local.ps1 -Legacy ${O} -Migrado ${M} -Job <job> -Caso <caso>`);
  assert.equal(Panel.comando('caso', B, { job: 'j', caso: '  ' }).texto, `.\\prueba-local.ps1 -Legacy ${O} -Migrado ${M} -Job j -Caso <caso>`);
});

test('comando donde', () => {
  assert.equal(Panel.comando('donde', B).texto, `.\\donde-estoy.ps1 -Migrado ${M}`);
});

test('comando: sin original o sin migrado devuelve vacio y el motivo, en los seis tipos', () => {
  for (const tipo of ['pasada', 'prueba', 'cierre', 'configmap', 'caso', 'donde']) {
    const a = Panel.comando(tipo, sin({ original: '' }));
    assert.equal(a.texto, '', tipo);
    assert.match(a.motivo, /original/i, tipo);
    const b = Panel.comando(tipo, sin({ migrado: '  ' }));
    assert.equal(b.texto, '', tipo);
    assert.match(b.motivo, /migrado/i, tipo);
    assert.equal(Panel.comando(tipo, B).motivo, '', tipo);
  }
});

test('comando: -Legacy y -Migrado salen siempre del mismo batch', () => {
  const otro = { original: 'C:\\otros\\orig', migrado: 'C:\\otros\\mig', jdk: '', inventario: '', configmap: '', datos: '' };
  for (const tipo of ['pasada', 'prueba', 'cierre', 'configmap', 'caso']) {
    const a = Panel.comando(tipo, B).texto;
    const b = Panel.comando(tipo, otro).texto;
    assert.ok(a.includes(B.original) && a.includes(B.migrado) && !a.includes('otros'), tipo);
    assert.ok(b.includes(otro.original) && b.includes(otro.migrado) && !b.includes('trabajo'), tipo);
  }
});

test('comando: un tipo desconocido no da comando', () => {
  assert.equal(Panel.comando('nada', B).texto, '');
});

// ---- carpeta ----

test('carpeta: los cuatro valores de donde', () => {
  assert.equal(Panel.carpeta('rescate', B), B.migrado + '-rescate');
  assert.equal(Panel.carpeta('migrado', B), B.migrado);
  assert.equal(Panel.carpeta('configmap', B), B.configmap);
  assert.equal(Panel.carpeta('ventana', B), '');
});

test('carpeta: sin ruta devuelve vacio y rescate no duplica la barra final', () => {
  assert.equal(Panel.carpeta('rescate', sin({ migrado: '' })), '');
  assert.equal(Panel.carpeta('configmap', sin({ configmap: '' })), '');
  assert.equal(Panel.carpeta('rescate', sin({ migrado: B.migrado + '\\' })), B.migrado + '-rescate');
  assert.equal(Panel.carpeta('otra', B), '');
});

// ---- pasoActual, aLaVez, chip ----

const P = [
  { id: 'a', tipo: 'comando', comando: 'cierre', hecho: true },
  { id: 'b', tipo: 'prompt', prompt: '61' },
  { id: 'c', tipo: 'comando', comando: 'prueba', opcional: true },
  { id: 'd', tipo: 'prompt', prompt: '62', aLaVez: true },
  { id: 'e', tipo: 'espera', texto: 'Push' }
];
const ids = (l) => l.map((p) => p.id);

test('pasoActual: salta los hechos del plan y devuelve el primero sin aLaVez', () => {
  assert.equal(Panel.pasoActual(P, {}).id, 'b');
});

test('pasoActual: los hechos del estado y los saltados cuentan', () => {
  assert.equal(Panel.pasoActual(P, { b: 'hecho' }).id, 'c');
  assert.equal(Panel.pasoActual(P, { b: 'hecho', c: 'saltado' }).id, 'e');
  assert.equal(Panel.pasoActual(P, { b: 'curso' }).id, 'b');
});

test('pasoActual: el estado puede deshacer un hecho del plan', () => {
  assert.equal(Panel.valorPaso(P[0], {}), 'hecho');
  assert.equal(Panel.valorPaso(P[0], { a: 'pendiente' }), 'pendiente');
  assert.equal(Panel.pasoActual(P, { a: 'pendiente' }).id, 'a');
});

test('pasoActual con todo hecho no devuelve nada', () => {
  assert.equal(Panel.pasoActual(P, { b: 'hecho', c: 'saltado', d: 'hecho', e: 'hecho' }), null);
});

test('aLaVez devuelve solo los aLaVez sin hacer ni saltar', () => {
  assert.deepEqual(ids(Panel.aLaVez(P, {})), ['d']);
  assert.deepEqual(ids(Panel.aLaVez(P, { d: 'curso' })), ['d']);
  assert.deepEqual(ids(Panel.aLaVez(P, { d: 'hecho' })), []);
  assert.deepEqual(ids(Panel.aLaVez(P, { d: 'saltado' })), []);
  const conPlan = [{ id: 'x', tipo: 'prompt', prompt: '1', aLaVez: true, hecho: true }];
  assert.deepEqual(Panel.aLaVez(conPlan, {}), []);
});

test('chip: Siguiente, En marcha, Espera mi aviso y Terminado', () => {
  assert.equal(Panel.chip(P, {}), 'Siguiente');
  assert.equal(Panel.chip(P, { b: 'curso' }), 'En marcha');
  assert.equal(Panel.chip(P, { b: 'hecho', c: 'saltado' }), 'Espera mi aviso');
  assert.equal(Panel.chip(P, { b: 'hecho', c: 'hecho', d: 'hecho', e: 'hecho' }), 'Terminado');
});

test('chip: un aLaVez pendiente no deja el batch en Terminado', () => {
  assert.equal(Panel.chip(P, { b: 'hecho', c: 'hecho', e: 'hecho' }), 'Siguiente');
});

test('chip: lo hecho en el plan y lo hecho en el estado cuentan igual', () => {
  const plan = P.map((p) => ({ ...p, hecho: true }));
  assert.equal(Panel.chip(plan, {}), 'Terminado');
  assert.equal(Panel.chip(plan, { e: 'pendiente' }), 'Espera mi aviso');
  assert.equal(Panel.chip([], {}), 'Terminado');
});

test('chip con el plan de prueba, batch por batch', () => {
  const plan = cargarPlan();
  assert.equal(Panel.chip(Panel.pasosDe(plan, '3'), {}), 'Siguiente');
  assert.equal(Panel.chip(Panel.pasosDe(plan, '3'), { p61: 'curso' }), 'En marcha');
  assert.equal(Panel.chip(Panel.pasosDe(plan, '3'), { p61: 'hecho', 'prueba-2': 'saltado' }), 'Espera mi aviso');
  assert.equal(Panel.pasoActual(Panel.pasosDe(plan, '1'), {}).id, 'p59');
  assert.equal(Panel.pasoActual(Panel.pasosDe(plan, '2'), {}).id, 'pasada');
});

// ---- avisosRutas ----

const bien = {
  '1': { original: 'C:\\a\\orig1', migrado: 'C:\\a\\mig1', inventario: 'C:\\a\\inv1', jdk: 'C:\\Java\\jdk8', configmap: 'C:\\a\\cm1', datos: '' },
  '2': { original: '\\\\servidor\\a\\orig2', migrado: 'D:\\a\\mig2', inventario: '', jdk: 'C:\\Java\\jdk8', configmap: '', datos: '' }
};

test('avisosRutas: ninguno con rutas buenas (el mismo JDK en dos batch es normal)', () => {
  assert.deepEqual(Panel.avisosRutas(bien), []);
  assert.deepEqual(Panel.avisosRutas({}), []);
});

test('avisosRutas: el migrado acaba en -rescate', () => {
  const a = Panel.avisosRutas({ '1': { ...bien['1'], migrado: 'C:\\a\\mig1-rescate\\' } });
  assert.equal(a.length, 1);
  assert.deepEqual(a[0].batches, ['1']);
  assert.match(a[0].texto, /rescate/);
});

test('avisosRutas: el original es igual que el migrado', () => {
  const a = Panel.avisosRutas({ '1': { ...bien['1'], original: 'c:\\A\\Mig1\\' } });
  assert.equal(a.length, 1);
  assert.deepEqual(a[0].batches, ['1']);
  assert.match(a[0].texto, /original/);
});

test('avisosRutas: la misma carpeta en dos batch avisa a los dos', () => {
  const a = Panel.avisosRutas({ '1': bien['1'], '2': { ...bien['2'], migrado: 'C:\\A\\mig1' } });
  assert.equal(a.length, 1);
  assert.deepEqual(a[0].batches, ['1', '2']);
  assert.match(a[0].texto, /dos batch|otro batch/i);
});

test('avisosRutas: una ruta que no empieza por letra y dos puntos ni por \\\\', () => {
  const a = Panel.avisosRutas({ '1': { ...bien['1'], inventario: 'trabajo/inventario' } });
  assert.equal(a.length, 1);
  assert.deepEqual(a[0].batches, ['1']);
  assert.match(a[0].texto, /trabajo\/inventario/);
});

// ---- urlFichero ----

test('urlFichero: con espacios y con carpeta de red', () => {
  assert.equal(Panel.urlFichero('C:\\a b\\c.html'), 'file:///C:/a%20b/c.html');
  assert.equal(Panel.urlFichero('\\\\servidor\\carpeta\\index.html'), 'file://servidor/carpeta/index.html');
  assert.equal(Panel.urlFichero('C:\\a#b\\c?.html'), 'file:///C:/a%23b/c%3F.html');
});

// ---- los datos de la herramienta (panel-datos.js) ----

// Un batch tal como lo escribe donde-estoy.ps1 -Panel; $cambios pisa campos.
const ENC = {
  nombre: 'batch-avisos',
  migrado: 'C:\\trabajo\\migrados\\batch-avisos',
  original: 'C:\\trabajo\\originales\\avisos',
  jdk: 'C:\\Java\\jdk8u402',
  datos: 'C:\\trabajo\\migrados\\batch-avisos\\migracion-batch-avisos',
  rescate: 'C:\\trabajo\\migrados\\batch-avisos-rescate',
  inventario: 'C:\\trabajo\\inventarios\\avisos',
  configmap: 'C:\\trabajo\\migrados\\cm-batch-avisos',
  punto: 'terminado (18-11-2026 10:00)',
  siguiente: 'Pruebalo en pre.',
  comando: ['git -C "C:\\trabajo\\migrados\\batch-avisos" log --oneline a..b', '.\\migracion.ps1 -Cierre'],
  rama: 'feat/avisos',
  sinJuntar: 3,
  prueba: { commit: '0123456', casos: 12, distintos: 2, sinPreparar: 1 },
  cierre: { hecho: true, sha: '2222222bbbbbbb' },
  cm: { pendientes: 4, sinCommit: ['?? app/nuevo.properties', ' M app/a.properties'], sinPush: 2, ultimo: 'abc1234 config del batch' }
};
const enc = (cambios) => ({ ...ENC, ...cambios });
const DATOS = { fecha: '2026-11-30 15:40', batches: [enc({ nombre: 'otro', migrado: 'C:\\x\\otro' }), ENC] };

test('buscarEncontrado: el batch cuyo migrado es el mismo', () => {
  assert.equal(Panel.buscarEncontrado(B, DATOS), ENC);
  assert.equal(Panel.buscarEncontrado({ migrado: 'C:\\x\\otro' }, DATOS).nombre, 'otro');
});

test('buscarEncontrado: sin mayusculas, sin \\ final y con / como \\', () => {
  assert.equal(Panel.buscarEncontrado(sin({ migrado: 'c:\\TRABAJO\\Migrados\\Batch-Avisos' }), DATOS), ENC);
  assert.equal(Panel.buscarEncontrado(sin({ migrado: 'C:\\trabajo\\migrados\\batch-avisos\\' }), DATOS), ENC);
  assert.equal(Panel.buscarEncontrado(sin({ migrado: 'C:/trabajo/migrados/batch-avisos' }), DATOS), ENC);
  assert.equal(Panel.buscarEncontrado(sin({ migrado: '  C:/trabajo/migrados/batch-avisos/ ' }), DATOS), ENC);
  const conBarras = { batches: [enc({ migrado: 'C:/trabajo/migrados/Batch-Avisos/' })] };
  assert.equal(Panel.buscarEncontrado(B, conBarras), conBarras.batches[0]);
});

test('buscarEncontrado: sin coincidencia, null', () => {
  assert.equal(Panel.buscarEncontrado(sin({ migrado: 'C:\\trabajo\\migrados\\batch-avisos2' }), DATOS), null);
  assert.equal(Panel.buscarEncontrado(sin({ migrado: 'C:\\trabajo\\migrados' }), DATOS), null);
  assert.equal(Panel.buscarEncontrado(sin({ migrado: 'C:\\trabajo\\migrados\\batch-avisos-rescate' }), DATOS), null);
});

test('buscarEncontrado: sin datos, sin lista o sin migrado, null (un migrado vacio no coincide con otro vacio)', () => {
  assert.equal(Panel.buscarEncontrado(B, undefined), null);
  assert.equal(Panel.buscarEncontrado(B, null), null);
  assert.equal(Panel.buscarEncontrado(B, {}), null);
  assert.equal(Panel.buscarEncontrado(B, { batches: [] }), null);
  assert.equal(Panel.buscarEncontrado({}, DATOS), null);
  assert.equal(Panel.buscarEncontrado(sin({ migrado: '  ' }), { batches: [enc({ migrado: '' })] }), null);
  assert.equal(Panel.buscarEncontrado(B, { batches: [null, enc({ migrado: undefined }), ENC] }), ENC);
});

test('aplicarDatos: sobrescribe las siete carpetas con las de lo encontrado', () => {
  const viejo = { nombre: 'Mio', original: 'D:\\o', migrado: 'D:\\m', inventario: 'D:\\i', jdk: 'D:\\j', configmap: 'D:\\c', datos: 'D:\\m\\migracion-x' };
  assert.deepEqual(Panel.aplicarDatos(viejo, ENC), {
    nombre: ENC.nombre, original: ENC.original, migrado: ENC.migrado, inventario: ENC.inventario, jdk: ENC.jdk, configmap: ENC.configmap, datos: ENC.datos
  });
  assert.equal(viejo.nombre, 'Mio', 'no cambia el batch que recibe');
});

test('aplicarDatos: un batch vacio queda relleno; lo que no se sabe queda vacio', () => {
  assert.deepEqual(Panel.aplicarDatos({}, enc({ inventario: '', configmap: '', datos: undefined })), {
    nombre: ENC.nombre, original: ENC.original, migrado: ENC.migrado, inventario: '', jdk: ENC.jdk, configmap: '', datos: ''
  });
});

test('aplicarDatos: con el jdk vacio, el jdk queda vacio y los comandos salen sin -JavaLegacy', () => {
  const r = Panel.aplicarDatos(B, enc({ jdk: '' }));
  assert.equal(r.jdk, '');
  for (const tipo of ['pasada', 'prueba']) {
    const c = Panel.comando(tipo, r).texto;
    assert.ok(c.includes('-Legacy "' + ENC.original + '"'), c);
    assert.ok(!c.includes('-JavaLegacy'), c);
  }
  assert.ok(Panel.comando('pasada', Panel.aplicarDatos(B, ENC)).texto.includes('-JavaLegacy "' + ENC.jdk + '"'));
});

test('aplicarDatos: sin nada encontrado deja el batch como esta', () => {
  assert.deepEqual(Panel.aplicarDatos(B, null), B);
});

test('datosHerramienta: lo que dice la herramienta, fila a fila', () => {
  const d = Panel.datosHerramienta(ENC);
  assert.equal(d.siguiente, 'Pruebalo en pre.');
  assert.equal(d.comando, ENC.comando.join('\n'));
  assert.deepEqual(d.filas, [
    ['Punto', 'terminado (18-11-2026 10:00)'],
    ['Rama', 'feat/avisos'],
    ['Commits de rescate sin juntar', '3'],
    ['Prueba en local', 'commit 0123456 · casos 12 · distintos 2 · sin preparar 1'],
    ['Cierre', 'hecho · 2222222'],
    ['Configmap', 'C:\\trabajo\\migrados\\cm-batch-avisos'],
    ['<PENDIENTE> que quedan', '4'],
    ['Cambios sin commit', '2'],
    ['Commits sin push', '2'],
    ['Último commit', 'abc1234 config del batch']
  ]);
});

test('datosHerramienta: cada dato que no esta sale como «—» y un 0 sigue siendo 0', () => {
  const nada = Panel.datosHerramienta({});
  assert.equal(nada.siguiente, '—');
  assert.equal(nada.comando, '');
  assert.ok(nada.filas.every(([, v]) => v === '—'), JSON.stringify(nada.filas));
  const f = Object.fromEntries(Panel.datosHerramienta(enc({
    rama: '', sinJuntar: 0, prueba: null, cierre: { hecho: false, sha: '' }, configmap: '', cm: { pendientes: 0, sinCommit: [], sinPush: null, ultimo: '' }
  })).filas);
  assert.equal(f.Rama, '—');
  assert.equal(f['Commits de rescate sin juntar'], '0');
  assert.equal(f['Prueba en local'], '—');
  assert.equal(f.Cierre, 'no hecho');
  assert.equal(f.Configmap, '—');
  assert.equal(f['<PENDIENTE> que quedan'], '0');
  assert.equal(f['Cambios sin commit'], '0');
  assert.equal(f['Commits sin push'], '—');
  assert.equal(f['Último commit'], '—');
});

test('panel-datos.js tal como lo escribe donde-estoy.ps1 -Panel: ASCII con \\uXXXX, y se carga como el plan', () => {
  const texto = [
    '// Lo escribe donde-estoy.ps1 -Panel en tu maquina. No va a git (.gitignore).',
    'window.DATOS = {"fecha":"2026-11-30 15:40","batches":[{"nombre":"batch-ca\\u00f1on","migrado":"C:\\\\trabajo\\\\migrados\\\\batch-ca\\u00f1on","jdk":"\\ud83d\\ude00","comando":["uno"],"sinJuntar":null,"cm":null}]};',
    ''
  ].join('\n');
  assert.ok(/^[\x00-\x7f]*$/.test(texto));
  const ventana = {};
  vm.runInNewContext(texto, { window: ventana });
  const [b] = ventana.DATOS.batches;
  assert.equal(b.nombre, 'batch-cañon');
  assert.equal(b.jdk, '😀');
  assert.deepEqual([...b.comando], ['uno']);   // de otro contexto de vm: sus listas no son las de este
  assert.equal(Panel.buscarEncontrado({ migrado: 'c:/trabajo/migrados/BATCH-CAÑON/' }, ventana.DATOS), b);
});

// ---- lo guardado y el plan ----

test('estadoDesdeTexto: recupera una copia buena y rechaza lo que no lo es', () => {
  const copia = JSON.stringify({ sel: '2', batches: { '2': { nombre: 'X', original: 'C:\\o', raro: 'no' } }, estado: { '2': { p1: 'hecho', p2: 'raro' } } });
  const e = Panel.estadoDesdeTexto(copia);
  assert.equal(e.sel, '2');
  assert.deepEqual(e.batches['2'], { nombre: 'X', original: 'C:\\o' });
  assert.deepEqual(e.estado['2'], { p1: 'hecho' });
  assert.equal(Panel.estadoDesdeTexto('no es json'), null);
  assert.equal(Panel.estadoDesdeTexto('[1,2]'), null);
  assert.equal(Panel.estadoDesdeTexto('null'), null);
  assert.deepEqual(Panel.estadoDesdeTexto('{}'), { sel: '', batches: {}, estado: {} });
});

test('numerosBatch: une el plan y lo guardado, ordenados como numeros', () => {
  const plan = { pasos: { '3': [], '10': [] } };
  assert.deepEqual(Panel.numerosBatch(plan, { batches: { '2': {}, '3': {} } }), ['2', '3', '10']);
  assert.deepEqual(Panel.numerosBatch({}, { batches: {} }), []);
});

test('pasosDe y buscarPrompt', () => {
  const plan = cargarPlan();
  assert.equal(Panel.pasosDe(plan, '3').length, 5);
  assert.equal(Panel.pasosDe(plan, '9'), plan.porDefecto);
  assert.equal(Panel.buscarPrompt(plan, '61').titulo, 'Lo que el servidor hace y la prueba no');
  assert.equal(Panel.buscarPrompt(plan, '999'), null);
});

test('plan-prueba.js cumple el formato del contrato', () => {
  const plan = cargarPlan();
  const donde = ['rescate', 'migrado', 'configmap', 'ventana'];
  const comandos = ['pasada', 'prueba', 'cierre', 'configmap', 'caso', 'donde'];
  assert.match(plan.fecha, /^\d{4}-\d{2}-\d{2}$/);
  for (const p of plan.prompts) assert.ok(p.n && p.titulo && p.texto && donde.includes(p.donde), p.n);
  const listas = [...Object.values(plan.pasos), plan.porDefecto];
  assert.ok(Object.keys(plan.pasos).length >= 2 && plan.porDefecto.length > 0);
  for (const pasos of listas) {
    assert.equal(new Set(pasos.map((p) => p.id)).size, pasos.length, 'ids repetidos');
    for (const p of pasos) {
      assert.ok(['prompt', 'comando', 'espera'].includes(p.tipo), p.id);
      if (p.tipo === 'prompt') assert.ok(Panel.buscarPrompt(plan, p.prompt), p.id);
      if (p.tipo === 'comando') assert.ok(comandos.includes(p.comando), p.id);
      if (p.tipo === 'espera') assert.ok(p.texto, p.id);
      if (p.donde) assert.ok(donde.includes(p.donde), p.id);
    }
  }
  // Los tres batch de prueba cubren los casos: hecho del plan, opcional, aLaVez y espera.
  const todos = Object.values(plan.pasos).flat();
  for (const campo of ['hecho', 'opcional', 'aLaVez']) assert.ok(todos.some((p) => p[campo]), campo);
  assert.ok(todos.some((p) => p.tipo === 'espera'));
});
