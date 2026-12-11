# PAI

Códigos correspondientes al **Proyecto de PAI 2026**.

Consulta [cómo ejecutar el detector de la entrega final](#entrega-final).

## Entrega 2

- **Problema 1:** `E2/pinhole_camera.m` y `E2/pinhole_camera_sin_sliders.m`
- **Problema 3:** `E2/pinhole_placa_problema2.m`
- **Problema Bonus:** `E2/pinhole_placa_bonus.m`

## Entrega 3

- **Problema 1:** `E3/PAI_P1_caracteristicas.m`, `E3/PAI_P1_histogramas.m`, `E3/PAI_P1_real.m`, `E3/PAI_P1_resumen_resultados.m` y `E3/PAI_P1_sintetico.m`
- **Problema 2:** `E3/PAI_P2.m`

## Entrega 4

- **Problema 1:** `E4/PAI_T4_P1.m`
- **Problema 2:** `E4/PAI_T4_P2.m`
- **Función común de textura:** `E4/PAI_T4_textura.m`

## Entrega final

La función principal es [`Estrategia.m`](Final/Estrategia.m). Recibe una fotografía o una carpeta de fotografías y predice si el vehículo tiene placa patente. Requiere **MATLAB con Image Processing Toolbox**. Se probó en R2026a.

En MATLAB, selecciona como **Carpeta actual** la raíz del repositorio, donde están `Final/`, `E2/`, `E3/` y `E4/`. Agrega `Final` a la ruta desde la ventana de comandos de MATLAB.

```matlab
addpath('Final');
```

### Evaluar una fotografía

Reemplaza la ruta de ejemplo por la de una foto del vehículo, preferentemente tomada de frente o por detrás.

```matlab
foto = 'C:\ruta\a\tu\foto.jpg';
[decision, detalle] = Estrategia(foto);
disp(decision);
disp(detalle.motivo);
```

`decision` puede ser `con patente`, `sin patente` o `indeterminada`. `detalle` contiene el motivo, la evidencia de color y textura y las medidas obtenidas por `Integrar`.

### Evaluar una carpeta de fotografías

Indica la carpeta que contiene directamente las fotos. Se admiten archivos JPG, JPEG, PNG, BMP, TIF y TIFF.

```matlab
carpeta = 'C:\ruta\a\tu\carpeta';
[decisiones, resultados] = Estrategia(carpeta);
disp(resultados(:, {'Archivo', 'Decision', 'Motivo'}));
```

`resultados` contiene una fila por imagen y el vector `decisiones` sigue el mismo orden. Si falla la lectura o el procesamiento de una imagen, la fila queda como `indeterminada` y la columna `Error` registra el mensaje.

Si usas la estructura `img/Eval` del informe, indica la ruta a `Eval` en `carpeta`. Guarda las predicciones junto a las anotaciones en `img`.

```matlab
writetable(resultados, fullfile(carpeta, '..', 'resultados_Eval_actualizado.csv'));
```

### Dataset de imágenes

La etiqueta `pai-eval` identifica las fotografías de `Eval`. El acceso requiere permisos en el espacio de trabajo de Roboflow. [License plate Chile en Roboflow](https://app.roboflow.com/mildred-pn1yg/license-plate-chile-wrizw)

Las conexiones con las entregas anteriores y las referencias están en [Final/README.md](Final/README.md).

### Datos de los ensayos de E3

Para reproducir esos ensayos, copia las imágenes a `E3/img/` y los archivos `anotaciones.csv` y `anotaciones_p2.csv` a `E3/datos_reales/`. Usa los mismos nombres de archivo en las imágenes y en las anotaciones. Las fotos, las anotaciones y los resultados generados se guardan por separado.

## Referencias

Se utilizó como base el código del siguiente repositorio para la Entrega 2:

[Image Formation Simulation Using the Pinhole Camera Model in MATLAB](https://github.com/divagarva/Image-Formation-Simulation-Using-the-Pinhole-Camera-Model-in-MATLAB)
