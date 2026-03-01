# Carpeta de Videos de Fondo

Coloca aquí los archivos de video de fondo para el login y las páginas del sitio.

## Archivos requeridos

| Archivo           | Formato | Descripción                          |
|-------------------|---------|--------------------------------------|
| `background.mp4`  | MP4/H.264 | Video de fondo principal (bosque, naturaleza, etc.) |
| `background.webm` | WebM/VP9  | Versión WebM para mejor compatibilidad en navegadores modernos |

## Recomendaciones técnicas

- **Resolución:** 1920×1080 o superior
- **Duración:** 10–30 segundos en bucle (el video se reproduce en loop automáticamente)
- **Peso:** Máximo 15 MB para mp4, optimiza con herramientas como HandBrake o FFmpeg
- **Contenido:** Bosque nocturno, naturaleza serena, animales — acorde al tema veterinario

## Comprimir y convertir con FFmpeg

```bash
# Convertir a MP4 optimizado
ffmpeg -i tu-video-original.mov -vcodec h264 -acodec aac -crf 28 -vf "scale=1920:1080" background.mp4

# Generar versión WebM
ffmpeg -i background.mp4 -c:v libvpx-vp9 -crf 33 -b:v 0 background.webm

# Extraer un frame como poster/thumbnail
ffmpeg -i background.mp4 -vframes 1 -ss 00:00:01 ../images/forest-poster.jpg
```

## Sin video

Si no colocas un video, el fondo seguirá siendo el gradiente azul oscuro definido en CSS hasta que se cargue el video. El diseño sigue siendo funcional sin video.
