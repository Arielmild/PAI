function [decision,detalle] = Estrategia(entrada)
% Predice presencia de patente en la región de montaje que entrega Integrar.
% Estrategia() usa el ejemplo. Estrategia(ruta) o Estrategia(imagen) usa otra foto.
% Estrategia(carpeta) devuelve un vector de decisiones y una tabla por archivo.
if nargin == 0
    R = Integrar();
elseif (ischar(entrada) || (isstring(entrada) && isscalar(entrada))) && isfolder(entrada)
    [decision,detalle] = procesarCarpeta(entrada);
    if nargout == 0, disp(detalle); end
    return
else
    R = Integrar(entrada);
end

% E3 P2: umbral JSD RGB calibrado previamente con escenas sintéticas.
umbralRGB = 0.346844009431736;
decision = "indeterminada";
detalle = struct('motivo',R.estado,'umbralRGB',umbralRGB, ...
    'evidenciaColor',NaN,'evidenciaTextura',NaN,'integracion',R);

% Mahmood et al. (2022), §3.2: analizar el candidato en la región del auto.
% Fan y Zhao (2026), §3.4: usar los cuatro vértices para representar la ROI.
% Aquí se comprueba su visibilidad con el cuadrilátero estimado por E2.
if R.estado == "ok"
    if ~regionVisible(R)
        detalle.motivo = "region_geometrica_no_visible";
    elseif any(~isfinite([R.distanciaRGB,R.deltaContraste,R.deltaHomogeneidad])) ...
            || ~all(R.textura.ParesMinimos >= 1)
        detalle.motivo = "medidas_insuficientes";
    else
        detalle.evidenciaColor = R.distanciaRGB >= umbralRGB;
        % E4 P2: mayor contraste y menor homogeneidad en la región de montaje.
        detalle.evidenciaTextura = R.deltaContraste > 0 && R.deltaHomogeneidad > 0;

        % Regla propia: ambas evidencias son necesarias para predecir presencia.
        if detalle.evidenciaColor && detalle.evidenciaTextura
            decision = "con patente";
            detalle.motivo = "color_y_textura";
        else
            decision = "sin patente";
            if detalle.evidenciaColor || detalle.evidenciaTextura
                detalle.motivo = "evidencia_parcial";
            else
                detalle.motivo = "sin_evidencia_de_presencia";
            end
        end
    end
end

if nargout == 0
    fprintf('%s (%s)\n',decision,detalle.motivo);
end
end

function [decision,T] = procesarCarpeta(carpeta)
archivos = dir(carpeta);
nombres = string({archivos.name})';
extensiones = [".jpg",".jpeg",".png",".bmp",".tif",".tiff"];
nombres = sort(nombres(~[archivos.isdir]' & endsWith(nombres,extensiones,'IgnoreCase',true)));
assert(~isempty(nombres),'Estrategia:CarpetaVacia','La carpeta no contiene imágenes compatibles.');

n = numel(nombres);
decision = repmat("indeterminada",n,1);
motivo = strings(n,1);
errorImagen = strings(n,1);
medidas = nan(n,5);
for k = 1:n
    try
        [decision(k),D] = Estrategia(fullfile(carpeta,nombres(k)));
        R = D.integracion;
        motivo(k) = D.motivo;
        medidas(k,:) = [R.distanciaRGB,R.deltaContraste,R.deltaHomogeneidad, ...
            D.evidenciaColor,D.evidenciaTextura];
    catch problema
        decision(k) = "indeterminada";
        motivo(k) = "error_procesamiento";
        errorImagen(k) = string(problema.message);
    end
    if mod(k,100)==0, fprintf('Procesadas %d de %d imágenes\n',k,n); end
end
T = table(nombres,decision,motivo,medidas(:,1),medidas(:,2),medidas(:,3), ...
    medidas(:,4),medidas(:,5),errorImagen,'VariableNames', ...
    {'Archivo','Decision','Motivo','DistanciaRGB','DeltaContraste','DeltaHomogeneidad', ...
    'EvidenciaColor','EvidenciaTextura','Error'});
end

function visible = regionVisible(R)
p = R.segmentacion.verticesPlaca;
[H,W] = size(R.segmentacion.maskPlaca);
visible = isequal(size(p),[4,2]) && all(isfinite(p),'all') ...
    && ~isempty(R.geometria) && R.geometria.AreaPx2 > 0 ...
    && all(p(:,1)>=.5 & p(:,1)<=W+.5 & p(:,2)>=.5 & p(:,2)<=H+.5);
end
