function m = PAI_E2_medir_placa(p)
% Vértices [x y] en orden superior izq., superior der., inferior der., inferior izq.
% Salida [ancho, alto izquierdo, alto derecho, área, asimetría porcentual].
w = max(p(:,1))-min(p(:,1));
lh = abs(p(4,2)-p(1,2));
rh = abs(p(3,2)-p(2,2));
a = polyarea(p(:,1),p(:,2));
if w < 1e-8, w = 0; a = 0; end % Vista exactamente de canto.
m = [w,lh,rh,a,100*(rh-lh)/lh];
end
