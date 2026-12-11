import argparse
import csv
import json
from collections import Counter
from pathlib import Path, PurePosixPath


# Las decisiones válidas se reutilizan al validar el CSV y al construir la matriz.
DECISIONES = ("con patente", "sin patente", "indeterminada")


def nombre_archivo(ruta):
    """Normaliza rutas locales o relativas y devuelve únicamente el nombre del archivo."""
    return PurePosixPath(ruta.replace("\\", "/")).name


def cargar_coco(rutas, categoria):
    """Carga las etiquetas reales desde uno o varios archivos COCO."""
    # Usa el nombre del archivo como clave para unir etiquetas y predicciones.
    reales = {}
    for ruta in rutas:
        with ruta.open(encoding="utf-8-sig") as archivo:
            coco = json.load(archivo)

        # Localiza los IDs de las categorías cuyo nombre coincide con el solicitado.
        categorias = {
            c["id"] for c in coco["categories"] if c["name"].casefold() == categoria
        }
        if not categorias:
            raise ValueError(f"{ruta.name} no incluye la categoría {categoria!r}.")

        # COCO identifica cada imagen por ID, pero las métricas se calculan por nombre.
        imagenes = {imagen["id"]: nombre_archivo(imagen["file_name"]) for imagen in coco["images"]}
        if len(imagenes) != len(coco["images"]):
            raise ValueError(f"Hay IDs de imagen repetidos en {ruta.name}.")

        # Guarda las imágenes que tienen al menos una anotación de la categoría elegida.
        con_patente = set()
        for anotacion in coco["annotations"]:
            if anotacion["category_id"] in categorias:
                identificador = anotacion["image_id"]
                if identificador not in imagenes:
                    raise ValueError(f"Anotación sin imagen válida en {ruta.name}: {identificador}")
                con_patente.add(identificador)

        # Convierte los IDs de COCO en etiquetas booleanas: True = con patente.
        for identificador, nombre in imagenes.items():
            if nombre in reales:
                raise ValueError(f"Nombre repetido en las anotaciones: {nombre}")
            reales[nombre] = identificador in con_patente
    return reales


def cargar_predicciones(ruta):
    """Lee y valida las decisiones producidas por el modelo desde un CSV."""
    predicciones = {}
    with ruta.open(encoding="utf-8-sig", newline="") as archivo:
        filas = csv.DictReader(archivo)
        if not {"Archivo", "Decision"}.issubset(filas.fieldnames or []):
            raise ValueError("El CSV debe contener las columnas Archivo y Decision.")
        for fila in filas:
            nombre = nombre_archivo(fila["Archivo"].strip())
            decision = fila["Decision"].strip().casefold()
            if decision not in DECISIONES:
                raise ValueError(f"Decisión no reconocida para {nombre}: {decision!r}")
            if nombre in predicciones:
                raise ValueError(f"Predicción repetida para {nombre}")
            predicciones[nombre] = decision
    return predicciones


def agregar_etiquetas_manuales(reales, rutas):
    """Incorpora correcciones manuales y detecta discrepancias con las etiquetas COCO."""
    for ruta in rutas:
        with ruta.open(encoding="utf-8-sig", newline="") as archivo:
            filas = csv.DictReader(archivo)
            if not {"archivo", "tiene_placa"}.issubset(filas.fieldnames or []):
                raise ValueError(f"{ruta.name} debe contener las columnas archivo y tiene_placa.")
            for fila in filas:
                nombre = nombre_archivo(fila["archivo"].strip())
                etiqueta = fila["tiene_placa"].strip()
                # Las filas vacías representan una etiqueta pendiente y se ignoran.
                if not etiqueta:
                    continue
                if not nombre or etiqueta not in {"0", "1"}:
                    raise ValueError(f"Fila {filas.line_num} de {ruta.name}: se requiere archivo y etiqueta 0 o 1.")
                tiene_placa = etiqueta == "1"
                # Una corrección manual solo puede reemplazar una etiqueta si coincide.
                if nombre in reales and reales[nombre] != tiene_placa:
                    raise ValueError(f"Las etiquetas discrepan para {nombre}.")
                reales[nombre] = tiene_placa


def mostrar_resultados(reales, predicciones, solo_coincidencias=False):
    """Calcula la matriz de confusión y presenta las métricas por consola."""
    # Identifica archivos que existen en una fuente, pero no en la otra.
    sin_anotaciones = predicciones.keys() - reales.keys()
    sin_prediccion = reales.keys() - predicciones.keys()
    if (sin_anotaciones or sin_prediccion) and not solo_coincidencias:
        raise ValueError(
            f"Hay {len(sin_anotaciones)} predicciones sin etiqueta "
            f"y {len(sin_prediccion)} etiquetas sin predicción. "
            f"Ejemplos: {sorted(sin_anotaciones)[:2] + sorted(sin_prediccion)[:2]}. "
            "Usa --solo-coincidencias para evaluar el subconjunto anotado."
        )

    # solo-coincidencias limita el análisis a imágenes presentes en ambas fuentes.
    coincidencias = reales.keys() & predicciones.keys()
    if not coincidencias:
        raise ValueError("No hay imágenes con etiqueta y predicción en común.")
    if solo_coincidencias:
        print(f"Imágenes evaluadas: {len(coincidencias)} de {len(predicciones)} con salida en el CSV.")
        print(f"Etiquetas sin predicción: {len(sin_prediccion)}.")
        print(f"Imágenes con predicción sin etiqueta para esta matriz: {len(sin_anotaciones)}.")
        # Muestra como máximo 30 ejemplos para no saturar la salida.
        for nombre in sorted(sin_anotaciones)[:30]:
            print(f"  {nombre}")
        if len(sin_anotaciones) > 30:
            print(f"  ... y {len(sin_anotaciones) - 30} más.")
        print()

    # Agrupa las imágenes según etiqueta real y decisión predicha.
    matriz = Counter((reales[nombre], predicciones[nombre]) for nombre in coincidencias)
    # Descompone los seis casos de la matriz: reales positivos y negativos.
    vp, fn, ind_pos = (matriz[True, d] for d in DECISIONES)
    fp, vn, ind_neg = (matriz[False, d] for d in DECISIONES)
    decididas = vp + fn + fp + vn
    total = len(coincidencias)

    def fila(rotulo, valores):
        """Imprime una fila alineada de la tabla de resultados."""
        print(f"{rotulo:<24}" + "".join(f"{valor:>17}" for valor in valores))

    def razon(numerador, denominador):
        """Calcula una razón si el denominador no es cero; de lo contrario usa N/D."""
        return numerador / denominador if denominador else None

    def porcentaje(valor):
        """Formatea una razón como porcentaje, usando el separador decimal español."""
        return "N/D" if valor is None else f"{valor:.2%}".replace(".", ",")

    # Presenta primero los conteos de la matriz de confusión.
    fila("Según las etiquetas", (*DECISIONES, "total"))
    fila("Con patente anotada", (vp, fn, ind_pos, vp + fn + ind_pos))
    fila("Sin patente anotada", (fp, vn, ind_neg, fp + vn + ind_neg))
    fila("Total", (vp + fp, fn + vn, ind_pos + ind_neg, total))

    # Las métricas "balanceadas" excluyen las decisiones indeterminadas.
    sensibilidad = razon(vp, vp + fn)
    especificidad = razon(vn, vn + fp)
    balanceada = (
        (sensibilidad + especificidad) / 2
        if sensibilidad is not None and especificidad is not None
        else None
    )
    print("\nMétricas del punto 4")
    # Agrupa las métricas porque todas comparten el mismo formato de salida.
    for nombre, valor in (
        ("Cobertura de decisión", razon(decididas, total)),
        ("Exactitud entre las fotos con decisión", razon(vp + vn, decididas)),
        ("Sensibilidad entre las fotos con decisión", sensibilidad),
        ("Especificidad entre las fotos con decisión", especificidad),
        ("Exactitud balanceada entre las fotos con decisión", balanceada),
        ("Precisión de la alerta «sin patente»", razon(vn, vn + fn)),
        ("Exactitud global", razon(vp + vn, total)),
        ("Sensibilidad global", razon(vp, vp + fn + ind_pos)),
        ("Especificidad global", razon(vn, vn + fp + ind_neg)),
    ):
        print(f"{nombre:<52} {porcentaje(valor):>8}")

    # Explica cómo afectan los casos indeterminados a cada grupo de métricas.
    print(
        f"\nIndeterminadas: {ind_pos + ind_neg} ({ind_pos} con patente anotada, {ind_neg} sin anotación). "
        "Se excluyen de las métricas entre fotos con decisión y cuentan "
        "como no resueltas en las métricas globales."
    )


def main():
    """Interpreta los argumentos y selecciona el modo de evaluación."""
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("entrada", type=Path, help="Carpeta de Eval o CSV con Archivo y Decision.")
    cli.add_argument("coco", type=Path, nargs="*", help="JSON COCO al indicar un CSV explícito.")
    cli.add_argument("--categoria", default="license-plate", help="Nombre de la categoría COCO.")
    cli.add_argument("--solo-coincidencias", action="store_true",
                     help="Evalúa únicamente archivos presentes en el CSV y en las etiquetas.")
    cli.add_argument("--etiquetas-manuales", type=Path, action="append", default=[],
                     help="CSV adicional con archivo,tiene_placa (1 o 0). Se puede repetir.")
    args = cli.parse_args()
    try:
        # Primer modo: entrada es una carpeta con los nombres de archivos esperados.
        if args.entrada.is_dir():
            if args.coco:
                cli.error("Indica solo la carpeta, o bien un CSV seguido de sus JSON COCO.")
            carpeta = args.entrada
            predicciones = cargar_predicciones(carpeta / "resultados_Eval_actualizado.csv")
            archivos_coco = sorted(p for p in carpeta.glob("*.coco.json") if p.is_file())
            if not archivos_coco:
                raise ValueError(f"No se encontraron archivos *.coco.json en {carpeta}.")
            reales = cargar_coco(archivos_coco, args.categoria.strip().casefold())
            manuales = carpeta / "etiquetas_nuevas_Eval.csv"
            rutas_manuales = ([manuales] if manuales.is_file() else []) + args.etiquetas_manuales
            agregar_etiquetas_manuales(reales, rutas_manuales)

            # Resume las fuentes utilizadas antes de imprimir la matriz.
            print("Predicciones: resultados_Eval_actualizado.csv")
            print("Anotaciones COCO: " + ", ".join(p.name for p in archivos_coco))
            if rutas_manuales:
                print("Etiquetas manuales: " + ", ".join(p.name for p in rutas_manuales))
            print("\nMatriz de confusión\n")
            mostrar_resultados(reales, predicciones, solo_coincidencias=True)
            return

        # Segundo modo: entrada es un CSV explícito seguido de uno o más JSON COCO.
        if not args.coco:
            cli.error("Con un CSV explícito debes indicar al menos un JSON COCO.")
        reales = cargar_coco(args.coco, args.categoria.strip().casefold())
        agregar_etiquetas_manuales(reales, args.etiquetas_manuales)
        mostrar_resultados(reales, cargar_predicciones(args.entrada), args.solo_coincidencias)
    except (OSError, ValueError, KeyError) as error:
        cli.exit(2, f"Error de evaluación: {error}\n")


if __name__ == "__main__":
    main()
