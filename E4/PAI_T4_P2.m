function [casos,evaluacion] = PAI_T4_P2(archivoCSV,carpetaFotos)
% Tarea 4, Problema 2: detectar evidencia de placa en dos ROI conocidas.
% Regla de P1: contraste mayor Y homogeneidad menor que la carroceria.
base=fileparts(mfilename('fullpath'));
e3=fullfile(fileparts(base),'E3');
if nargin<1 || isempty(archivoCSV), archivoCSV=fullfile(e3,'datos_reales','anotaciones_p2.csv'); end
if nargin<2 || isempty(carpetaFotos), carpetaFotos=fullfile(e3,'img'); end
A=readtable(archivoCSV,'Delimiter',',','ReadVariableNames',true,'TextType','string');
cp={'placa_x','placa_y','placa_ancho','placa_alto'};
cc={'carro_x','carro_y','carro_ancho','carro_alto'};
if ~all(ismember([{'archivo','tiene_placa'},cp,cc],A.Properties.VariableNames))
    error('Se requiere archivo, tiene_placa (0/1) y las coordenadas de P1.');
end
if isempty(A) || ~all(ismember(A.tiene_placa,[0 1])) || ...
        any(ismissing(A.archivo)) || numel(unique(A.archivo))~=height(A)
    error('Se necesita una fila por foto, con nombre unico y etiqueta 0 o 1.');
end
color=repmat("Sin anotar",height(A),1);
if ismember('color_carroceria',A.Properties.VariableNames)
    color=string(A.color_carroceria);
    color(ismissing(color)|strlength(strtrim(color))==0)="Sin anotar";
end

escalas=[1 0.75 0.50 0.25];
condiciones=["Original","Sombra local","Reflejo local","Desenfoque","Patron carroceria"];
n=height(A)*(numel(escalas)+numel(condiciones)-1);
foto=strings(n,1); condicion=foto; carroceria=foto;
datos=nan(n,12); prediccion=nan(n,1); k=0;
for i=1:height(A)
    I=im2double(imread(fullfile(carpetaFotos,A.archivo(i))));
    if size(I,3)~=3, error('Se esperaba una imagen RGB: %s.',A.archivo(i)); end
    tam=size(I,[1 2]); p=A{i,cp}; c=A{i,cc};
    validar(p,tam,A.archivo(i)); validar(c,tam,A.archivo(i));
    if all(p(1:2)<c(1:2)+c(3:4) & c(1:2)<p(1:2)+p(3:4))
        error('Las regiones se solapan en %s.',A.archivo(i));
    end
    for j=1:(numel(escalas)+numel(condiciones)-1)
        s=1; J=I; nombre="Original";
        if j<=numel(escalas)
            s=escalas(j);
            if s~=1, J=imresize(I,max(1,round(s*tam)),'bilinear','Antialiasing',true); end
        else
            nombre=condiciones(j-numel(escalas)+1);
        end
        V=max(J,[],3);
        if nombre~="Original", V=perturbar(V,nombre,p,c); end
        [P,np,tp]=PAI_T4_textura(V,1,p,tam);
        [C,nc]=PAI_T4_textura(V,1,c,tam);
        dC=P(2)-C(2); dG=C(3)-P(3);
        decision=NaN;
        if isfinite(dC) && isfinite(dG), decision=double(dC>0 && dG>0); end
        k=k+1;
        foto(k)=A.archivo(i); carroceria(k)=color(i); condicion(k)=nombre;
        datos(k,:)=[s,tp(2),tp(1),np,nc,A.tiene_placa(i),P(2),C(2),P(3),C(3),dC,dG];
        prediccion(k)=decision;
    end
end
casos=[table(foto,carroceria,condicion,'VariableNames',{'Archivo','Carroceria','Condicion'}), ...
    array2table(datos,'VariableNames',{'Escala','AnchoROI','AltoROI','ParesMinROI', ...
    'ParesMinCarro','TienePlaca','ContrasteROI','ContrasteCarro','HomogeneidadROI', ...
    'HomogeneidadCarro','DeltaContraste','DeltaHomogeneidad'})];
casos.PredicePlaca=prediccion;
casos.Acierto=double(casos.TienePlaca==prediccion);
casos.Acierto(isnan(prediccion))=NaN;

original=casos(casos.Condicion=="Original",:);
nativa=original(original.Escala==1,:);
estres=casos(casos.Escala==1,:);
tamano=repmat("64 a 127 px",height(original),1);
tamano(original.AnchoROI<64)="Menos de 64 px";
tamano(original.AnchoROI>=128)="128 px o mas";
evaluacion=[resumir(original,string(original.Escala),"Escala"); ...
    resumir(original,tamano,"Ancho ROI"); ...
    resumir(nativa,nativa.Carroceria,"Carroceria a escala 1"); ...
    resumir(estres,estres.Condicion,"Condicion a escala 1")];

salida=fullfile(base,'resultados_p2');
if ~isfolder(salida), mkdir(salida); end
writetable(casos,fullfile(salida,'casos.csv'));
writetable(evaluacion,fullfile(salida,'evaluacion.csv'));
graficar(evaluacion,fullfile(salida,'comparacion.png'));
disp(evaluacion(ismember(evaluacion.Ambito,["Escala","Condicion a escala 1"]),:));
fprintf('Resultados: %s\n',salida);
end

function validar(r,tam,archivo)
if ~isnumeric(r) || any(~isfinite(r) | r~=round(r) | r<1) || ...
        r(1)+r(3)-1>tam(2) || r(2)+r(4)-1>tam(1)
    error('Rectangulo invalido en %s (%d x %d).',archivo,tam(2),tam(1));
end
end

function V=perturbar(V,nombre,p,c)
% Alteraciones controladas de V. No se usa la etiqueta de la fotografia.
if nombre=="Desenfoque"
    V=imgaussfilt(V,2);
    return
end
[x,y]=meshgrid(1:size(V,2),1:size(V,1));
r=p;
if nombre=="Patron carroceria", r=c; end
centro=r(1:2)+(r(3:4)-1)/2;
campo=exp(-((x-centro(1))/(r(3)/2)).^2-((y-centro(2))/(r(4)/2)).^2);
switch nombre
    case "Sombra local"
        V=V.*(1-0.55*campo);
    case "Reflejo local"
        V=V+0.55*campo.*(1-V);
    case "Patron carroceria"
        V=V+0.18*campo.*cos(2*pi*(x-centro(1))/8);
end
V=max(0,min(1,V));
end

function R=resumir(T,etiquetas,ambito)
grupos=unique(etiquetas,'stable'); n=numel(grupos); m=zeros(n,9);
for i=1:n
    t=T(etiquetas==grupos(i),:); g=t.TienePlaca; p=t.PredicePlaca;
    tp=nnz(g==1 & p==1); fn=nnz(g==1 & p==0);
    tn=nnz(g==0 & p==0); fp=nnz(g==0 & p==1);
    sp=nnz(g==1 & isnan(p)); sn=nnz(g==0 & isnan(p));
    sen=tp/(tp+fn); esp=tn/(tn+fp);
    m(i,:)=[tp,fn,tn,fp,sp,sn,sen,esp,(sen+esp)/2];
end
R=[table(repmat(ambito,n,1),grupos,'VariableNames',{'Ambito','Grupo'}), ...
    array2table(m,'VariableNames',{'TP','FN','TN','FP','SinMedidaPos','SinMedidaNeg', ...
    'Sensibilidad','Especificidad','ExactitudBalanceada'})];
end

function graficar(E,destino)
f=figure('Color','w','Visible','off','Scrollable','off','Position',[80 80 1150 490]);
t=tiledlayout(f,1,2,'Padding','loose','TileSpacing','loose');
a=E(E.Ambito=="Escala",:); ax=nexttile(t); hold(ax,'on'); grid(ax,'on');
x=str2double(a.Grupo);
plot(ax,x,a.Sensibilidad,'-o','LineWidth',1.6);
plot(ax,x,a.Especificidad,'-s','LineWidth',1.6);
set(ax,'XDir','reverse','XTick',sort(x)); xlim(ax,[0.2 1.05]); ylim(ax,[0 1.06]);
xlabel(ax,'Escala relativa'); ylabel(ax,'Fracción de aciertos'); title(ax,'Fotos a distintas escalas');
legend(ax,{'Sensibilidad','Especificidad'},'Location','southoutside','Orientation','horizontal');
a=E(E.Ambito=="Condicion a escala 1",:); ax=nexttile(t); grid(ax,'on');
bar(ax,[a.Sensibilidad,a.Especificidad]); ylim(ax,[0 1.06]);
xticks(ax,1:height(a)); xticklabels(ax,a.Grupo); xtickangle(ax,25);
ylabel(ax,'Fracción de aciertos'); title(ax,'Alteraciones controladas a escala 1');
legend(ax,{'Sensibilidad','Especificidad'},'Location','southoutside','Orientation','horizontal');
title(t,'Problema 2: evidencia de placa usando textura');
temporal=[tempname,'.png']; exportgraphics(f,temporal,'Resolution',180,'Padding',12);
movefile(temporal,destino,'f'); close(f);
end
