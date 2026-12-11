# Segmentación y región de montaje

La función de entrada de la entrega final es `Estrategia`. Consulta [cómo ejecutarla con una foto o una carpeta](../README.md#entrega-final).

`Segmentar` estima el contorno del vehículo principal en una foto y entrega una región de montaje y una muestra cercana de carrocería. La misma función se usa en fotos con y sin patente. Se supone que el vehículo principal está aproximadamente centrado y que se ve parte del panel delantero o trasero.

## Ejecutar

Desde la raíz del repositorio en MATLAB, con Image Processing Toolbox:

```matlab
addpath('Final','E3','E4');
carpetaFotos = fullfile('E3','img');
if ~isfile(fullfile(carpetaFotos,'imagen_4.jpg')), carpetaFotos = fullfile('..','img'); end
I = imread(fullfile(carpetaFotos,'imagen_4.jpg'));
[roi, caja, S] = Segmentar(I,true);
```

La tercera salida contiene las máscaras en coordenadas de la foto original, el cuadrilátero de montaje y la referencia que se usó. `S.angulo` mide la pendiente en el plano de imagen, positiva hacia abajo a la derecha. `S.estado == "ok"` indica que las dos regiones están disponibles. Las cajas se expresan como `[x y ancho alto]` con índices desde 1 y dimensiones en píxeles. `Segmentar` también acepta una ruta y, al llamarlo sin argumentos, busca `imagen_4.jpg` en `E3/img` o en la carpeta de imágenes junto al repositorio.

## Continuidad con las entregas

- **E1.** Se usa el enfoque clásico de bordes, morfología y restricciones geométricas revisado en el informe. El contorno se ajusta a los gradientes y el perfil inferior ayuda a separar la sombra del vehículo. El enfoque es interpretable y cumple la condición de implementar la segmentación del proyecto mediante operaciones de procesamiento de imágenes.
- **E2.** Con un par plausible de luces rojas se usa `alfa = hIzq/(hIzq+hDer)` para estimar el eje proyectado y ajustar de forma aproximada la diferencia de altura entre los lados. Se toma como referencia el formato de 360 × 130 mm del modelo pinhole. En otras fotos se usa un tramo candidato del borde del parachoques para aportar posición lateral y pendiente. La geometría se puede ajustar con un marco rectangular cercano.
- **E3.** La región esperada y la muestra de carrocería se pasan como máscaras a la función de color oficial. La divergencia de histogramas RGB queda disponible en `DistanciaHistogramas`.
- **E4.** La muestra de carrocería es una caja incluida en el vehículo y separada de la caja de montaje. La caja de montaje envuelve al cuadrilátero, por lo que en tomas inclinadas añade algo de entorno. Se conserva la resolución de la foto para calcular la textura en V, con paso de un píxel y las cuatro orientaciones de E4.

```matlab
if S.estado == "ok"
    medidasColor = PAI_P1_caracteristicas(I,S.maskPlaca,S.maskCarroceria);
    distanciaRGB = medidasColor.DistanciaHistogramas(medidasColor.Espacio == "RGB");
    V = max(im2double(I),[],3);
    texturaMontaje = PAI_T4_textura(V,1,caja,size(V));
    texturaCarroceria = PAI_T4_textura(V,1,S.bboxCarroceria,size(V));
end
```

## Estrategia de detección

`Estrategia` llama a `Integrar` para obtener la región de montaje y las medidas geométricas, de color y de textura que usa la decisión.

- Mahmood, Z., Khan, K., Khan, U., Adil, S. H., Ali, S. S. A. y Shahzad, M. (2022). *Towards Automatic License Plate Detection*. Sensors, 22(3), 1245. [DOI](https://doi.org/10.3390/s22031245)
- Fan, X. y Zhao, W. (2026). *A Robust Multi-Oriented License Plate Detector and A Derived End-to-End License Plate Recognizer*. IET Image Processing. [DOI](https://doi.org/10.1049/ipr2.70272)

## Verificar

```matlab
archivoCSV = fullfile('E3','datos_reales','anotaciones_p2.csv');
if ~isfile(archivoCSV)
    archivoCSV = fullfile('..','..','T3','datos_reales','anotaciones_p2.csv');
end
resultados = evaluar_segmentacion(archivoCSV,carpetaFotos);
```

La cobertura mide qué fracción de la anotación de montaje abarca la región. La IoU divide la intersección por la unión y penaliza las regiones demasiado grandes. En fotos sin patente, las métricas se refieren a la zona donde iría montada. Las 12 fotos de E3 son material de desarrollo. Las anotaciones de E3 describen la región de montaje, por lo que la calidad del contorno del auto se revisa visualmente.

## Referencia aplicada

Se adaptó la idea de **máscaras HSV y componentes conexas** del ejemplo de LHH877 para proponer pares de luces rojas. El ejemplo original busca placas amarillas. Aquí el color se aplica a las luces y la región de montaje se estima desde la geometría del vehículo. [LHH877, Car Plate Detection](https://github.com/LHH877/Car_Plate_Detection/blob/main/Car_Plate_Detection.m)

Se consultaron también el ejemplo de candidatos rectangulares a partir de esquinas, la discusión sobre segmentación de un auto con fondo complejo, el ejemplo de fondo entrenado con vídeo y la aplicación de OCR con selección manual del tipo de vehículo. [Lundgren](https://github.com/eduardolundgren/car-plate-segmentation/blob/master/src/main.m) · [MATLAB Answers](https://www.mathworks.com/matlabcentral/answers/526260-segmenting-matlab-s-car-image-discussion-conceptual) · [GMM para vídeo](https://la.mathworks.com/help/vision/ug/detecting-cars-using-gaussian-mixture-models.html) · [Awada](https://github.com/awada9201/car-license-plate-recognition-system/blob/main/ImageUpload_GUI.m)
