# Firma de release de Android (Google Play)

La llave de subida se genera **una sola vez en la Mac de Dilan** y se respalda. Nadie más la necesita:
los agentes en la nube nunca la tienen, y sin ella el build de release se firma con la llave de
depuración (no sirve para Play).

## 1. Generar la llave (una vez)

```bash
mkdir -p ~/llaves
keytool -genkey -v -keystore ~/llaves/ues-rutas-upload.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Anota la contraseña en tu gestor de contraseñas. **Respalda el `.jks` y la contraseña en dos
lugares** (p. ej. gestor de contraseñas + disco externo). Si se pierden, solo se puede recuperar
pidiendo a Google Play el restablecimiento de la llave de subida.

## 2. Conectarla al proyecto

```bash
cp android/key.properties.example android/key.properties
# edita android/key.properties: ruta del .jks, contraseñas y alias
```

`android/key.properties` y los `*.jks` están en `.gitignore`: nunca se suben.

## 3. Compilar el bundle

```bash
flutter build appbundle --release --dart-define-from-file=env.json
# resultado: build/app/outputs/bundle/release/app-release.aab
```

Antes de subir a Play: sube `versionName+versionCode` en `pubspec.yaml` (`version: 0.3.0+4`);
cada subida necesita un código mayor que el anterior.

## Notas

- `applicationId` es `mx.ues.ues_rutas`. Cambiarlo después de publicar crea otra app, así que
  confirma el definitivo antes de la primera subida.
- Activa «Firma de apps de Play» en la consola de Play: Google guarda la llave de firma final y tu
  llave de subida solo sirve para subir.
