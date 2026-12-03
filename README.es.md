# 🎉 Kudos

**Español** | [English](README.md)

![Kudos Header](public/header.webp)

Un tarro para tus logros. Escribe cada victoria en una nota adhesiva, échala al tarro y vuelve a mirar todo lo que has conseguido cuando lo necesites.

🌐 [dianait.blog/kudos](https://dianait.blog/kudos)

## Qué hace

- **Escribe o dicta un logro.** Escribe en el sticky, o pulsa 🎤 y dilo: las palabras aparecen mientras hablas.
- **Ponle chispa ✨.** Con Apple Intelligence, reescribe el logro en cuatro niveles: *Tal cual*, *Un toque*, *Con chispa*, *A tope*. *Tal cual* siempre devuelve tus palabras originales.
- **Añade una foto.** Hazla o elígela de la galería; el texto queda como pie de foto.
- **Vuelve a mirarlos.** Toca el tarro para pasar tus logros, filtrados por año. Abre uno para editar el texto, compartirlo como imagen o borrarlo.
- **En todos tus dispositivos.** Los logros se sincronizan con tu iCloud.
- **Widget.** Un logro del día en la pantalla de inicio (pequeño y mediano).
- **Siri y Atajos.** "Add a kudo in Kudos" guarda uno sin abrir la app.
- **Recordatorio semanal.** Opcional, los domingos a las 19:00. Al tocarlo se abre el editor.
- **Copias de seguridad.** Exporta todos tus logros a un archivo y vuelve a importarlos.
- **Español e inglés**, se cambia dentro de la app. Compatible con VoiceOver.

## Cómo funciona

- **Datos:** los logros se guardan en el iPhone con SwiftData, en un almacén compartido con el widget (App Group), y se sincronizan con tu base de datos **privada** de iCloud. Sin iCloud, la app sigue funcionando sin sincronizar.
- **Dictado:** la voz se pasa a texto en el iPhone (`SpeechAnalyzer`). El audio nunca se guarda. La primera vez, iOS puede descargar el modelo de voz de tu idioma.
- **Chispa ✨:** usa el modelo de Apple en el dispositivo (Foundation Models). El texto no sale del iPhone. Se oculta si Apple Intelligence está desactivado.
- **Widget:** lee el mismo almacén y elige un logro al día: el mismo todo el día, uno nuevo tras la medianoche.
- **Siri:** el atajo guarda con las mismas reglas que el editor (140 caracteres como máximo).

## Privacidad

Sin analíticas, sin rastreo, sin servidores propios. Tus logros viven en tus dispositivos y en tu propia cuenta de iCloud.

## Requisitos

iOS 26 o posterior. La chispa ✨ necesita un iPhone con Apple Intelligence.

## Para desarrolladores

```sh
scripts/test.sh            # tests unitarios en un simulador
scripts/install-device.sh  # compila e instala en tu iPhone
scripts/testflight.sh      # tests, build + 1, subida a TestFlight
```

Detalles y configuración inicial en [scripts/README.md](scripts/README.md).

## 👤 Autora

Desarrollado con ❤️ por [@Dianait](https://dianait.blog)
