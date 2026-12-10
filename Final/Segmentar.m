function [roiPlaca,bboxPlaca,info] = Segmentar(entrada,mostrar)
% Segmenta el auto principal y propone la zona donde se montaría la patente.
% entrada: ruta o matriz. Segmentar() busca el ejemplo en las carpetas locales.
% bboxPlaca, bboxAuto y bboxCarroceria: [x y ancho alto], en píxeles
% desde 1, como en E3/E4. Las máscaras están en la imagen original.
% info.bboxCandidata contiene la caja que inicializa el contorno.
% info.estado indica disponibilidad de regiones. info.referencia indica qué
% componente las orientó. Los focos se devuelven como [x, y, alto aparente].
if nargin < 1
    repo = fileparts(fileparts(mfilename('fullpath')));
    entrada = fullfile(repo,'Final','img','imagen_22.jpg');
    if ~isfile(entrada), entrada = fullfile(fileparts(repo),'img','imagen_4.jpg'); end
    assert(isfile(entrada),'Segmentar:SinImagen', ...
        'Indica una foto con Segmentar(entrada) o agrega E3/img/imagen_4.jpg.');
end
if nargin < 2, mostrar = nargout == 0; end
if ischar(entrada) || isstring(entrada)
    opciones = {};
    formato = imfinfo(entrada);
    if strcmpi(formato(1).Format,'jpg')
        opciones = {'AutoOrient',true};
    end
    [img,mapa] = imread(entrada,opciones{:});
    if ~isempty(mapa), img = ind2rgb(img,mapa); end
else
    img = entrada;
end
validateattributes(img,{'uint8','uint16','single','double','logical'}, ...
    {'real','nonempty','nonsparse','finite'});
if ismatrix(img), img = repmat(img,1,1,3); end
assert(ndims(img)==3 && size(img,3)==3,'Segmentar:Imagen','Se requiere una imagen RGB o gris.');

[H,W,~] = size(img);
vacia = false(H,W);
info = struct('estado',"sin_contorno",'referencia',"",'maskAuto',vacia,'bboxAuto',[], ...
    'bboxCandidata',[], ...
    'segmentoParachoques',[],'focos',[],'angulo',NaN,'verticesPlaca',[], ...
    'maskPlaca',vacia,'maskCarroceria',vacia,'bboxCarroceria',[]);
roiPlaca = [];
bboxPlaca = [];

% Trabajar en una escala común y recuperar coordenadas de la foto original.
I = imresize(im2single(img),min(1,340/max(H,W)));
J = rgb2gray(I);
[h,w] = size(J);
b = [];
focos = [];
if min(h,w) >= 24 && max(J,[],'all')-min(J,[],'all') > .02
    [b,semilla] = cajaVehiculo(J);
    focos = lucesRojas(I,b);
    if ~isempty(focos)
        b = cajaEntreLuces(focos,h,w);
        if ~isempty(semilla)
            semilla = semilla & mascaraCaja(b,h,w);
            if nnz(semilla)<.40*prod(b(3:4)), semilla = []; end
        end
    elseif ~isempty(b) && b(3)>.55*w && b(4)<.65*b(3) && b(2)<.38*h ...
            && abs(b(1)+b(3)/2-w/2)<.18*w
        % En un frente cercano, una pieza ancha arriba puede ser solo el capó
        % y el parabrisas. Dar espacio hacia abajo para buscar el parachoques.
        b(4) = min(h-b(2)+1,round(.73*b(3)));
        semilla = [];
    end
end
if ~isempty(b)
    escala = [W/w,H/h];
    original = @(q) (q-.5).*escala+.5;
    info.bboxCandidata = [(b(1:2)-1).*escala+1,b(3:4).*escala];
    [gx,gy] = imgradientxy(imgaussfilt(J,.75),'sobel');
    yDetalle = bordeInferior(gx,b);
    M = contorno(I,b,semilla,yDetalle);
    info.maskAuto = imresize(M,[H W],'nearest');
    info.bboxAuto = caja(info.maskAuto);
    info.estado = "sin_referencia";

    [p,c,linea] = regiones(J,img,hypot(gx,gy),M,yDetalle,focos);
    if ~isempty(p)
        info.referencia = "parachoques";
        if ~isempty(linea), info.segmentoParachoques = original(linea); end
        if ~isempty(focos)
            info.focos = [original(focos(:,1:2)),focos(:,3)*escala(2)];
            info.referencia = "focos";
        end
        d = diff(original(linea),1,1);
        if ~isempty(focos), d = diff(info.focos(:,1:2),1,1); end
        info.angulo = atan2d(d(2),d(1));
        p = original(p);
        info.verticesPlaca = p;
        info.maskPlaca = poly2mask(p(:,1),p(:,2),H,W);
        bboxPlaca = caja(info.maskPlaca);
        if ~isempty(bboxPlaca)
            x = bboxPlaca(1)+(0:bboxPlaca(3)-1);
            y = bboxPlaca(2)+(0:bboxPlaca(4)-1);
            roiPlaca = img(y,x,:);
            info.estado = "sin_muestra";
        end
        if ~isempty(c)
            c = original(c);
            info.maskCarroceria = poly2mask(c(:,1),c(:,2),H,W);
            % E4 usa una caja completa. Exigirla también en la escala original.
            if any(info.maskCarroceria & (~info.maskAuto | mascaraCaja(bboxPlaca,H,W)),'all')
                info.maskCarroceria = vacia;
            end
            info.bboxCarroceria = caja(info.maskCarroceria);
            if ~isempty(bboxPlaca) && ~isempty(info.bboxCarroceria), info.estado = "ok"; end
        end
    end
end

if mostrar
    figure('Name','Segmentación para localizar la patente','Color','w');
    tiledlayout(1,3,'TileSpacing','compact','Padding','compact');
    nexttile; imshow(img); hold on;
    if ~isempty(info.bboxCandidata)
        rectangle('Position',info.bboxCandidata+[ -.5,-.5,0,0], ...
            'EdgeColor','w','LineStyle',':');
    end
    visboundaries(info.maskAuto,'Color','c','EnhanceVisibility',false);
    linea = info.segmentoParachoques;
    if ~isempty(linea), plot(linea(:,1),linea(:,2),'y-','LineWidth',1.5); end
    if ~isempty(info.focos), plot(info.focos(:,1),info.focos(:,2),'yo-','LineWidth',1.5); end
    visboundaries(info.maskPlaca,'Color','g','EnhanceVisibility',false);
    visboundaries(info.maskCarroceria,'Color','m','EnhanceVisibility',false);
    title('Contorno, referencia y regiones');
    nexttile; imshow(info.maskAuto); title('Máscara del auto');
    nexttile;
    if isempty(roiPlaca)
        axis off; title('Sin región candidata');
    else
        imshow(roiPlaca); title('Región esperada de la patente');
    end
end
end

function [b,semilla] = cajaVehiculo(J)
% Cap. 4: Canny, cierre, relleno y componentes conexas. Se priorizan
% regiones compactas cuyo contorno tiene respaldo en los bordes originales.
[H,W] = size(J);
[E,umbral] = edge(J,'Canny',[],1.2);
fuertes = edge(J,'Canny',min(.98,1.25*umbral),1.2);
cerca = bwdist(E) <= 2;
b = [];
semilla = [];
mejor = -Inf;
mascaras = cell(0,1);
for radio = unique(max(2,round([.012,.026]*min(H,W))))
    cerrado = imclose(fuertes,strel('disk',radio));
    rellenas = imfill(cerrado,'holes') & ~cerrado;
    rellenas = bwareaopen(rellenas,max(9,round(.0012*H*W)));
    mascaras{end+1} = imfill(imclose(rellenas,strel('disk',radio+1)),'holes'); %#ok<AGROW>
end
se = strel('disk',2);
for corte = [.24,.48,.72]
    claro = J >= corte;
    mascaras{end+1} = imfill(imclose(imopen(claro,se),se),'holes'); %#ok<AGROW>
    mascaras{end+1} = imfill(imclose(imopen(~claro,se),se),'holes'); %#ok<AGROW>
end
for k = 1:numel(mascaras)
    B = mascaras{k};
    regiones = regionprops(B,'BoundingBox','Area','Extent','Solidity','PixelIdxList');
    for j = 1:numel(regiones)
        s = regiones(j);
        r = s.BoundingBox;
        ancho = r(3); alto = r(4);
        aspecto = ancho/alto;
        contactos = nnz([r(1)<=.5,r(2)<=.5,r(1)+ancho>=W+.5,r(2)+alto>=H+.5]);
        if ancho < .15*W || alto < .095*H || ancho*alto > .72*H*W || contactos>=2 ...
                || aspecto < .78 || aspecto > 3.6 || s.Extent < .47 || s.Solidity < .58
            continue
        end
        M = false(H,W);
        M(s.PixelIdxList) = true;
        perimetro = bwperim(M);
        [y,x] = find(perimetro);
        centro = r(1:2)+[ancho,alto]/2;
        u = (x-centro(1))/ancho;
        v = (y-centro(2))/alto;
        lado = 1+(u>=0);
        vertical = abs(v)>abs(u);
        lado(vertical) = 3+(v(vertical)>=0);
        soporte = accumarray(lado,double(cerca(perimetro)),[4,1],@mean,0);
        if min(soporte)<.16 || mean(soporte)<.39, continue; end
        yPreferida = .51-.07*(H>W);
        distancia = norm(centro./[W,H]-[.50,yPreferida]);
        valor = .40*mean(soporte)+.14*min(soporte)+.16*s.Extent ...
            + .50*sqrt(s.Area/(H*W))-.75*distancia-.16*abs(log(aspecto/1.55))-.16*contactos;
        if valor > mejor
            mejor = valor;
            b = [ceil(r(1:2)),ancho,alto];
            semilla = M;
        end
    end
end
end

function b = cajaEntreLuces(focos,H,W)
% Escala E2 a partir de la separación aparente entre las luces.
sep = focos(2,1)-focos(1,1);
y = mean(focos(:,2));
inicio = max([1,1],floor([focos(1,1)-.17*sep,y-.72*sep]));
fin = min([W,H],ceil([focos(2,1)+.17*sep,y+.52*sep]));
b = [inicio,fin-inicio+1];
end

function yDetalle = bordeInferior(gx,b)
% Referencia y búsqueda dentro de la franja inferior de la misma caja.
filas = b(2)+(round(.62*(b(4)-1)):b(4)-1);
columnas = b(1)+(round(.20*(b(3)-1)):round(.80*(b(3)-1)));
perfil = smoothdata(mean(abs(gx(filas,columnas)),2),'movmean',3);
ultimo = find(perfil >= .45*max(perfil),1,'last');
yDetalle = filas(ultimo);
end

function M = contorno(I,b,semilla,yDetalle)
% Seguir los bordes a partir del centro y la escala de la caja candidata.
[h,w,~] = size(I);
t = (0:179)*pi/90;
r = (.62:.016:1.28)';
abajo = max(sin(t),0);
centro = b(1:2)+(b(3:4)-1)/2;
x = centro(1) + (b(3)/2)*r*cos(t);
y = centro(2) + (b(4)/2)*r*sin(t);
G = max(cat(3,imgradient(imgaussfilt(I(:,:,1),.8)), ...
    imgradient(imgaussfilt(I(:,:,2),.8)),imgradient(imgaussfilt(I(:,:,3),.8))),[],3);
A = min(interp2(G,x,y,'linear',0)/.7,1);
A = (circshift(A,[0,-1])+2*A+circshift(A,[0,1]))/4;
costo = -.95*A + .75*(r-1).^2 ...
    + 2.5*(max(0,(y-yDetalle)/b(4))).^2.*abajo.^4;
if ~isempty(semilla)
    distancia = interp2(bwdist(bwperim(semilla)),x,y,'linear',Inf);
    costo = costo + .35*min(distancia/5,1);
end
costo(x<1 | x>w | y<1 | y>h) = 4;

pasos = -4:4;
indices = (1:numel(r))';
vecinos = indices+pasos;
validos = vecinos>=1 & vecinos<=numel(r);
vecinos = max(1,min(numel(r),vecinos));
mejor = Inf;
for inicio = 1:6:numel(r)
    D = Inf(size(r)); D(inicio) = costo(inicio,1);
    anterior = zeros(numel(r),numel(t));
    for k = 2:numel(t)
        candidatos = D(vecinos)+.032*abs(pasos);
        candidatos(~validos) = Inf;
        [valores,p] = min(candidatos,[],2);
        D = valores+costo(:,k);
        anterior(:,k) = vecinos(sub2ind(size(vecinos),indices,p));
    end
    D(abs(indices-inicio)>max(pasos)) = Inf;
    [total,fin] = min(D+.032*abs(indices-inicio));
    if total < mejor
        mejor = total;
        camino = zeros(size(t)); camino(end) = fin;
        for k = numel(t):-1:2, camino(k-1) = anterior(camino(k),k); end
    end
end
idx = sub2ind(size(x),camino,1:numel(t));
M = poly2mask(x(idx),y(idx),h,w);
end

function [P,C,linea] = regiones(J,img,G,M,yDetalle,focos)
P = []; C = []; linea = zeros(0,2);
b = caja(M);
if isempty(b), return; end
[H,W] = size(J);
x = b(1); y = b(2); w = b(3); h = b(4);
xGuia = x+(w-1)/2;
limite = min(yDetalle,y+h-1+.08*h);
yGuia = max(y+.35*h,limite-.22*h);

ancho = .27*w;
asimetria = 0;
if ~isempty(focos)
    d = diff(focos(:,1:2),1,1);
    separacion = norm(d);
    u = d/separacion;
    v = [-u(2),u(1)];
    % E2, ecuación para el eje proyectado usando alturas aparentes.
    alturas = focos(:,3);
    % Mantener el eje cerca del punto medio en las vistas casi frontales.
    alfa = .5+.5*(alturas(1)/sum(alturas)-.5);
    % La zona de montaje trasera suele quedar entre las luces o bajo ellas.
    centro = focos(1,1:2)+alfa*d+.06*separacion*v;
    ancho = .34*separacion;
    asimetria = diff(alturas)/mean(alturas)*ancho/(2*separacion);
else
    linea = bordeParachoques(J,b,xGuia,yGuia,limite);
    if isempty(linea), return; end
    u = diff(linea);
    u = u/norm(u);
    v = [-u(2),u(1)];
    % En vista frontal la línea orienta el recorte y el centro viene del auto.
    centro = [xGuia,yGuia];
end

alto = ancho*130/360;
% Franja central que abarca maletero y parachoques. La máscara impide que
% un rectángulo del pavimento compita con el soporte de montaje.
superior = [x,y+round(.24*h)];
inferior = [x+w-1,min(H,y+h-1+round(.05*h))];
escala = [size(img,2)/W,size(img,1)/H];
inicio = floor((superior-1).*escala);
fin = min([size(img,2),size(img,1)],ceil(inferior.*escala));
recorte = im2single(rgb2gray(img(inicio(2)+1:fin(2),inicio(1)+1:fin(1),:)));
factor = min(2,min(escala));
fino = imresize(recorte,round(fliplr(inferior-superior+1)*factor));
escalaRecorte = [size(fino,2),size(fino,1)]./(fin-inicio);
factor = escala.*escalaRecorte;
guiaLocal = ((centro-.5).*escala-inicio).*escalaRecorte+.5;
centros = imdilate(M,strel('disk',max(1,round(.05*h))));
centros = imresize(centros(superior(2):inferior(2),superior(1):inferior(1)),size(fino),'nearest');
[centro,ancho,alto] = ajustarRegion(fino,centros,guiaLocal, ...
    ancho*factor(1),alto*factor(2),w*factor(1),h*factor(2));
centro = ((centro-.5)./escalaRecorte+inicio)./escala+.5;
ancho = ancho/factor(1);
alto = alto/factor(2);
P = vertices(centro,u,v,ancho+6,alto+max(1,.10*alto),asimetria);

% E3/E4 usan una muestra próxima de pintura. Buscar una caja completa
% dentro de la máscara, separada del recorte de patente.
zonaPlaca = mascaraCaja(caja(poly2mask(P(:,1),P(:,2),H,W)),H,W);
zonaMuestra = imerode(M,ones(3)) & ~zonaPlaca;
mejor = Inf;
desplazamientos = [1.25,2.2,3.3];
if ~isempty(focos), desplazamientos = [1.25,-1.25,2.2,-2.2]; end
for arriba = desplazamientos
    for lado = [0,-.8,.8]
        centroMuestra = centro+lado*ancho*u-arriba*alto*v;
        q = vertices(centroMuestra,[1,0],[0,1],.78*ancho,.48*alto,0);
        m = poly2mask(q(:,1),q(:,2),H,W);
        if nnz(m)<8 || any(m & ~zonaMuestra,'all'), continue; end
        costo = mean(G(m))+.012*abs(arriba)+.018*abs(lado);
        if costo < mejor, C = q; mejor = costo; end
    end
end
end

function linea = bordeParachoques(J,b,xGuia,yGuia,limite)
linea = zeros(0,2);
[H,W] = size(J);
x = b(1); w = b(3); h = b(4);
E = edge(J,'Canny');
E(1:max(1,round(yGuia-.22*h)),:) = false;
E(min(H,round(yGuia+.24*h)):end,:) = false;
E(:,[1:x-1,x+w:W]) = false;
[A,T,R] = hough(E,'Theta',[-90:2:-68,68:2:88]);
if ~any(A,'all'), return; end
picos = houghpeaks(A,16,'Threshold',ceil(.23*max(A(:))));
tramos = houghlines(E,T,R,picos,'FillGap',max(2,round(.065*w)), ...
    'MinLength',max(5,round(.15*w)));
mejor = -Inf;
for k = 1:numel(tramos)
    tramo = tramos(k);
    s = sortrows([tramo.point1;tramo.point2]);
    d = diff(s);
    medio = mean(s,1);
    costo = min(norm(d)/w,.57) - abs(medio(2)-limite)/h ...
        - .75*abs(medio(1)-xGuia)/w - .009*abs(atan2d(d(2),d(1)));
    if costo > mejor, linea = s; mejor = costo; end
end
end

function focos = lucesRojas(I,b)
% Inspirado en las máscaras HSV y componentes del ejemplo de LHH877.
% La escala de la pareja se mide en la foto, también si la caja cortó un foco.
focos = [];
HSV = rgb2hsv(I);
R = I(:,:,1);
tonoRojo = (HSV(:,:,1)<.10 | HSV(:,:,1)>.94);
excesoRojo = R-max(I(:,:,2:3),[],3);
rojo = tonoRojo & HSV(:,:,2)>.12 & excesoRojo>.016;
saturado = tonoRojo & HSV(:,:,2)>.32 & excesoRojo>.055;
[H,W,~] = size(I);
se = strel('disk',max(1,round(.008*W)));
T = [regionprops('table',imclose(rojo,se),'BoundingBox','Centroid','Area','Extent'); ...
     regionprops('table',imclose(saturado,se),'BoundingBox','Centroid','Area','Extent')];
if isempty(T), return; end
c = T.Centroid; dim = T.BoundingBox(:,3:4);
valida = all(dim>=2,2) & dim(:,1)<=.23*W & dim(:,2)<=.34*H ...
    & T.Area>=6 & T.Extent>=.34 & c(:,2)>.20*H & c(:,2)<.79*H;
c = c(valida,:); dim = dim(valida,:);
sep = c(:,1)'-c(:,1);
[i,j] = find(sep >= .12*W & abs(c(:,2)'-c(:,2)) <= .13*sep ...
    & abs(log(dim(:,2)'./dim(:,2))) <= log(2.1) & abs(log(dim(:,1)'./dim(:,1))) <= log(2.5) ...
    & min(dim(:,1),dim(:,1)')>=.026*sep & max(dim(:,1),dim(:,1)')<=.50*sep ...
    & min(dim(:,2),dim(:,2)')>=.035*sep & max(dim(:,2),dim(:,2)')<=.48*sep);
if isempty(i), return; end
medios = (c(i,:)+c(j,:))/2;
separacion = c(j,1)-c(i,1);
simetria = abs(log(dim(i,2)./dim(j,2)));
costo = 1.2*abs(medios(:,1)/W-.50) + .6*abs(medios(:,2)/H-.53) ...
    + abs(c(i,2)-c(j,2))./separacion + .15*simetria ...
    - .12*separacion/W + .8*max(0,1.34*separacion/W-.90);
if ~isempty(b)
    centroCaja = b(1:2)+b(3:4)/2;
    costo = costo+.24*abs(medios(:,1)-centroCaja(1))/W;
end
[menor,k] = min(costo);
if menor <= .30, focos = [c([i(k),j(k)],:),dim([i(k),j(k)],2)]; end
end

function [centro,ancho,alto] = ajustarRegion(J,centros,guia,ancho,alto,w,h)
% Rectángulos cercanos permiten ajustar el soporte geométrico. Se mide
% la silueta del componente, sin usar el contraste de sus caracteres.
centro = guia;
mejor = .61;
se = strel('rectangle',[3,5]);
% Mahmood et al., §3.2: cierre y geometría de la región candidata.
% El cierre horizontal reúne fragmentos de un mismo soporte.
E = edge(J,'Canny');
[gx,gy] = imgradientxy(J,'sobel');
trazos = E & abs(gx)>abs(gy);
seBordes = strel('rectangle',[3,max(3,round(.17*ancho))]);
mascaras = {imfill(imclose(E,seBordes),'holes')};
for umbral = .22:.11:.88
    clara = J >= umbral;
    mascaras{end+1} = imfill(imclose(clara,se),'holes'); %#ok<AGROW>
    mascaras{end+1} = imfill(imclose(~clara,se),'holes'); %#ok<AGROW>
end
for m = 1:numel(mascaras)
    S = regionprops(mascaras{m},'BoundingBox','Centroid','Extent');
    for k = 1:numel(S)
        r = S(k).BoundingBox;
        aspecto = r(3)/r(4);
        if r(3)<.075*w || r(3)>.42*w || r(4)<3 || aspecto<1.7 || aspecto>4.8 || S(k).Extent<.65
            continue
        end
        c = S(k).Centroid;
        if ~centros(round(c(2)),round(c(1))), continue; end
        d = ((c(1)-guia(1))/(.36*w))^2+((c(2)-guia(2))/(.50*h))^2;
        if d>1, continue; end
        xs = ceil(r(1)+.12*r(3)):floor(r(1)+.88*r(3));
        ys = ceil(r(2)+.18*r(4)):floor(r(2)+.82*r(4));
        evidencia = min(1,mean(trazos(ys,xs),'all')/.14);
        valor = .75*S(k).Extent + .29*evidencia - .24*abs(log(aspecto/(360/130))) - .24*d;
        if valor > mejor
            mejor = valor;
            centro = c; ancho = 1.10*r(3); alto = 1.10*r(4);
        end
    end
end
end

function p = vertices(centro,u,v,ancho,alto,asimetria)
lados = [-1;1;1;-1];
alturas = alto*(1+asimetria*lados)/2;
p = centro + (lados*u)*ancho/2 + (([-1;-1;1;1].*alturas)*v);
end

function m = mascaraCaja(b,H,W)
m = false(H,W);
if ~isempty(b), m(b(2)+(0:b(4)-1),b(1)+(0:b(3)-1)) = true; end
end

function b = caja(mask)
[y,x] = find(mask);
b = [];
if ~isempty(x), b = [min(x),min(y),max(x)-min(x)+1,max(y)-min(y)+1]; end
end
