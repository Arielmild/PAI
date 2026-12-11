# Entrega final

## Continuidad con las entregas

- **E1.** `Segmentar` retoma los bordes y las operaciones morfológicas revisadas en la primera entrega para estimar el contorno del vehículo.
- **E2.** La región de montaje retoma la proporción de 360 × 130 mm y la relación entre las alturas aparentes de los focos derivada con el modelo pinhole. `Integrar` mide la geometría del cuadrilátero estimado. [PAI_E2_medir_placa.m](../E2/PAI_E2_medir_placa.m)
- **E3.** `Integrar` compara los histogramas RGB del montaje y de la carrocería mediante la divergencia Jensen–Shannon. `Estrategia` usa el umbral calibrado en la tercera entrega. [PAI_P1_caracteristicas.m](../E3/PAI_P1_caracteristicas.m)
- **E4.** `Integrar` compara el contraste y la homogeneidad de ambas regiones en la componente V de HSV mediante GLCM a la resolución original. [PAI_T4_textura.m](../E4/PAI_T4_textura.m)

## Referencias

- Mahmood, Z., Khan, K., Khan, U., Adil, S. H., Ali, S. S. A. y Shahzad, M. (2022). *Towards Automatic License Plate Detection*. Sensors, 22(3), 1245. Guía para analizar una región candidata del vehículo mediante criterios geométricos y de apariencia. [DOI](https://doi.org/10.3390/s22031245)
- Fan, X. y Zhao, W. (2026). *A Robust Multi-Oriented License Plate Detector and A Derived End-to-End License Plate Recognizer*. IET Image Processing. Referencia para representar la región de montaje mediante cuatro vértices. [DOI](https://doi.org/10.1049/ipr2.70272)
- LHH877. *Car Plate Detection*. Se adaptaron las máscaras HSV y las componentes conexas para proponer pares de luces rojas. [Repositorio](https://github.com/LHH877/Car_Plate_Detection/blob/main/Car_Plate_Detection.m)

Otros ejemplos consultados. [Lundgren](https://github.com/eduardolundgren/car-plate-segmentation/blob/master/src/main.m) · [MATLAB Answers](https://www.mathworks.com/matlabcentral/answers/526260-segmenting-matlab-s-car-image-discussion-conceptual) · [GMM para vídeo](https://la.mathworks.com/help/vision/ug/detecting-cars-using-gaussian-mixture-models.html) · [Awada](https://github.com/awada9201/car-license-plate-recognition-system/blob/main/ImageUpload_GUI.m)
