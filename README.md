# Despertador Cuervo (Flutter)

## Cómo usarlo
1. En una carpeta vacía: `flutter create crow_alarm`
2. Copia sobre ese proyecto: `lib/`, `assets/` y `pubspec.yaml` de este ZIP.
3. `flutter pub get`
4. En `android/app/build.gradle` pon `minSdkVersion 26` (o `minSdk = 26`).
5. En `android/app/src/main/AndroidManifest.xml` (dentro de <manifest>, antes de <application>) añade, si el paquete `alarm` no las fusiona solo:
   ```xml
   <uses-permission android:name="android.permission.USE_FULL_SCREEN_INTENT"/>
   <uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM"/>
   <uses-permission android:name="android.permission.USE_EXACT_ALARM"/>
   <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
   <uses-permission android:name="android.permission.WAKE_LOCK"/>
   <uses-permission android:name="android.permission.VIBRATE"/>
   ```
6. `flutter run`. En Ajustes → "Probar alarma (10 segundos)" para comprobar el sonido.

En Android 13+ concede el permiso de notificaciones y el de alarmas exactas cuando el sistema lo pida.

## Novedades de esta versión
- Cuervo rediseñado (cuerpo robusto, pico fuerte, cola en cuña, ala con plumas).
- Misiones para apagar la alarma: **Mates** (3 operaciones) y **Sacudir** (25 sacudidas, usa `sensors_plus`). Cada alarma elige la suya. Con misión no hay "Posponer".
- Racha semanal en la pantalla principal (se marca el día cuando completas/detienes la alarma).
