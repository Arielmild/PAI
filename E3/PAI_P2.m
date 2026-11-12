function [casos,evaluacion,umbral] = PAI_P2(archivoCSV,carpetaFotos)
% Problema 2: presencia de placa por contraste de histogramas RGB.
% PAI_P2 usa las anotaciones de P2 si existen. Para usar otro conjunto:
% PAI_P2(archivoCSV,carpetaFotos). Ver PROBLEMA2.md.
base=fileparts(mfilename('fullpath'));
usaFotosP1=nargin<1 || isempty(archivoCSV);
if usaFotosP1
    archivoCSV=fullfile(base,'datos_reales','anotaciones_p2.csv');
    usaFotosP1=~isfile(archivoCSV);
    if usaFotosP1, archivoCSV=fullfile(base,'datos_reales','anotaciones.csv'); end
end
if nargin<2 || isempty(carpetaFotos), carpetaFotos=fullfile(base,'img'); end
salida=fullfile(base,'resultados_p2');
if ~isfolder(salida), mkdir(salida); end

% Ajuste y prueba separados. Las fotos nunca se usan para ajustar el umbral.
cal=sinteticas("Calibracion",11,25,"Normal");
umbral=elegir_umbral(cal.PuntajeRGB,cal.TienePlaca);
prueba=sinteticas("Prueba sintetica",29,35,["Normal","Poca luz","Sombra","Reflejo"]);
real=fotografias(archivoCSV,carpetaFotos,usaFotosP1);
casos=[cal;prueba;real];
casos.PredicePlaca=casos.PuntajeRGB>=umbral;
casos.Acierto=casos.PredicePlaca==casos.TienePlaca;

cal=casos(casos.Conjunto=="Calibracion",:);
prueba=casos(casos.Conjunto=="Prueba sintetica",:);
real=casos(casos.Conjunto=="Fotos reales",:);
normal=prueba(prueba.Condicion=="Normal",:);
evaluacion=[resumir(cal,"Condicion","Condicion"); ...
    resumir(prueba,"Condicion","Condicion"); ...
    resumir(normal(normal.TienePlaca,:),"TipoPlaca","Tipo, luz normal"); ...
    resumir(normal,"Carroceria","Carroceria, luz normal"); ...
    resumir(normal(normal.TienePlaca,:),"FondoSimilar","Fondo similar, luz normal"); ...
    resumir(real,"Condicion","Total real"); ...
    resumir(real(real.TienePlaca,:),"TipoPlaca","Tipo real"); ...
    resumir(real(real.Carroceria~="Sin anotar",:),"Carroceria","Carroceria real")];
evaluacion.UmbralRGB=repmat(umbral,height(evaluacion),1);
writetable(casos,fullfile(salida,'casos.csv'));
writetable(evaluacion,fullfile(salida,'evaluacion.csv'));
grafico_prueba(prueba,umbral,fullfile(salida,'comparacion_condiciones.png'));

fprintf('Umbral de presencia: %.3f\n',umbral);
disp(evaluacion(ismember(evaluacion.Agrupacion,["Condicion","Total real"]),:));
if ~any(~real.TienePlaca)
    fprintf('Las fotos disponibles tienen placa: no se puede medir especificidad real.\n');
end
fprintf('Resultados en: %s\n',salida);
end

function T=sinteticas(conjunto,semilla,giro,condiciones)
% Recorte del plano frontal con la geometria pinhole de P1: f=4000 px, D=5 m.
W=720; H=240;
placa=proyectar(0.36,0.13,0,giro,W,H);
carro=proyectar(0.24,0.13,0.33,giro,W,H);
P=poly2mask(placa(:,1),placa(:,2),H,W);
C=poly2mask(carro(:,1),carro(:,2),H,W);
[x,y]=meshgrid(1:W,1:H);
u=(x-min(placa(:,1)))/range_local(placa(:,1));
v=(y-min(placa(:,2)))/range_local(placa(:,2));
marcas=false(H,W);
for centro=0.17:0.13:0.82, marcas=marcas | abs(u-centro)<0.022; end
marcas=marcas & v>0.24 & v<0.76 & P;

% Siete combinaciones de P1 y los dos tipos adicionales observados en fotos.
tipos=["blanco_negro","naranja_negro","naranja_blanco","amarillo_negro", ...
    "verde_negro","rojo_negro","rojo_blanco","azul_blanco","negro_blanco"];
nombres=["Blanca","Naranja","Amarilla","Verde","Roja","Azul","Negra","Gris"];
paleta=[245 245 245; 230 115 20; 245 210 35; 45 155 70; ...
        190 35 40; 36 106 180; 28 29 30; 105 105 105]/255;
fondo=[1 2 2 3 4 5 5 6 7];
textoBlanco=[false false true false false false true true true];
flujo=RandStream('mt19937ar','Seed',semilla);
N=numel(condiciones)*numel(nombres)*(1+numel(tipos));
cond=strings(N,1); tipo=cond; color=cond; similar=cond;
presencia=false(N,1); puntaje=zeros(N,1);
n=0;
for b=1:numel(nombres)
    % Para cada pintura se conserva la misma escena en ambas clases y
    % condiciones. El conjunto de prueba usa otra semilla y otro giro.
    ganancia=(0.93+0.12*rand(flujo)).*(1+0.045*(x-W/2)/(W/2)+0.025*(y-H/2)/(H/2));
    ruido=0.008*randn(flujo,H,W);
    pintura=repmat(reshape(paleta(b,:),1,1,3),H,W,1);
    for k=0:numel(tipos)
        I=pintura;
        if k>0
            for c=1:3
                canal=I(:,:,c);
                canal(P)=paleta(fondo(k),c);
                canal(marcas)=(20+225*textoBlanco(k))/255;
                I(:,:,c)=canal;
            end
        end
        I=I.*ganancia+ruido;
        for e=1:numel(condiciones)
            J=I;
            switch condiciones(e)
                case "Poca luz"
                    J=0.48*I;
                case "Sombra"
                    luz=0.55+0.45*max(0,min(1,(x-W/2-25)/85));
                    J=I.*luz;
                case "Reflejo"
                    reflejo=0.55*exp(-((x-W/2)/108).^2-((y-H/2)/52).^2);
                    J=I.*(1-reflejo)+reflejo;
            end
            n=n+1;
            cond(n)=condiciones(e); color(n)=nombres(b); presencia(n)=k>0;
            if k==0
                tipo(n)="sin_placa"; similar(n)="No aplica";
            else
                tipo(n)=tipos(k); similar(n)="No";
                if fondo(k)==b, similar(n)="Si"; end
            end
            puntaje(n)=puntuar(im2uint8(max(0,min(1,J))),P,C);
        end
    end
end
T=armar_tabla(conjunto,cond,repmat("",N,1),tipo,color,similar,presencia,puntaje);
end

function V=proyectar(ancho,alto,centro,giro,W,H)
x=centro+ancho/2*[-1;1;1;-1]; y=alto/2*[-1;-1;1;1];
z=5-x*sind(giro);
V=[(W+1)/2+4000*x*cosd(giro)./z,(H+1)/2-4000*y./z];
end

function amplitud=range_local(x)
amplitud=max(x)-min(x);
end

function T=fotografias(archivoCSV,carpetaFotos,usaFotosP1)
A=readtable(archivoCSV,'Delimiter',',','ReadVariableNames',true,'TextType','string');
colsP={'placa_x','placa_y','placa_ancho','placa_alto'};
colsC={'carro_x','carro_y','carro_ancho','carro_alto'};
if isempty(A) || ~all(ismember([{'archivo','tipo'},colsP,colsC],A.Properties.VariableNames))
    error('El CSV debe tener al menos una foto y las columnas de anotaciones de P1.');
end
n=height(A);
if usaFotosP1
    presencia=true(n,1);
else
    if ~ismember('tiene_placa',A.Properties.VariableNames) || ...
            ~all(ismember(A.tiene_placa,[0 1]))
        error('El CSV propio necesita tiene_placa: 1 si hay placa, 0 si no hay.');
    end
    presencia=logical(A.tiene_placa);
end
color=repmat("Sin anotar",n,1);
if ismember('color_carroceria',A.Properties.VariableNames)
    color=string(A.color_carroceria);
    color(ismissing(color) | strlength(strtrim(color))==0)="Sin anotar";
end
tipo=string(A.tipo); tipo(~presencia)="sin_placa";
tipo(ismissing(tipo) | strlength(strtrim(tipo))==0)="Sin anotar";
puntaje=zeros(n,1);
for j=1:n
    I=imread(fullfile(carpetaFotos,A.archivo(j)));
    [H,W,~]=size(I);
    P=rectangulo(H,W,A{j,colsP},A.archivo(j));
    C=rectangulo(H,W,A{j,colsC},A.archivo(j))&~P;
    if ~any(C(:)), error('La region de carroceria queda vacia en %s.',A.archivo(j)); end
    puntaje(j)=puntuar(I,P,C);
end
T=armar_tabla("Fotos reales",repmat("Sin controlar",n,1),string(A.archivo), ...
    tipo,color,repmat("Sin anotar",n,1),presencia,puntaje);
end

function M=rectangulo(H,W,r,archivo)
if ~isnumeric(r) || any(~isfinite(r) | r~=round(r) | r<1) || ...
        r(1)+r(3)-1>W || r(2)+r(4)-1>H
    error('Rectangulo invalido en %s (imagen de %d x %d).',archivo,W,H);
end
M=false(H,W);
M(r(2):r(2)+r(4)-1,r(1):r(1)+r(3)-1)=true;
end

function s=puntuar(I,P,C)
T=PAI_P1_caracteristicas(I,P,C);
s=T.DistanciaHistogramas(T.Espacio=="RGB");
end

function T=armar_tabla(conjunto,condicion,archivo,tipo,color,similar,presencia,puntaje)
T=table(repmat(conjunto,numel(puntaje),1),condicion,archivo,tipo,color,similar,presencia,puntaje, ...
    'VariableNames',{'Conjunto','Condicion','Archivo','TipoPlaca','Carroceria', ...
    'FondoSimilar','TienePlaca','PuntajeRGB'});
end

function umbral=elegir_umbral(s,placa)
% Cada clase aporta la mitad al criterio, aunque no tengan igual numero de casos.
u=unique(s);
candidatos=[u(1);(u(1:end-1)+u(2:end))/2;u(end)+eps(1)];
pred=s>=candidatos.';
balance=(mean(pred(placa,:),1)+mean(~pred(~placa,:),1))/2;
% Empates: preferir el umbral mayor para declarar presencia.
umbral=candidatos(find(balance==max(balance),1,'last'));
end

function R=resumir(T,columna,agrupacion)
grupos=unique(T.(columna),'stable'); n=numel(grupos);
conjunto=strings(n,1); m=zeros(n,7);
for j=1:n
    A=T(T.(columna)==grupos(j),:);
    p=A.TienePlaca; d=A.PredicePlaca;
    tp=nnz(p&d); fn=nnz(p&~d); tn=nnz(~p&~d); fp=nnz(~p&d);
    sens=tp/(tp+fn); esp=tn/(tn+fp); % 0/0 da NaN si falta una clase.
    conjunto(j)=A.Conjunto(1);
    m(j,:)=[tp fn tn fp sens esp (sens+esp)/2];
end
R=table(conjunto,repmat(agrupacion,n,1),grupos,m(:,1),m(:,2),m(:,3),m(:,4),m(:,5),m(:,6),m(:,7), ...
    'VariableNames',{'Conjunto','Agrupacion','Grupo','TP','FN','TN','FP', ...
    'Sensibilidad','Especificidad','ExactitudBalanceada'});
end

function grafico_prueba(T,umbral,destino)
cond=unique(T.Condicion,'stable');
f=figure('Color','w','Visible','off','Scrollable','off','Position',[80 80 1020 475]);
limpiar=onCleanup(@()close(f));
hold on;
colores=[0.78 0.26 0.12;0.05 0.35 0.65];
for j=1:numel(cond)
    for k=0:1
        s=sort(T.PuntajeRGB(T.Condicion==cond(j)&T.TienePlaca==logical(k)));
        desplazamiento=linspace(-0.105,0.105,numel(s))';
        h=scatter(j+0.21*(2*k-1)+desplazamiento,s,23,colores(k+1,:),'filled', ...
            'MarkerFaceAlpha',0.72,'MarkerEdgeColor','w');
        if j==1, claves(k+1)=h; end %#ok<AGROW>
    end
end
limite=yline(umbral,'k--','LineWidth',1.4);
xlim([0.5,numel(cond)+0.5]); ylim([0,1.04]);
xticks(1:numel(cond)); xticklabels(cond);
ylabel('Divergencia Jensen-Shannon en RGB');
title('Problema 2: prueba sintetica por condicion');
legend([claves,limite],{'Sin placa','Con placa',sprintf('Umbral = %.3f',umbral)}, ...
    'Location','southoutside','Orientation','horizontal');
grid on;
temporal=[tempname,'.png'];
exportgraphics(f,temporal,'Resolution',200,'Padding',12);
movefile(temporal,destino,'f');
end
