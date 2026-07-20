# Guía de Exportación Android — GoGoals

Guía paso a paso para compilar GoGoals a APK en esta máquina.

---

## Rutas Importantes de Esta Máquina

| Recurso | Ruta |
|---|---|
| Android SDK | `D:\Universidad\AndroidSDK` |
| JDK (Android Studio JBR 21) | `D:\Universidad\Android Studio\jbr` |
| Debug Keystore | `C:\Users\Ruslan MC\.android\debug.keystore` |
| APK de salida | `C:\Users\Ruslan MC\Documents\GoGoals\GoGoals.apk` |

> **⚠️ JDK Importante**: El sistema tiene Microsoft JDK 25 instalado globalmente, pero Godot
> necesita JDK 17 o 21. Usar el JDK 21 embebido en Android Studio:
> `D:\Universidad\Android Studio\jbr`

---

## Paso 1: Descargar Export Templates de Android

Antes de poder exportar, necesitas las plantillas de exportación de Godot para Android.

1. Abre el **Editor de Godot** con el proyecto GoGoals.
2. Ve a **Editor > Manage Export Templates...**
3. Haz clic en **Download and Install** (necesitas conexión a internet).
4. Espera a que descargue (~1GB). Asegúrate de que la versión coincida exactamente con tu editor (4.6).

---

## Paso 2: Configurar Editor Settings

Estos ajustes se guardan en el editor, no en el proyecto.

1. Ve a **Editor > Editor Settings**
2. En el panel izquierdo, busca o navega a **Export > Android**
3. Configura:
   - **Android SDK Path** → `D:\Universidad\AndroidSDK`
   - **Java SDK Path** → `D:\Universidad\Android Studio\jbr`
4. Cierra Editor Settings.

> ℹ️ Si ves errores de "No Android SDK path set", estos campos son los que debes llenar.

---

## Paso 3: Verificar la Configuración

Después de configurar, Godot mostrará en la ventana de Export si hay problemas:

1. Ve a **Project > Export...**
2. Selecciona el preset **Android**
3. En la parte superior debería decir todo en verde ✅
   - Si dice "Android SDK path not configured" → revisa el Paso 2
   - Si dice "Export templates not found" → revisa el Paso 1

---

## Paso 4: Exportar el APK

1. Ve a **Project > Export...**
2. Selecciona el preset **Android**
3. Haz clic en **Export Project**
4. La ruta de salida ya está configurada: `C:\Users\Ruslan MC\Documents\GoGoals\GoGoals.apk`
5. Asegúrate de que la opción **Export Debug** esté marcada (para pruebas)
6. Haz clic en **Save**
7. Espera a que compile (puede tardar 1-3 minutos la primera vez)

---

## Paso 5: Instalar en un Dispositivo Android

### Opción A: ADB (cable USB) — Más rápido
```powershell
# Habilitar USB Debugging en el dispositivo:
# Ajustes > Acerca del teléfono > toca "Número de compilación" 7 veces
# Ajustes > Opciones de desarrollador > Depuración USB: ON

# Conectar el dispositivo por USB, luego:
D:\Universidad\AndroidSDK\platform-tools\adb.exe install "C:\Users\Ruslan MC\Documents\GoGoals\GoGoals.apk"
```

### Opción B: One-Click Deploy (dispositivo conectado)
Con un dispositivo Android conectado por USB y USB Debugging activo:
- En el editor de Godot, en la barra superior verás un ícono de Android con play ▶
- Haz clic → compila e instala directamente en el dispositivo

### Opción C: Transferir el APK manualmente
1. Copia `C:\Users\Ruslan MC\Documents\GoGoals\GoGoals.apk` al dispositivo
2. En el dispositivo, habilita **Instalar apps de fuentes desconocidas**:
   - Ajustes > Seguridad > Fuentes desconocidas (o "Instalar apps desconocidas")
3. Abre el APK desde el gestor de archivos del dispositivo

---

## Solución de Problemas Comunes

### Error: "Gradle build failed" o "JDK not found"
- Asegúrate de que **Java SDK Path** en Editor Settings apunta a:
  `D:\Universidad\Android Studio\jbr`
- NO uses `C:\Program Files\Microsoft\jdk-25.0.2.10-hotspot` (JDK 25 no es compatible)

### Error: "Export templates not installed"
- Ve a **Editor > Manage Export Templates** y descarga los templates de Godot 4.6

### Error: "Could not find debug.keystore"
- El keystore existe en: `C:\Users\Ruslan MC\.android\debug.keystore`
- Verifica en el preset Android que la ruta esté correctamente configurada

### Error: "adb: device not found"
- Verifica que USB Debugging esté activado en el dispositivo
- Prueba otro cable USB
- Ejecuta: `D:\Universidad\AndroidSDK\platform-tools\adb.exe devices`

### El APK se instala pero crashea al abrir
- Verifica que las export templates correspondan exactamente a la versión del editor (4.6.x)
- Revisa los logs con: `adb logcat | Select-String "GoGoals|FATAL|godot"`

---

## Configuración del Preset (Resumen)

| Ajuste | Valor |
|---|---|
| Package Name | `com.rmc03.gogoals` |
| App Name | `GoGoals` |
| Version | `1.0.0` (code: 1) |
| Min SDK | 24 (Android 7.0) |
| Target SDK | 35 |
| Arquitectura | arm64-v8a |
| Keystore | debug.keystore (androiddebugkey / android) |
| APK Output | `C:\Users\Ruslan MC\Documents\GoGoals\GoGoals.apk` |
| Gradle Build | Desactivado (build estándar) |
| Immersive Mode | Activado |

---

## Para una Release (Play Store)

Cuando quieras publicar en la Play Store:
1. Genera un keystore de release con `keytool`:
   ```powershell
   "D:\Universidad\Android Studio\jbr\bin\keytool.exe" -genkey -v -keystore release.keystore -alias gogoals -keyalg RSA -keysize 2048 -validity 10000
   ```
2. En el preset Android, configura **Keystore > Release** con ese archivo
3. Cambia `Export Debug` a `false` al exportar
4. Usa formato AAB (`gradle_build/export_format=1`) en lugar de APK para la Play Store
