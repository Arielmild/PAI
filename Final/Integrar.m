function R = Integrar(entrada,mostrar)
% Reúne las características de E2, E3 y E4 para una fotografía.
% Integrar() muestra el ejemplo, Integrar(ruta) o Integrar(imagen) usa otra foto.
repo = fileparts(fileparts(mfilename('fullpath')));
if nargin < 1
    entrada = fullfile(repo,'E3','img','imagen_4.jpg');
    if ~isfile(entrada), entrada = fullfile(fileparts(repo),'img','imagen_4.jpg'); end
    assert(isfile(entrada),'Integrar:SinImagen','Indica una foto con Integrar(entrada).');
end
if nargin < 2, mostrar = nargout == 0; end
if ischar(entrada) || isstring(entrada)
    opciones = {};
    formato = imfinfo(entrada);
    if strcmpi(formato(1).Format,'jpg')
        opciones = {'AutoOrient',true};
    end
    [I,mapa] = imread(entrada,opciones{:});
    if ~isempty(mapa), I = ind2rgb(I,mapa); end
    carpeta = "C:\ruta\a\tu\carpeta";
    exts = ["*.jpg","*.jpeg","*.png","*.tif","*.tiff","*.bmp"];

    archivos = [];
    for k = 1:numel(exts)
        archivos = [archivos; dir(fullfile(carpeta, exts(k)))]; %#ok<AGROW>
    end

    resultados = cell(numel(archivos), 1);
    for k = 1:numel(archivos)
        rutaImagen = fullfile(archivos(k).folder, archivos(k).name);
        resultados{k} = Integrar(rutaImagen, false);
    end
else
    I = entrada;
end
if ismatrix(I), I = repmat(I,1,1,3); end

rutaAnterior = path;
restaurarRuta = onCleanup(@() path(rutaAnterior));
addpath(fullfile(repo,'E2'),fullfile(repo,'E3'),fullfile(repo,'E4'));
[roi,caja,S] = Segmentar(I,mostrar);

R = struct('estado',S.estado,'segmentacion',S,'roiPlaca',roi,'bboxPlaca',caja, ...
    'geometria',table(),'color',table(),'distanciaRGB',NaN,'textura',table(), ...
    'deltaContraste',NaN,'deltaHomogeneidad',NaN);

% E2 — medidas de la proyección en la foto original.
if ~isempty(caja)
    medidas = PAI_E2_medir_placa(S.verticesPlaca);
    R.geometria = array2table([medidas,S.angulo], 'VariableNames', ...
        {'AnchoPx','AltoIzqPx','AltoDerPx','AreaPx2','AsimetriaPct','AnguloGrados'});
end

if S.estado == "ok"
    % E3 — divergencia de histogramas RGB y demás medidas por espacio de color.
    R.color = PAI_P1_caracteristicas(I,S.maskPlaca,S.maskCarroceria);
    R.distanciaRGB = R.color.DistanciaHistogramas(R.color.Espacio == "RGB");

    % E4 — textura en V a resolución original y paso de un píxel.
    V = max(im2double(I),[],3);
    [montaje,paresMontaje] = PAI_T4_textura(V,1,caja,size(V));
    [carroceria,paresCarroceria] = PAI_T4_textura(V,1,S.bboxCarroceria,size(V));
    R.textura = array2table([montaje,paresMontaje;carroceria,paresCarroceria], ...
        'RowNames',{'Montaje','Carroceria'}, ...
        'VariableNames',{'Sigma','Contraste','Homogeneidad','ParesMinimos'});
    R.deltaContraste = montaje(2)-carroceria(2);
    R.deltaHomogeneidad = carroceria(3)-montaje(3);
end

if nargout == 0
    disp("Estado de la segmentación: "+R.estado);
    if ~isempty(R.geometria), disp(R.geometria); end
    if ~isempty(R.color), disp(R.color); disp(R.textura); end
end
end
