# SICOR

Sistema Inteligente de Control de Recursos. Aplicación Flutter para administrar inventario, registrar movimientos y consultar reportes y predicciones.

## Requisitos

- Flutter compatible con Dart 3.
- Acceso a Firebase configurado para el proyecto.
- Una clave de Gemini para habilitar las funciones de inteligencia artificial.

## Preparar el proyecto

```bash
flutter pub get
```

Para ejecutar la aplicación con las funciones de Gemini habilitadas:

```bash
flutter run --dart-define=GEMINI_KEY=tu_clave
```

Sin `GEMINI_KEY`, las funciones de IA que dependen de Gemini no estarán disponibles. No guardes claves privadas en el repositorio.

## Funcionalidades

- Registro e inicio de sesión con Firebase Authentication.
- Gestión de productos, escaneo de códigos y movimientos de inventario.
- Panel, reportes y predicciones de inventario.
- Asistente de IA para consultas relacionadas con el inventario.

## Estructura

- `lib/app`: navegación y estructura principal.
- `lib/models`: modelos de datos.
- `lib/providers`: estado y acceso a datos.
- `lib/screens`: pantallas de la aplicación.
- `lib/services`: servicios externos, incluido Gemini.
- `functions`: funciones de Firebase.
