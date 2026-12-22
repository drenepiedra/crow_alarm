# Despertador Cuervo (Flutter)

## Compilar
1. `flutter pub get`
2. `flutter run` (o `flutter build apk --release`).
3. En Ajustes → "Probar alarma (10 segundos)" o en Inicio → "Probar".

En Android 13+ concede el permiso de notificaciones y el de alarmas exactas cuando el sistema lo pida (la introducción tiene un botón para ello).

## Novedades 1.1.0 (estilo Clucky)
- **Cuervo fluido**: se anima a la tasa de refresco de la pantalla (60/90/120 Hz) en un solo `CustomPainter` con los SVG precargados. Las animaciones se mezclan entre sí (sin cortes), con anticipación, aplastar y estirar, cabeceo al caminar, parpadeo con párpado real y pupila que mira a tu dedo.
- **Animaciones nuevas**: dormido con Zzz (de noche en Inicio), despertarse al tocarlo, volar, picotear, bailar, celebrar al apagar la alarma y ponerse triste.
- **Accesorios rediseñados** (SVG en `assets/crow/acc/`): pajarita, gorra, flor, gafas, bufanda que ondea, gorro de lana, auriculares, gafas de sol, gorro de fiesta, sombrero de copa y corona.
- **Nido**: ganas brillos al despertar y los gastas en accesorios.
- **Introducción guiada** por el cuervo (despertarlo, hábitos, hora, días, misiones, promesa y permisos) que crea la primera alarma.
- **Barra inferior**: Inicio, Alarmas, Nido, Progreso y Ajustes.
- **Misiones encadenadas** (hasta 3 por alarma) y dos nuevas: **Inclinar** (lleva la bola al hoyo) y **Colores**. Con misiones no se puede posponer.
- **Dormir X horas**, **Extra fuerte** (volumen al máximo) y **Patrulla del cuervo** (1 o 2 comprobaciones cada 10 min tras apagarla).
- **Progreso**: informe semanal con nota, tiempo hasta levantarte, calendario de misiones y logros.
- Fuentes Nunito (interfaz) y Caveat (bocadillos) incluidas en `assets/fonts/` (licencia OFL).

## Versión anterior

- Cuervo rediseñado (cuerpo robusto, pico fuerte, cola en cuña, ala con plumas).
- Misiones para apagar la alarma: **Mates** (3 operaciones) y **Sacudir** (25 sacudidas, usa `sensors_plus`). Cada alarma elige la suya. Con misión no hay "Posponer".
- Racha semanal en la pantalla principal (se marca el día cuando completas/detienes la alarma).
