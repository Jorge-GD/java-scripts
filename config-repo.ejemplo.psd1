# config-repo.ejemplo.psd1 - plantilla de los ajustes de un repo.
# Copiala como <git-common-dir>/info/java-scripts.psd1 del repo del usuario (por ejemplo .git/info/java-scripts.psd1).
# Ahi no aparece en git status y vale tambien en un worktree. Cada clave lleva su valor por defecto.
@{
  # La base de la rama, por ejemplo 'develop'. Se usa origin/<base> si existe y, si no, la local.
  RamaBase = ''

  # Se suman a main, master, develop y development.
  RamasProtegidas = @()

  # Una regex que debe cumplir el titulo de la PR, por ejemplo un prefijo de ticket.
  TituloPatron = ''

  # Porcentajes. $null: no se exige.
  CoberturaMinimaLineas = $null
  CoberturaMinimaRamas = $null

  # Una regex.
  MarcadoresProhibidos = ''

  # Carpetas relativas al repo.
  MarcadoresCarpetas = @()

  # El artifactId del parent y su version minima.
  PomParentArtefacto = ''
  PomParentMinimo = ''

  # Argumentos de Maven para el veredicto.
  ArgsConstruir = @('-B', 'verify')

  # Entrega 2: los checks que deben salir en la PR.
  ChecksEsperados = @()

  # Entrega 2: regex de las lineas clave del log. Vacio: la de 8.4.
  LogLineasClave = ''
}
