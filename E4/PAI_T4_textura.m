function [f,nMin,tam] = PAI_T4_textura(J,d,r,tamOriginal)
% Mismas medidas en P1 y P2: [sigma, contraste, homogeneidad].
% Se incluyen centros de pixel dentro del rectangulo transformado.
factor=[size(J,2),size(J,1)]./fliplr(tamOriginal);
primero=ceil((r(1:2)-1).*factor+0.5);
ultimo=ceil((r(1:2)+r(3:4)-1).*factor+0.5)-1;
R=J(primero(2):ultimo(2),primero(1):ultimo(1));
tam=size(R); [h,w]=size(R);
f=[NaN NaN NaN]; nMin=0;
if isempty(R), return; end
f(1)=std(R(:),1);
if h<=d || w<=d, return; end % Debe haber pares en las cuatro direcciones.
nMin=(h-d)*(w-d);
L=16;
q=min(L,1+floor(L*R));
offsets=d*[0 1;-1 1;-1 0;-1 -1];
[i,j]=ndgrid(0:L-1,0:L-1);
dif=abs(i-j); porDireccion=zeros(4,2);
for k=1:4
    dy=offsets(k,1); dx=offsets(k,2);
    y=max(1,1-dy):min(h,h-dy);
    x=max(1,1-dx):min(w,w-dx);
    a=q(y,x); b=q(y+dy,x+dx);
    P=accumarray([a(:),b(:)],1,[L L])/numel(a);
    porDireccion(k,:)=[sum(dif.^2.*P,'all'),sum(P./(1+dif),'all')];
end
f(2:3)=mean(porDireccion,1);
end
