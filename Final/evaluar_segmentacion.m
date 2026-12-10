function resultados = evaluar_segmentacion(archivoCSV,carpetaFotos)
% Compara la región propuesta con las cajas manuales de E3.
% Las anotaciones se usan para medir, después de segmentar cada fotografía.
A = readtable(archivoCSV,'TextType','string');
cols = {'placa_x','placa_y','placa_ancho','placa_alto'};
assert(all(ismember([{'archivo'},cols],A.Properties.VariableNames)), ...
    'evaluar_segmentacion:Columnas','El CSV debe usar las columnas de placa de E3.');
n = height(A);
tienePlaca = nan(n,1);
if ismember('tiene_placa',A.Properties.VariableNames), tienePlaca = A.tiene_placa; end
estado = strings(n,1);
referencia = strings(n,1);
cobertura = zeros(n,1);
iou = zeros(n,1);
for k = 1:n
    [~,~,S] = Segmentar(fullfile(carpetaFotos,A.archivo(k)),false);
    estado(k) = S.estado;
    referencia(k) = S.referencia;
    [H,W] = size(S.maskPlaca);
    r = A{k,cols};
    validateattributes(r,{'numeric'},{'vector','integer','positive','finite'});
    x = r(1)+(0:r(3)-1);
    y = r(2)+(0:r(4)-1);
    assert(x(end)<=W && y(end)<=H,'evaluar_segmentacion:Caja', ...
        'La anotación de %s excede la imagen.',A.archivo(k));
    inter = nnz(S.maskPlaca(y,x));
    area = r(3)*r(4);
    cobertura(k) = inter/area;
    iou(k) = inter/(area+nnz(S.maskPlaca)-inter);
end
resultados = table(A.archivo,tienePlaca,estado,referencia,cobertura,iou, ...
    'VariableNames',{'Archivo','TienePlaca','Estado','Referencia','Cobertura','IoU'});
end
