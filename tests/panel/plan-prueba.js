// Plan de prueba del panel: datos inventados, con el formato de panel-plan.js.
// Para ver la pagina: copiar a panel-plan.js en una copia fuera de la rama.
window.PLAN = {
  fecha: '2026-11-30',
  prompts: [
    { n: '55', titulo: 'Correos en los arneses', donde: 'migrado',
      texto: 'PROMPT 55 (abre Copilot en <migrado>)\nBusca en los arneses de <migrado> los correos de prueba y dime cuales siguen apuntando a un buzon real.\nLos datos del batch estan en <migrado>\\migracion-<batch>\\datos. No cambies nada fuera de src/test.' },
    { n: '56', titulo: 'Antes del push', donde: 'migrado',
      texto: 'PROMPT 56 (antes del push; solo lee)\nComprueba la rama de <migrado> y los commits que subiria el push.\nSi un valor sigue como <PENDIENTE>, dimelo con su fichero y su linea.\nEl repo de configmap esta en <configmap>.' },
    { n: '57', titulo: 'Arranque como en el servidor', donde: 'ventana',
      texto: 'PROMPT 57 (misma ventana de Copilot que el anterior)\nArranca el batch como lo haria el servidor y compara con el original de <original>.\nEl JDK del original es <jdk>.' },
    { n: '59', titulo: 'Filas desplazadas', donde: 'rescate',
      texto: 'PROMPT 59 (abre Copilot en la carpeta de rescate de <migrado>)\nRevisa los casos con filas desplazadas del batch <batch>.\nCaso a mirar: <caso> del job <job>. Fichero de datos: <fichero>.\nEl original esta en <original> y el inventario en <inventario>.' },
    { n: '60', titulo: 'Perfil al arrancar', donde: 'ventana',
      texto: 'PROMPT 60 (misma ventana que el anterior)\nCompara el perfil con el que arranca el migrado de <migrado> con el del original <original>.' },
    { n: '61', titulo: 'Lo que el servidor hace y la prueba no', donde: 'rescate',
      texto: 'PROMPT 61 (abre Copilot en la carpeta de rescate de <migrado>)\nLos datos del batch estan en <migrado>\\migracion-<batch>\\datos\\estado.json.\nBusca lo que el servidor hace al arrancar y la prueba en local no, en <original>.\nSi hay un valor que no sabes, dejalo como <PENDIENTE>.' },
    { n: '62', titulo: 'Valores de la referencia en el configmap', donde: 'configmap',
      texto: 'PROMPT 62 (abre Copilot en <configmap>)\nBusca en <configmap> los valores que vienen de la referencia y no del batch <batch>.\nInventario de consulta: <inventario>.' }
  ],
  pasos: {
    // Batch con hechos del plan, un paso en curso por el estado, un opcional, uno a la vez y una espera.
    '3': [
      { id: 'cierre-30-11', tipo: 'comando', comando: 'cierre', hecho: true, nota: 'Juntado en su rama' },
      { id: 'p61', tipo: 'prompt', prompt: '61', nota: 'Si hace un commit: prueba completa y cierre.' },
      { id: 'prueba-2', tipo: 'comando', comando: 'prueba', opcional: true, nota: 'Solo si el 61 hizo un commit' },
      { id: 'p62', tipo: 'prompt', prompt: '62', aLaVez: true },
      { id: 'push', tipo: 'espera', texto: 'Push: cuando te lo diga' }
    ],
    // Batch con un prompt que manda sobre el donde del plan y un paso de ventana.
    '1': [
      { id: 'prueba-1', tipo: 'comando', comando: 'prueba', hecho: true, nota: '35 min' },
      { id: 'p59', tipo: 'prompt', prompt: '59', nota: 'Copilot en rescate.' },
      { id: 'p60', tipo: 'prompt', prompt: '60', donde: 'ventana' },
      { id: 'caso-1', tipo: 'comando', comando: 'caso', opcional: true, nota: 'Un caso suelto, si hace falta' },
      { id: 'p55', tipo: 'prompt', prompt: '55', donde: 'rescate', aLaVez: true, nota: 'Aqui en rescate' }
    ]
  },
  // El batch 2 no tiene pasos propios: usa estos.
  porDefecto: [
    { id: 'pasada', tipo: 'comando', comando: 'pasada' },
    { id: 'prueba', tipo: 'comando', comando: 'prueba', nota: 'Unos 35 min' },
    { id: 'cierre', tipo: 'comando', comando: 'cierre' },
    { id: 'p56', tipo: 'prompt', prompt: '56', nota: 'Solo lee.' },
    { id: 'p57', tipo: 'prompt', prompt: '57' },
    { id: 'push', tipo: 'espera', texto: 'Push: cuando te lo diga' }
  ]
};
