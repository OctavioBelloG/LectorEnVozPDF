# 📚🎧 Lector en Voz PDF

**¿No tienes tiempo para leer? Escucha tus libros.**

Lector en Voz PDF convierte tus PDFs en audio para que puedas "leer" mientras cocinas, manejas, haces ejercicio o descansas la vista. Lo hice para mí, y lo comparto para que **cualquier persona que lo necesite pueda usarlo gratis**: estudiantes, personas con baja visión, dislexia o cansancio visual, o simplemente quien prefiere escuchar.

## ✨ Qué hace

- 📄 **Importa cualquier PDF** con texto y lo divide en párrafos.
- 🗣️ **Lo lee en voz alta** con las voces de tu propio Android, **sin internet**.
- 🖍️ **Resalta el texto** mientras lo escuchas y avanza solo.
- ⏩ **Velocidad de 1.0x a 3.0x**, tono y voz ajustables.
- 🔒 **Sigue sonando con la pantalla apagada**, con controles en la notificación y en la pantalla de bloqueo.
- 📌 **Recuerda dónde te quedaste** en cada libro y permite guardar marcadores.
- ⏲️ **Temporizador para dormir**: 10, 15, 30, 45, 60 min o al terminar la página.
- 🌙 Tema claro, oscuro o automático.
- 🛡️ **100% offline y privado**: tus libros nunca salen de tu teléfono.

## 📲 Cómo usarlo

**Requisitos:** un teléfono Android 7.0 o superior.

### Compilarlo tú mismo

1. Instala [Flutter](https://docs.flutter.dev/get-started/install).
2. Clona el proyecto y genera el APK:
   ```bash
   git clone https://github.com/OctavioBelloG/LectorEnVozPDF.git
   cd LectorEnVozPDF
   flutter pub get
   flutter build apk --release
   ```
3. Instala en tu teléfono el archivo `build/app/outputs/flutter-apk/app-release.apk`.

> 💡 Si la voz suena rara o no aparece en español, instala una voz en **Ajustes → Accesibilidad → Texto a voz** (por ejemplo, "Servicios de voz de Google") y descarga el idioma para usarlo sin conexión.

## 🤝 ¿Te sirvió? ¡Ayúdame a mejorarlo!

- ⭐ Dale una **estrella** al repositorio para que más personas lo encuentren.
- 🐞 ¿Encontraste un error o tienes una idea? Abre un [**issue**](https://github.com/OctavioBelloG/LectorEnVozPDF/issues).
- 🛠️ ¿Programas? Los **pull requests** son bienvenidos.
- 📣 **Compártelo** con quien le pueda servir.

## ⚠️ Limitaciones

- Los PDFs escaneados (imágenes, sin texto seleccionable) todavía no se pueden leer.
- Por ahora solo funciona en Android.

## 🧰 Hecho con

Flutter · Riverpod · sqflite · syncfusion_flutter_pdf · flutter_tts · audio_service

## 📜 Licencia

Código abierto bajo la [licencia MIT](LICENSE): puedes usarlo, modificarlo y compartirlo libremente.

---

Hecho con ❤️ por [Octavio Bello](https://github.com/OctavioBelloG) para que nadie se quede sin "leer" por falta de tiempo.
