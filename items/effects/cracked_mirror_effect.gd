extends ItemEffect
## Espejo Agrietado (Poco común)
## Los proyectiles rebotan en muros y pilares.
## - Armas automáticas: hasta 3 rebotes.
## - Arma activa (también con el Arcabuz del Verdugo): 1 rebote, para tiros "de billar"
##   sin convertir el Arcabuz (que atraviesa todo) en un láser infinito.
## La vida del proyectil (2 s) no se reinicia al rebotar: eso limita cuántos hay.

const MAX_BOUNCES := {
	Projectile.SOURCE_AUTO: 3,
	Projectile.SOURCE_ACTIVE: 1,
}


func on_projectile_hit_wall(projectile: Projectile) -> bool:
	if projectile.bounces >= int(MAX_BOUNCES.get(projectile.source, 0)):
		return false
	return projectile.bounce_off_wall()
