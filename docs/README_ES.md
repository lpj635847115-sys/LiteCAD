# LiteCAD — Caja de Herramientas CAD Ligera y de Código Abierto

![License](https://img.shields.io/badge/License-MIT-green.svg)
![Language](https://img.shields.io/badge/Language-AutoLISP%20%2F%20DCL-blue.svg)
![Platform](https://img.shields.io/badge/CAD-AutoCAD%20%7C%20ZWCAD%20%7C%20GstarCAD-orange.svg)
![ZeroBinary](https://img.shields.io/badge/Security-100%25%20Plaintext%20Source-brightgreen.svg)

**[简体中文](../README.md) | [English](../README_EN.md) | [日本語](./README_JA.md) | [한국어](./README_KO.md) | Español | [Deutsch](./README_DE.md) | [Русский](./README_RU.md)**

**LiteCAD** es una caja de herramientas de productividad en AutoLISP/DCL 100 % en texto plano y de código abierto para **AutoCAD**, **ZWCAD** y **GstarCAD** — diseñada bajo los principios de ligereza, cero instalación, cero binarios compilados y cero conflictos con los atajos nativos.

---

## ¿Por qué LiteCAD?

Los paquetes CAD masivos suelen presentar tres problemas recurrentes en el trabajo diario multidisciplinar:
1. **Exceso de comandos**: Cientos de archivos y más de 300 comandos especializados generan una curva de aprendizaje alta y a menudo sobrescriben atajos nativos de CAD.
2. **Binarios cerrados**: La lógica principal queda oculta en archivos `.vlx`, `.dll` o instaladores `.exe` imposibles de auditar y propensos a falsos positivos de antivirus.
3. **Instalación poco portable**: Los instaladores dependientes de versiones específicas dificultan migrar entre equipos o cambiar a plataformas DWG alternativas.

**La solución de LiteCAD:**
- **Enfoque Pareto (35 comandos de alto impacto)**: Reúne las tareas repetitivas más costosas de arquitectura, ingeniería civil, instalaciones, estructuras, topografía y mecánica en **6 módulos principales + 2 utilidades de experiencia**.
- **Panel visual de control (`LC`)**: No hace falta memorizar comandos — basta escribir **`LC`** para abrir un panel DCL de dos columnas y lanzar cualquier herramienta con un clic.
- **100 % código fuente legible**: Solo archivos `.lsp` y `.dcl`. Sin `.exe`, `.dll` ni `.vlx` — cero alertas de antivirus y personalización inmediata.
- **Núcleo seguro con UNDO y protección de OSNAP**: Cada comando opera dentro de un bloque `UNDO` con gestor local `*error*`. Pulsar `ESC` a mitad de ejecución restaura siempre `OSMODE` y demás variables del sistema, y todo se revierte con un solo `Ctrl+Z`.

> **Nota sobre el idioma de la interfaz**: Todos los nombres de comando (`LC`, `LCZ`, `LCSTAT`, etc.) son universales y funcionan en cualquier versión de idioma de AutoCAD, ZWCAD y GstarCAD. Los mensajes interactivos y etiquetas del panel DCL están actualmente en chino simplificado; puede utilizar directamente la referencia completa en español a continuación.

---

## Inicio rápido en 30 segundos

### Opción 1: Arrastrar y soltar (Recomendado)
1. Descargue o clone este repositorio en una carpeta local (por ejemplo, `D:\LiteCAD`).
2. Abra **AutoCAD (2008–2026)**, **ZWCAD** o **GstarCAD**.
3. Arrastre **`LiteCAD.lsp`** directamente sobre el área de dibujo (la primera vez fuera de las rutas de soporte solicitará ubicar `LiteCAD.lsp` una sola vez y recordará la carpeta permanentemente).
4. Escriba **`LC`** y pulse `Enter` para abrir el panel visual.
5. **Dibujo de prueba instantáneo**: En un dibujo en blanco ejecute **`LCDEMO`** para generar en 1 segundo un entorno interactivo de 6 zonas y probar todas las funciones clave.

### Opción 2: Carga automática al iniciar CAD
1. Ejecute `APPLOAD` en CAD.
2. En **Grupo de inicio (Startup Suite)**, haga clic en **Contenido...** → **Añadir...** y seleccione `LiteCAD.lsp`.

### Opción 3: Paquete portable de un solo archivo (Opcional)
Para combinar todos los módulos y el panel DCL en un único `.lsp` autónomo (o generar una versión ANSI/GBK para AutoCAD 2008–2020), ejecute en PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\build_bundle.ps1 -IncludeGbk
```

Los paquetes listos para descargar también están disponibles en [GitHub Releases](https://github.com/lpj635847115-sys/LiteCAD/releases).

---

## Referencia completa de comandos (35 comandos)

> Consejo: Escriba **`LC`** para abrir el panel visual o **`LCHELP`** para ver el resumen en la línea de comandos.

### 1. Control de capas y limpieza de dibujos (`src/layer_clean.lsp`)
| Comando | Función | Problema que resuelve |
| :--- | :--- | :--- |
| **`LCZ`** | Aplanar a `Z=0` | Restablece elevaciones y coordenadas Z no nulas en entidades seleccionadas o en todo el dibujo, corrigiendo fallos de `FILLET`, `TRIM` y mediciones |
| **`LCPURGE`** | Limpieza profunda | Elimina segmentos de longitud cero y textos vacíos, purga definiciones sin uso y borra `RegApps` que provocan congelamientos al copiar/pegar |
| **`LCLOFF`** | Apagar capa por clic | Haga clic de forma continua en entidades para desactivar sus capas (protegiendo automáticamente la capa actual) |
| **`LCLISO`** | Aislar capas seleccionadas | Mantiene visibles solo las capas de los objetos seleccionados y oculta el resto |
| **`LCLON`** | Activar y descongelar todo | Activa y descongela todas las capas del dibujo en un solo paso |
| **`LCLMRG`** | Fusionar capas por clic | Seleccione una entidad de origen y otra de destino para migrar todos los objetos y purgar la capa vacía |
| **`LCLCUR`** | Capa actual por clic | Haga clic en un objeto para convertir su capa en la capa actual (descongela y activa la capa si hace falta, uso continuo) |

### 2. Edición de texto, numeración y cálculo (`src/text_num.lsp`)
| Comando | Función | Problema que resuelve |
| :--- | :--- | :--- |
| **`LCNUM`** | Numeración incremental inteligente | Detecta prefijo/sufijo y conserva ceros a la izquierda (p. ej. `J-01 → J-02 → ... → J-10`); permite reemplazar textos o insertar nuevos |
| **`LCSUM`** | Suma rápida de textos numéricos | Extrae valores de textos mixtos (p. ej. `S=128.5m2`), calcula cantidad, suma, promedio, mínimo/máximo y permite escribir el total en el plano |
| **`LCCALC`** | Aritmética por lotes en textos | Aplica `+ / - / * / /` a cotas o números (p. ej. sumar `+0.300` a todas las cotas `EL +3.600m`) conservando prefijos, decimales y signo `+` |
| **`LCALIGN`** | Alineación y espaciado de textos | Alinea textos sueltos a izquierda, centro o derecha mediante su caja envolvente, o los distribuye verticalmente a paso uniforme |
| **`LCAFFIX`** | Prefijo y sufijo por lotes | Añade prefijos y/o sufijos a textos `TEXT` y `MTEXT` seleccionados |
| **`LCTCOPY`** | Brocha de contenido de texto | Copia el contenido de un texto o atributo sobre múltiples textos destino manteniendo posición, altura, rotación y capa originales |
| **`LCTJOIN`** | Unir textos fragmentados | Une fragmentos dispersos (típicos al importar PDF a DWG) en orden natural de lectura (de arriba abajo y de izquierda a derecha) |
| **`LCFIND`** | Buscar y reemplazar por área | Reemplazo rápido en una sola pasada en textos y atributos seleccionados (o todo el plano), inmune a bucles infinitos |
| **`LCTHT`** | Unificar altura de texto | Seleccione `TEXT`/`MTEXT` y asigne una altura única a todos (por defecto la del primer objeto) |

### 3. Mediciones e intercambio bidireccional Excel/CSV (`src/stat_table.lsp`)
| Comando | Función | Problema que resuelve |
| :--- | :--- | :--- |
| **`LCSTAT`** | Resumen general de mediciones | Agrupa por capa y tipo/bloque para contabilizar unidades, longitudes reales de curvas y áreas cerradas; exporta tabla CAD y/o `.csv` |
| **`LCT2CSV`** | Tabla de líneas y texto a Excel | Reconstruye tablas CAD dibujadas con líneas y textos sueltos mediante agrupamiento adaptativo de filas/columnas y exporta `.csv` |
| **`LCCSV2T`** | Importar CSV a tabla CAD nativa | Lee archivos `.csv` locales y dibuja una tabla vectorial editable con anchos de columna automáticos (sin objetos OLE borrosos) |
| **`LCCRD`** | Exportación masiva de coordenadas | Extrae vértices de polilíneas o puntos, etiqueta `P1, P2...` y exporta tablas en formato CAD `(X,Y)` o topográfico `(N=Y,E=X)` |
| **`LCIMPCRD`** | Importar coordenadas CSV y trazar | Lee coordenadas `.csv`/`.txt`, dibuja puntos y etiquetas, conecta polilíneas abiertas o cerradas y hace zoom automático a la zona |

### 4. Mejoras de dibujo y acotación (`src/draw_dim.lsp`)
| Comando | Función | Problema que resuelve |
| :--- | :--- | :--- |
| **`LCAREA`** | Etiquetar área y perímetro | Inserta anotaciones centradas de área (`S`) y perímetro (`L`) en contornos cerrados con conversión `mm → m²/m` o escala `1:1` |
| **`LCCEN`** | Ejes de centro automáticos | Carga el tipo de línea `CENTER` y traza ejes en cruz rojos proporcionales sobre círculos, arcos, elipses o rectángulos |
| **`LCDIMALIGN`** | Alinear cotas | Alinea cotas lineales o alineadas desordenadas sobre una única línea de referencia mediante proyección normal |
| **`LCBOX`** | Caja envolvente mínima | Dibuja el rectángulo mínimo que envuelve cualquier conjunto complejo con desfase exterior opcional e informa ancho × alto |

### 5. Índice de planos, división por lotes y atributos (`src/sheet_catalog.lsp`)
| Comando | Función | Problema que resuelve |
| :--- | :--- | :--- |
| **`LCCAT`** | Índice automático de planos | Ordena múltiples cajetines del espacio modelo (arriba→abajo, izquierda→derecha), extrae código/título/escala y genera tabla CAD + `.csv` |
| **`LCSPLIT`** | Dividir cajetines a DWGs | Exporta múltiples planos del espacio modelo a archivos individuales `<N>_<Código>_<Título>.dwg` sin alterar el dibujo original |
| **`LCBATCHATTR`** | Edición masiva de atributos | Actualiza simultáneamente una etiqueta de atributo (p. ej. `DATE`, `REV`, `PROJECT`) en decenas de cajetines |

### 6. Mantenimiento de bloques y reparación topológica (`src/block_topo.lsp`)
| Comando | Función | Problema que resuelve |
| :--- | :--- | :--- |
| **`LCBLKBASE`** | Cambiar punto base en sitio | Reubica el punto base de un bloque compensando matemáticamente todas sus inserciones (rotación, escala no uniforme, simetría y atributos) con **desplazamiento cero** |
| **`LCBLKREP`** | Reemplazo masivo de bloques | Sustituye bloques antiguos por uno nuevo preservando punto de inserción, escala, rotación, capa y atributos coincidentes |
| **`LCJ`** | Unión rápida a polilínea | Une líneas, arcos y polilíneas contiguas en un paso con tolerancia configurable (`PEDITACCEPT=1`) |
| **`LCOVER`** | Eliminar duplicados | Algoritmo puro AutoLISP `O(N log N)` sin Express Tools que elimina líneas superpuestas (directas o invertidas), arcos, círculos y textos repetidos |
| **`LCGAP`** | Detector de huecos de contorno | Localiza extremos abiertos que impiden crear sombreados (`HATCH`) y los marca con círculos rojos en la capa `LC_GAP_MARK` (incluye borrado rápido) |

### Experiencia y personalización (`src/ux_tools.lsp`)
| Comando | Función | Problema que resuelve |
| :--- | :--- | :--- |
| **`LCDEMO`** | Generar dibujo de demostración | Crea en 1 segundo 6 zonas interactivas con ejemplos reales para probar cada comando inmediatamente |
| **`LCALIAS`** | Interruptor de alias de 2 letras | Activa o desactiva 12 alias rápidos sin conflictos (`ZZ`, `QH`, `BG`, `CF`, etc.) recordando su preferencia |

---

## Desarrollo, verificación y licencia

Antes de abrir un Pull Request, ejecute la suite de verificación estática (consulte [CONTRIBUTING.md](../CONTRIBUTING.md)):

```powershell
powershell -ExecutionPolicy Bypass -File .\tests\verify_lisp.ps1
```

Distribuido bajo la [Licencia MIT](../LICENSE).
