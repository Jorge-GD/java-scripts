# config.ejemplo.psd1 - plantilla de los ajustes del kit.
# Copiala como config.local.psd1 (en la raiz del kit) o apunta a tu copia con la variable JSKIT_CONFIG.
# config.local.psd1 no se sube. Cada clave lleva su valor por defecto: borra las que no cambies.
@{
  # Obligatorio para lo que llama a Copilot. El id lo pones tu: aqui no se escribe ninguno.
  # Cumple ^[A-Za-z0-9][A-Za-z0-9._:-]{0,79}$ y nunca vale auto.
  Modelo = ''

  # Solo para bucle.ps1. Vacio: no escala y bloquea.
  ModeloFuerte = ''

  # Obligatorio para lo que llama a Copilot. Entre 1 y 10000.
  TopeCreditos = 0

  # El tope de creditos de UNA llamada a Copilot. Si vale 0, el tope de cada llamada es lo que queda del tope total.
  # Una llamada que se cuelga y no deja dato de gasto (sin dato) cuenta su tope entero, y con 0 eso es todo lo que queda.
  # Con un valor, un cuelgue gasta como mucho eso, y el resto del tope sirve para otros intentos.
  # Recomendado: 3 con un TopeCreditos de 10. Vale 0, o entre 1 y TopeCreditos.
  TopePorLlamada = 3

  # low, medium, high o xhigh. Vacio: no se pasa.
  Esfuerzo = ''

  # El nombre de la opcion de esfuerzo que admite tu Copilot.
  FlagEsfuerzo = '--reasoning-effort'

  # Si vale $false, se anade --no-custom-instructions en arreglar.ps1 y bucle.ps1.
  InstruccionesRepo = $true

  # Un nombre del PATH o una ruta.
  CopilotExe = 'copilot'
  GhExe = 'gh'
  GitExe = 'git'
  JavaExe = 'java'

  # Vacio: el mvnw del repo (solo si tiene .mvn/wrapper/maven-wrapper.properties); si no, mvn.
  MvnExe = ''

  # Admiten decimales.
  MinutosCopilot = 20
  MinutosMaven = 30

  # Si vale $true, se anade -o a Maven.
  MavenOffline = $false

  # Pasan tal cual a Maven, por ejemplo @('-s', 'C:\ruta\settings.xml').
  MavenArgsExtra = @()

  # Solo pasan los de la lista blanca de Copilot.
  CopilotArgsExtra = @()

  # Solo para doctor.ps1: los ids de los modelos que cuentas como baratos, sin distinguir mayusculas. Quita el # y pon los tuyos.
  # Vacio: las comprobaciones de modelo del doctor (DR-02 y DR-04) salen OMITIDA.
  # ModelosBaratos = @()

  # Vacio: <kit>/.trabajo. No puede llevar % ni !.
  DirTrabajo = ''
}
