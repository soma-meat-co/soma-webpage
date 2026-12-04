# ADR-013: Closure table de ancestros de carpetas

- **Estado:** Aceptado
- **Fecha:** 2026-12-02
- **Autor:** Javier
- **Relacionado con:** [ADR-011](./ADR-011-folders-and-area-inheritance.md)

---

## Contexto

ADR-011 resuelve la herencia de áreas al leer, con una CTE recursiva. La implementación de la lectura restringida (`20261202003831_document_serch.sql`) concentró ese cálculo en `all_folder_effective_areas()`, que tiene dos problemas de costo:

1. **Calcula todo el árbol.** Parte de todas las filas de `folder_areas` y baja por todos los subárboles, aunque después solo se use el área del usuario. El costo crece con el total de carpetas, no con lo que el usuario puede ver.
2. **Se repite varias veces por request.** `readable_folder_ids()`, `folder_effective_areas()`, `visible_folder_ids()`, las políticas de `documents` y `folders` y los RPCs la recorren cada uno por su cuenta. Abrir una carpeta recorre el árbol completo 3–4 veces.

Además, `visible_folder_ids()` necesita un segundo recorrido recursivo **hacia arriba** para incluir los ancestros como camino de navegación.

Con decenas de carpetas no se nota. Pero el costo de cada request crece de forma lineal con el árbol completo, y se quiere resolver antes de seguir construyendo sobre estas funciones.

## Decisión

Se agrega la tabla `folder_ancestors`, una **closure table** con la estructura del árbol:

| Columna | Qué guarda |
|---|---|
| `folder_id` | La carpeta. |
| `ancestor_id` | Uno de sus ancestros, o ella misma. |
| `depth` | Niveles entre las dos (`0` = la misma carpeta, `1` = padre, …). |

- Una fila por cada par (carpeta, ancestro), incluida la carpeta consigo misma con `depth = 0`.
- PK `(folder_id, ancestor_id)` para subir desde una carpeta e índice `(ancestor_id, folder_id)` para bajar desde un ancestro.
- FKs a `folders(id)` con `ON DELETE CASCADE`. Como `folders.parent_id` es `ON DELETE RESTRICT`, solo se borran hojas, y el cascade limpia sus filas.
- RLS activo **sin políticas** y sin privilegios para `anon` ni `authenticated`. Solo la leen funciones `SECURITY DEFINER`.

### Qué la mantiene

Triggers en `folders`, en la base de datos, para que ningún `INSERT` o `UPDATE` directo los pueda saltar:

| Evento | Qué hace |
|---|---|
| `AFTER INSERT` | Inserta `(id, id, 0)` y copia los ancestros del padre con `depth + 1`. |
| `AFTER UPDATE OF parent_id` | Borra los pares (subárbol, ancestros anteriores) y crea los pares (subárbol, ancestros del nuevo padre). Corre después de `folders_prevent_cycle`, que ya rechazó los ciclos. |
| `DELETE` | No necesita trigger: lo resuelve el `ON DELETE CASCADE`. |

### Qué no cambia de ADR-011

- **La herencia de áreas sigue sin materializarse.** `folder_ancestors` solo guarda la estructura del árbol. Las áreas se leen en vivo de `folder_areas` en cada consulta, así que asignar o quitar un área a una carpeta no requiere mantenimiento.
- Las reglas de herencia (baja por el árbol, es unión, documentos sin carpeta) siguen iguales.
- Las políticas RLS no cambian: siguen llamando a `readable_folder_ids()`, `visible_folder_ids()` y `area_document_ids()` por nombre.

### Cómo quedan las lecturas

Todas pasan a ser joins con índices, sin recursión:

| Función | Antes | Después |
|---|---|---|
| `readable_folder_ids()` | CTE sobre todo el árbol, filtrada al final | Área del usuario → `folder_areas(area_id)` → `folder_ancestors(ancestor_id)` |
| `folder_effective_areas(p_folder_id)` | CTE sobre todo el árbol | `folder_ancestors(folder_id)` de esa carpeta → `folder_areas` |
| `visible_folder_ids()` | CTE recursiva hacia arriba | `ancestor_id` de `folder_ancestors` para la semilla |
| `all_folder_effective_areas()` | Fuente única del cálculo | Se elimina |

`folder_effective_areas()` cambia de firma: recibe la carpeta y regresa sus áreas efectivas, en lugar de regresar todos los pares (carpeta, área) visibles. Ambos RPCs solo la usaban para una carpeta a la vez.

La ruta (breadcrumb) de `get_folder_documents` se queda con su CTE hacia arriba. Recorre O(profundidad) desde una sola carpeta y el RPC es `SECURITY INVOKER`, así que no puede leer `folder_ancestors`.

Se agregan también los índices `folder_areas(area_id)` y `document_areas(area_id)`. Sus PK empiezan por la otra columna, y sin estos índices filtrar por el área del usuario recorre la tabla completa.

## Alternativas descartadas

- **Optimizar la CTE (partir del área del usuario).** Reduce el recorrido a lo que el usuario puede leer y no cambia el esquema. Pero sigue habiendo recursión en cada request, subir por los ancestros sigue siendo un segundo recorrido y las áreas efectivas de una carpeta requieren otra CTE hacia arriba.
- **Materialized path con `ltree`.** Requiere una extensión, las etiquetas de `ltree` no aceptan UUID con guiones y mover una carpeta reescribe el path de todos sus descendientes. Las consultas son menos explícitas que un join.
- **Materializar las áreas efectivas en una tabla.** Leer sería lo más rápido posible, pero la tabla tendría que actualizarse al asignar o quitar áreas, que es la operación más frecuente, y también al mover carpetas. Es justo la alternativa que ADR-011 descarta: una segunda fuente de verdad de la herencia.

## Razón

- **Costo proporcional a lo que el usuario ve**, no al tamaño del árbol.
- **Sin recursión en la lectura**, en los dos sentidos: bajar para heredar y subir para el camino.
- **Sigue habiendo una sola fuente de verdad para las áreas.** La tabla nueva solo depende de `folders.parent_id`, que cambia poco, y se mantiene sola con triggers.

## Consecuencias

- Tamaño: ~carpetas × profundidad promedio. En un árbol normal son pocas filas por carpeta.
- Mover una carpeta cuesta O(tamaño del subárbol). Es aceptable porque mover carpetas es una operación de admin y poco frecuente.
- La tabla depende de que los triggers sean correctos. Si alguna vez se desincroniza, se puede reconstruir desde `folders` con la misma CTE del backfill de la migración.
- Una función nueva que necesite herencia o ancestros debe usar `folder_ancestors`, no una CTE recursiva sobre `folders`.
- Esto actualiza la razón de "costo bajo" de ADR-011 (CTE evaluada una vez por consulta): la lectura ya no depende del tamaño del árbol.
