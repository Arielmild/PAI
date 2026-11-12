function [medidas,resumen,adaptacion] = PAI_T4_P1(archivoCSV,carpetaFotos)
% Tarea 4, Problema 1: textura de placa y carroceria en regiones conocidas.
% PAI_T4_P1 reutiliza las nueve anotaciones con placa de E3.
% Para otras fotos: PAI_T4_P1(archivoCSV,carpetaFotos).
base=fileparts(mfilename('fullpath'));
e3=fullfile(fileparts(base),'E3');
if nargin<1 || isempty(archivoCSV), archivoCSV=fullfile(e3,'datos_reales','anotaciones.csv'); end
if nargin<2 || isempty(carpetaFotos), carpetaFotos=fullfile(e3,'img'); end
A=readtable(archivoCSV,'Delimiter',',','ReadVariableNames',true,'TextType','string');
colsP={'placa_x','placa_y','placa_ancho','placa_alto'};
colsC={'carro_x','carro_y','carro_ancho','carro_alto'};
if ~all(ismember([{'archivo','tipo'},colsP,colsC],A.Properties.VariableNames))
    error('El CSV debe tener archivo, tipo y las coordenadas de placa y carroceria de T3.');
end
if ismember('tiene_placa',A.Properties.VariableNames), A=A(A.tiene_placa==1,:); end
if isempty(A) || any(ismissing(A.archivo)) || numel(unique(A.archivo))~=height(A)
    error('Se necesita una fila por fotografia con placa y nombres de archivo unicos.');
end

escalas=[1 0.75 0.50 0.25];
canales=["HSV-V","HSI-I"];
config=["Base d1","Fijo d4","Adaptado d4","ROI 75%"];
columnas={'Escala','FraccionROI','PasoPx','AnchoPlaca','AltoPlaca','AnchoCarro','AltoCarro', ...
    'ParesMinPlaca','ParesMinCarro','SigmaPlaca','SigmaCarro','DifSigma', ...
    'ContrastePlaca','ContrasteCarro','DifContraste', ...
    'HomogeneidadPlaca','HomogeneidadCarro','DifHomogeneidad'};
n=height(A)*numel(canales)*(3*numel(escalas)+1);
archivo=strings(n,1); tipo=archivo; canal=archivo; configuracion=archivo;
datos=nan(n,numel(columnas)); fila=0;

for i=1:height(A)
    I=im2double(imread(fullfile(carpetaFotos,A.archivo(i))));
    if size(I,3)~=3, error('Se esperaba una imagen RGB: %s.',A.archivo(i)); end
    tam=size(I,[1 2]);
    p=A{i,colsP}; c=A{i,colsC};
    validar_rect(p,tam,A.archivo(i)); validar_rect(c,tam,A.archivo(i));
    for s=escalas
        tamNuevo=max(1,round(s*tam));
        J=I;
        if s~=1, J=imresize(I,tamNuevo,'bilinear','Antialiasing',true); end
        % Componentes del avance E4: maximo RGB (V), promedio RGB (I).
        componentes={max(J,[],3),mean(J,3)};
        pasos=[1 4 max(1,round(4*s)) 1];
        for e=1:2
            for k=1:(3+(s==1))
                rP=p; rC=c; fraccion=1;
                if k==4
                    fraccion=0.75;
                    rP=centro_roi(p,fraccion); rC=centro_roi(c,fraccion);
                end
                [a,np,tamP]=PAI_T4_textura(componentes{e},pasos(k),rP,tam);
                [b,nc,tamC]=PAI_T4_textura(componentes{e},pasos(k),rC,tam);
                comparacion=[a;b;abs(a-b)];
                fila=fila+1;
                archivo(fila)=A.archivo(i); tipo(fila)=string(A.tipo(i));
                canal(fila)=canales(e); configuracion(fila)=config(k);
                datos(fila,:)=[s,fraccion,pasos(k),fliplr(tamP), ...
                    fliplr(tamC),np,nc,comparacion(:)'];
            end
        end
    end
end
medidas=[table(archivo,tipo,canal,configuracion, ...
    'VariableNames',{'Archivo','Tipo','Canal','Configuracion'}), ...
    array2table(datos,'VariableNames',columnas)];
[resumen,adaptacion]=resumir(medidas,escalas,canales,config);
salida=fullfile(base,'resultados_p1');
if ~isfolder(salida), mkdir(salida); end
writetable(medidas,fullfile(salida,'medidas_por_foto.csv'));
writetable(resumen,fullfile(salida,'resumen_escala.csv'));
writetable(adaptacion,fullfile(salida,'comparacion_adaptacion.csv'));
graficar_base(medidas,escalas,canales,salida);
graficar_adaptacion(adaptacion,canales,salida);
fprintf('Problema 1: %d fotos con placa, %d filas de mediciones.\n',height(A),height(medidas));
fprintf('Resultados en: %s\n',salida);
end

function validar_rect(r,tam,archivo)
if ~isnumeric(r) || any(~isfinite(r) | r~=round(r) | r<1) || ...
        r(1)+r(3)-1>tam(2) || r(2)+r(4)-1>tam(1)
    error('Rectangulo invalido en %s (%d x %d).',archivo,tam(2),tam(1));
end
end

function r=centro_roi(r,f)
nuevo=max(1,round(f*r(3:4)));
r=[r(1:2)+floor((r(3:4)-nuevo)/2),nuevo];
end

function [R,B]=resumir(T,escalas,canales,config)
metricas=["Sigma","Contraste","Homogeneidad"];
n=numel(canales)*(3*numel(escalas)+1)*numel(metricas);
canal=strings(n,1); modo=canal; metrica=canal;
r=nan(n,8); j=0;
for c=canales
    for k=config
        for s=escalas
            t=T(T.Canal==c & T.Configuracion==k & T.Escala==s,:);
            if isempty(t), continue; end
            for m=metricas
                a=t.(m+"Placa"); b=t.(m+"Carro"); d=abs(a-b);
                ok=isfinite(d);
                orden=a>b;
                if m=="Homogeneidad", orden=a<b; end
                j=j+1; canal(j)=c; modo(j)=k; metrica(j)=m;
                r(j,:)=[s,t.PasoPx(1),height(t),nnz(ok),median(d(ok)), ...
                    nnz(orden&ok),median(t.AltoPlaca),median(t.AltoCarro)];
            end
        end
    end
end
R=[table(canal,modo,metrica,'VariableNames',{'Canal','Configuracion','Metrica'}), ...
    array2table(r,'VariableNames',{'Escala','PasoPx','NFotos','NValidas','MedianaDif', ...
    'NOrdenEsperado','MedianaAltoPlaca','MedianaAltoCarro'})];

% Comparacion pareada: misma foto y referencia a escala 1, d=4.
n=numel(canales)*(numel(escalas)-1)*2;
canal=strings(n,1); metrica=canal; r=nan(n,9); j=0;
for c=canales
    for s=escalas(2:end)
        ref=grupo(T,c,"Fijo d4",1);
        fijo=grupo(T,c,"Fijo d4",s);
        adap=grupo(T,c,"Adaptado d4",s);
        % Los tres grupos conservan el mismo orden del CSV de anotaciones.
        for m=metricas(2:3)
            x=ref.("Dif"+m); y=fijo.("Dif"+m); z=adap.("Dif"+m);
            ok=isfinite(x)&isfinite(y)&isfinite(z);
            j=j+1; canal(j)=c; metrica(j)=m;
            r(j,:)=[s,nnz(isfinite(y)),nnz(isfinite(z)),nnz(ok), ...
                median(x(ok)),median(y(ok)),median(z(ok)), ...
                median(abs(y(ok)-x(ok))),median(abs(z(ok)-x(ok)))];
        end
    end
end
B=[table(canal,metrica,'VariableNames',{'Canal','Metrica'}), ...
    array2table(r,'VariableNames',{'Escala','NValFijo','NValAdaptado','NPareadas', ...
    'MedianaDifRef','MedianaDifFijo','MedianaDifAdaptado','ErrorMedianoFijo','ErrorMedianoAdaptado'})];
end

function G=grupo(T,canal,modo,s)
G=T(T.Canal==canal & T.Configuracion==modo & T.Escala==s,:);
end

function graficar_base(T,escalas,canales,salida)
f=figure('Color','w','Visible','off','Scrollable','off','Position',[80 80 1200 460]);
t=tiledlayout(f,1,3,'Padding','loose','TileSpacing','loose');
col=[0.06 0.35 0.64;0.79 0.31 0.13];
metricas=["Sigma","Contraste","Homogeneidad"];
for k=1:3
    ax=nexttile(t); hold(ax,'on'); grid(ax,'on');
    for c=1:2
        v=[];
        for s=escalas
            A=grupo(T,canales(c),"Base d1",s);
            v=[v,A.("Dif"+metricas(k))]; %#ok<AGROW>
        end
        ok=all(isfinite(v),2);
        plot(ax,escalas,median(v(ok,:),1),'-o','Color',col(c,:), ...
            'LineWidth',1.7,'DisplayName',sprintf('%s (n=%d)',canales(c),nnz(ok)));
    end
    title(ax,metricas(k)); ylabel(ax,'Mediana de |placa - carrocería|');
    eje_escala(ax,escalas);
    legend(ax,'Location','southoutside','Orientation','horizontal');
end
title(t,'Separación por escala | mismas fotos en cada curva | paso de 1 píxel');
guardar(f,fullfile(salida,'01_separacion_escala.png'));
end

function graficar_adaptacion(B,canales,salida)
f=figure('Color','w','Visible','off','Scrollable','off','Position',[80 80 1040 720]);
t=tiledlayout(f,2,2,'Padding','loose','TileSpacing','loose');
for m=["Contraste","Homogeneidad"]
    for c=canales
        a=B(B.Canal==c & B.Metrica==m,:);
        ax=nexttile(t); hold(ax,'on'); grid(ax,'on');
        plot(ax,a.Escala,a.ErrorMedianoFijo,'-o','LineWidth',1.7,'DisplayName','4 px fijos');
        plot(ax,a.Escala,a.ErrorMedianoAdaptado,'-s','LineWidth',1.7,'DisplayName','Paso adaptado');
        eje_escala(ax,a.Escala);
        title(ax,m+" · "+c); ylabel(ax,'Error mediano en la separación');
    end
end
lg=legend(ax,'Orientation','horizontal'); lg.Layout.Tile='south';
title(t,'Cambio respecto a escala 1 y 4 px | comparación pareada por escala');
guardar(f,fullfile(salida,'02_paso_adaptado.png'));
end

function eje_escala(ax,s)
set(ax,'XDir','reverse','XTick',sort(s),'XLim',[min(s)-0.04 max(s)+0.04]);
xlabel(ax,'Escala relativa');
end

function guardar(f,destino)
% Evita el fallo de exportgraphics al escribir directamente sobre un PNG.
temporal=[tempname,'.png'];
exportgraphics(f,temporal,'Resolution',180,'Padding',12);
movefile(temporal,destino,'f');
close(f);
end
