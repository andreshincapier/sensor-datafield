# Sensor Page — data field para Garmin Edge 850

Data field de Connect IQ que muestra, en una franja, los sensores de la bici: **potenciómetro, radar,
cambio electrónico (Di2) y banda de pulso**. Cada uno con su arco de batería, su imagen dentro y su
lectura debajo, al estilo de la franja de sensores del Wahoo ELEMNT ROAM.

Es un proyecto aparte de Workout Page y Ride Page (otra carpeta y otra app, con su propio
identificador): se pueden instalar a la vez. El campo y el menú siguen el idioma del Edge, con
español e inglés disponibles e inglés como predeterminado. Los ajustes de Connect IQ también están
traducidos a ambos idiomas.

## Capturas

Los cuatro sensores conectados en el simulador del Edge 850.

| Vista | Modo claro | Modo oscuro |
|---|---|---|
| Casilla ancha | ![Cuatro sensores en fila, modo claro](shots/cuatro-sensores.png) | ![Cuatro sensores en fila, modo oscuro](shots/cuatro-sensores-oscuro.png) |
| Media casilla | ![Cuatro sensores en cuadrícula 2 × 2, modo claro](shots/media-casilla.png) | ![Cuatro sensores en cuadrícula 2 × 2, modo oscuro](shots/media-casilla-oscura.png) |

## Estado

| | |
|---|---|
| Compila sin avisos con comprobación de tipos estricta (`-l 3`) para `edge850` | ✅ |
| 29 pruebas unitarias: historial, lecturas, batería, toques, diseño y tamaños de lectura, diagnóstico, margen de pila, ajustes, visibilidad, tema e identificación por Bluetooth | ✅ en el simulador |
| Una sola instancia: fila de cuatro en una casilla ancha (420 × 118), cuadrícula 2 × 2 en media casilla (209 × 118 a 122), áreas táctiles por celda | ✅ en el simulador, con toques reales |
| Conexión, desconexión y reconexión; arco e icono grises sin texto cuando el sensor se desconecta | ✅ en el simulador, con sensores guionizados |
| Registro de diagnóstico: tamaño real de cada casilla, bordes tapados y lo que pinta cada bloque; por sensor, conexión, identificador, fuente de batería y dato | ✅ en el simulador; en el Edge, por leer |
| 1, 2, 3 y 4 bloques; sensor nunca conectado ausente; conectado → gris → reconectado; historial tras reabrir | ✅ en el simulador, con sensores guionizados |
| `0 W` y el coche con `0` mantienen el bloque activo; batería desconocida, estado ANT+ y porcentaje Bluetooth | ✅ en el simulador, con sensores guionizados |
| Toques reales en la pantalla del simulador (potencia y pulso cambian; radar, Di2 y la parte vacía de la casilla se dejan al Edge) | ✅ en el simulador |
| Menú de ajustes en el dispositivo (visibilidad, baterías e identificación Bluetooth, con toques reales) | ✅ en el simulador |
| El `.prg` de entrega con los datos de actividad del propio simulador: sin sensores → potencia y pulso → se cortan los datos: los dos en gris → vuelven; toques | ✅ en el simulador (sin identificador de sensor ni batería: el simulador no los da) |
| **Dispositivo real** | La versión anterior se instala y dibuja en tu Edge 850 (foto de la pantalla de Música); esta, ❌ sin probar en él |
| Estado real de los canales ANT+ (`getDeviceState()`), identificadores y batería ANT+ de potenciómetro y radar | ❌ sin probar (el simulador no simula sensores ANT+) |
| Vehículos del radar y alertas nativas del radar mientras el campo está en pantalla | ❌ sin probar |
| Batería por Bluetooth de potenciómetro, radar y banda | ❌ sin probar en el Edge |
| Batería del Di2 (ANT+ o Bluetooth) y dientes de plato y piñón | ❌ sin probar |
| Ajustes desde la app Connect IQ | ❌ sin probar (hace falta instalar desde la tienda; el menú del propio Edge no pasa por ella) |

Memoria: unos 64 KB de los 124 KB que el Edge 850 da a un data field (medido en el simulador con la
versión de demostración, que lleva además los sensores guionizados).

## Qué muestra

Por defecto se muestra un bloque por cada tipo de sensor que está **conectado** o que **lo estuvo alguna
vez**, en este orden: potenciómetro, radar, Di2 y pulso. Los bloques visibles se reparten el espacio.
En **Qué mostrar** puedes elegir la lectura, la batería, ambos datos u ocultar el sensor por completo.
El campo sigue el modo claro u oscuro que el Edge aplica a la pantalla de datos, incluso al cambiar
de modo durante una actividad.

### El arco: la batería

Un arco de 270°, abierto por abajo, igual para los cuatro sensores.

| Lo que da el sensor | Lo que se ve |
|---|---|
| Porcentaje real | El arco se rellena en proporción: verde, ámbar con 20 % o menos, rojo con 10 % o menos |
| Solo un estado ANT+ | Se rellena el 100 %, 80 %, 60 %, 20 % o 10 % del arco según el estado (nueva, buena, OK, baja o crítica). Es una aproximación visual. |
| Nada todavía | Pista gris. La imagen y la lectura siguen activas |
| Sin conexión | Pista gris uniforme e icono atenuado. |

### La lectura

Las lecturas se centran debajo de sus arcos, en fila o en cuadrícula. Las cifras y el signo `×`
usan Roboto seminegrita de 19 px y solo se reducen si la lectura no cabe. El rayo, el coche, el
plato y el corazón se dibujan a la misma altura junto al texto.

| Sensor | Lectura | Sin dato |
|---|---|---|
| Potenciómetro | ⚡ vatios (`Activity.Info.currentPower`). `0` es una lectura | `—` |
| Radar | Coche negro con faros claros (colores invertidos en modo oscuro) y número de vehículos detrás, incluido `0` (`AntPlus.BikeRadar.getRadarInfo()`) | `Radar` |
| Di2 | Plato gris junto a `50×17` cuando el Edge conoce los dientes del plato y el piñón | `Di2` |
| Pulso | ♥ pulsaciones (`Activity.Info.currentHeartRate`) | `—` |
| Cualquiera, sin conexión | Espacio en blanco | |

### Toques

| Dónde | Qué hace |
|---|---|
| Bloque de potencia (conectado) | instantánea → media de 3 s → media de 10 s → instantánea. Junto al valor aparece `3 s` o `10 s` |
| Bloque de pulso (conectado) | pulsaciones ↔ zona (`Z3`), con las zonas de ciclismo de tu perfil |
| Radar, Di2, bloques grises o sin lectura visible, fuera de los bloques | El toque se deja al Edge, que muestra sus controles de siempre |

Las medias se siguen calculando aunque no se muestren. Un segundo sin lectura no cuenta como cero: se
deja fuera, y si faltan demasiadas (más de una de tres, más de tres de diez) sale `—`.

El área táctil de cada bloque es su celda: en una fila, su columna, desde arriba hasta un poco por
debajo de la lectura; en la cuadrícula 2 × 2 de media casilla, su cuarto de casilla. Se recalcula en
cada dibujo, así que sigue a los bloques cuando cambia cuántos hay o el tamaño de la casilla.

## Conectado, sin conexión, historial

- **Conectado** es lo que dice el canal: el canal ANT+ del Edge está siguiendo a un sensor
  (`getDeviceState()` = `DEVICE_STATE_TRACKING`), o la actividad está recibiendo sus datos. Que un sensor
  esté emparejado con el Edge no cuenta. `0 W`, cero vehículos o una marcha que no cambia son datos, no
  desconexiones. Los datos de la actividad pueden faltar hasta 4 s antes de dar el sensor por perdido.
- **Sin conexión**: el bloque sigue ahí, en gris, con el último sensor de ese tipo que estuvo conectado
  de verdad. No queda ningún vatio, pulso, marcha ni vehículo antiguo.
- **Historial**: por cada tipo se guarda en `Application.Storage` el último sensor confirmado, su
  identificador y su última batería válida. Solo se escribe cuando eso cambia. Si se conecta otro sensor
  del mismo tipo, sustituye al anterior y no hereda su batería. Sobrevive a cerrar y abrir el campo.
- Un sensor que se conecta **sin decir quién es** (sin número ANT+; por ejemplo, una banda que el Edge
  tiene solo por Bluetooth) puede mostrar su lectura. Su batería se muestra únicamente cuando se ha
  identificado el dispositivo que la reportó.
- Para quitar los bloques grises de sensores que no van a volver: ajuste «Olvidar sensores desconectados».

## De dónde sale la batería

| Sensor | Estado por ANT+ | Porcentaje por Bluetooth |
|---|---|---|
| Potenciómetro | `AntPlus.BikePower.getBatteryStatus()`; con varios componentes (dos pedales), el peor | Battery Service (`0x180F` / `0x2A19`), si lo publica |
| Radar | `AntPlus.BikeRadar.getBatteryStatus()`, solo la de ese radar. Si no da ninguna y el radar está también en la red de luces del Edge, la de la luz con **su mismo número de serie** (`AntPlus.LightNetwork`, solo consulta: no toca los modos de las luces) | Battery Service, si lo publica |
| Di2 | Solo si el grupo informa de una única batería (la principal) | Opcional, ver abajo |
| Banda de pulso | — | Battery Service, de la banda que el Edge tiene por ANT+. De una banda que el Edge tiene solo por Bluetooth no se lee: el campo no abre una segunda conexión con un sensor que el Edge ya usa por Bluetooth |

ANT+ da un estado de batería. Si ambas fuentes están disponibles, el porcentaje Bluetooth tiene
prioridad sobre el relleno aproximado del arco.

Para identificar automáticamente el potenciómetro, el campo usa su número ANT+ y, si el canal lo
publica, su número de serie. Como alternativa se puede indicar su nombre Bluetooth exacto en los
ajustes de Sensor Page.

Cómo se lee por Bluetooth:

- Una conexión propia y corta: buscar, conectar, leer un valor, desconectar. No toca los emparejamientos
  del Edge, las alertas del radar ni la grabación, y cerrarla no significa que el sensor se haya
  desconectado del Edge por ANT+.
- **Cada lectura va con su sensor.** El anuncio puede incluir el número ANT+ (como `TICKR 6B3F` para el
  27455). Para Shimano, el campo distingue las bielas `FC-R…-P` de los desviadores `RD-R…` y puede
  confirmar la identidad con el número de serie que ofrezca el sensor. Un nombre Bluetooth configurado
  se compara completo, sin distinguir mayúsculas. Si hay dos dispositivos que coinciden, el campo
  deja la batería sin leer.
- Reintentos espaciados: al cabo de 1, 2, 5 y 10 minutos. Un porcentaje leído se actualiza cada 30 minutos
  y se descarta tras una hora sin renovarlo (2 y 6 horas para el Di2, respectivamente).

### Di2

El desviador se muestra dentro del arco y el plato gris fijo junto a la marcha. Si el Di2 se
desconecta, el desviador se atenúa y la lectura queda en blanco.

[El perfil `AntPlus.Shifting`](https://developer.garmin.com/connect-iq/api-docs/Toybox/AntPlus/Shifting.html)
no entrega el estado del cambio Shimano, así que
la marcha sale de la actividad (`frontDerailleurSize` y `rearDerailleurSize`). La batería que el Edge
enseña en su propio menú de sensores la lee él por su cuenta: eso no garantiza que Connect IQ pueda
leerla. Lo que el campo intenta:

1. Por ANT+, solo si el grupo informa de una única batería, que entonces es la principal.
2. Por Bluetooth, **activado por defecto** en instalaciones nuevas («Batería del Di2»). La búsqueda
   puede empezar cuando el Edge indica que la bici está parada; se cancela al detectar movimiento.
   Mientras estás parado, toca una maneta para despertar el desviador. Si Garmin no expone su número,
   escribe su nombre Bluetooth completo (por ejemplo, `RDR9250 1A2B`) en **Baterías → Identificación
   Bluetooth**.

Lo que se sabe del RD-R9250 (sin probar aquí): Shimano anuncia el nivel de batería por «Bluetooth LE
custom» y «ANT private»; proyectos independientes leen su porcentaje en el servicio estándar
`0x180F`/`0x2A19` ([Galo](https://github.com/diegogalindez/Galo), verificado con un RD-R9250).
La compatibilidad depende del modelo y del firmware. Si el sensor no expone un estado ANT+ ni el
servicio de batería Bluetooth, el campo deja el arco gris.

Para ver la batería del Di2 sin depender del campo, el Edge 850 tiene su propio dato «Nivel de batería
del Di2» (categoría Marchas), y al terminar cada salida enseña la batería de los sensores usados.

## Ajustes

En los ajustes de Sensor Page del Edge:

| Menú | Qué puedes hacer |
|---|---|
| **Qué mostrar** | Elige **Lectura y batería**, **Solo lectura**, **Solo batería** u **Ocultar** para cada sensor. La fila muestra el modo actual y el campo reorganiza los bloques restantes cuando ocultas uno. |
| **Baterías** | Activa o desactiva la lectura por Bluetooth para potenciómetro, radar y banda. La batería del Di2 tiene su propio interruptor y solo se lee en parado. Ambos interruptores están activados por defecto. |
| **Baterías → Identificación Bluetooth** | Indica el nombre exacto del potenciómetro o del Di2 si la identificación automática falla. |
| **Olvidar sensores desconectados** | Quita del historial los sensores sin conexión hasta que vuelvan a conectarse. |

Si ya habías desactivado **Vehículos y marcha**, Radar y Di2 conservan **Batería y nombre** hasta que
elijas su modo por separado. Si instalaste el campo desde la tienda, también puedes editar la visibilidad
y los ajustes de batería en la app Connect IQ del teléfono.

Dentro de **Identificación Bluetooth**, toca el sensor y escribe el nombre anunciado, con sus espacios
y sufijo. Toca **Guardar**. El nombre del menú de sensores de Garmin puede ser distinto. Para volver a
**Automático**, usa **Vaciar → Guardar**.

## Dónde ponerlo en el Edge 850

En una fila de 420 px, los cuatro arcos miden 84 px cada uno (80 % de su columna). En una casilla
más alta, la franja queda arriba con un margen de 12 px.

| Casilla | Cómo queda |
|---|---|
| 420 × 148 a 600 (fila alta, dos filas, media pantalla, pantalla completa) | Arriba, con 12 px de margen; el resto de la casilla queda vacío |
| 420 × 118 a 122 (una fila) | Mismos arcos, con 5 a 7 px de margen superior y la lectura cerca de sus extremos |
| 420 × 103 o 110 | Arcos algo menores (74 y 81 px) para que quepa la lectura |
| 420 × 60 | Arcos de 31 px, con las lecturas debajo |
| 209 × 118 a 122 (media casilla) | Con cuatro sensores, cuadrícula 2 × 2: arcos de 30 a 32 px con las lecturas debajo. Con tres o menos, una fila |

Le basta **una fila** (118 px): si la pones en una casilla de dos filas, la franja ocupa la mitad de
arriba y la de abajo queda libre.

Las líneas entre casillas (azules en el simulador) las dibuja el Edge, no el campo.

### La pantalla de Música

En la foto, el panel salía dos veces porque la pantalla de Música tiene abajo **dos casillas de
209 × 118 px** (como «2 Fields B» del SDK) y Sensor Page estaba puesto **en las dos**: es una doble
asignación, no un fallo de dibujo. El campo pinta una sola franja en la casilla que recibe, y la línea
vertical entre las dos copias es la separación entre casillas que dibuja el Edge. Para dejar una sola:

1. En la pantalla de Música, mantén pulsada (o toca dos veces) la casilla de la derecha y elige otro dato.
2. O desde el menú: perfil de actividad → Pantallas de datos → Música → editar los campos.

En una sola media casilla, los cuatro sensores salen en 2 × 2.

**¿Una casilla ancha en Música?** El SDK tiene un diseño «1 Field B» (una casilla de 420 × 118 abajo),
pero eso no prueba que la pantalla de Música lo ofrezca, y el manual no lo dice. Compruébalo en el Edge
al editar esa pantalla (iconos + / − del diseño): si ofrece una sola casilla, pon ahí el campo y saldrá la
fila de cuatro. Si no, ponlo en una pantalla de datos normal con filas de ancho completo (por ejemplo,
cinco campos en filas, como «5 Fields B» del simulador: cada fila mide 420 × 118).

El registro lo confirma: cada casilla de otro tamaño escribe una línea `layout`, y dos identificadores
distintos (`v1@…` y `v2@…`) son dos campos, uno por casilla.

## Publicar en Connect IQ Store

La versión **1.0.0** para el Edge 850 se exporta con `tools/package.sh --store`. Sube el paquete
firmado [`bin/SensorPage.iq`](bin/SensorPage.iq) al [portal de Garmin](https://apps.garmin.com/en-US/developer/upload).
Para la ficha puedes usar las [cuatro capturas del simulador](#capturas).

## Instalar por USB (sideload)

1. Usa `bin/SensorPage-edge850.prg`, o vuelve a generarlo con `tools/package.sh`.
2. Conecta el Edge por USB y copia el `.prg` a la carpeta `GARMIN/Apps/`. En macOS los Edge recientes se
   montan por MTP: hace falta una utilidad como OpenMTP.
3. En el Edge: perfil de actividad → pantallas de datos → elige la pantalla y la casilla → Connect IQ →
   *Sensor Page*.

Con esta instalación los ajustes se cambian desde el **menú del dispositivo** (ajustes de la app Connect IQ
en el Edge). En el teléfono, la app Connect IQ solo los muestra si el campo se instaló desde la tienda.

### Registro de diagnóstico

Para ver qué hace con tus sensores, crea un archivo vacío `GARMIN/Apps/LOGS/SensorPage-edge850.TXT` (el
nombre del `.prg` con `.TXT`): el campo escribe ahí. Para diagnosticar la batería, deja Sensor Page en
**una sola** casilla, despierta los sensores (pedalea, ponte la banda, enciende el radar, mueve el cambio)
y espera unos minutos con el campo en pantalla. Cada línea solo se escribe cuando cambia algo:

```
v1@51234 layout 209x118
v1@51234 209x118 edges=0
v1@51234 draw 209x118 2x2 arc=30 | PWR live approx60 | RAD live fill100 | DI2 dimmed track | HR live track
PWR on id=12345 | ant tracking#12345, power yes | battery: ant 3 (c1=2 c2=3), ble not tried yet -> state 3
RAD on id=4321 | ant tracking#4321 | battery: ant 0 (single=0), light 0 (network 0, radar serial 98765), ble 100% from 4321 -> 100%
DI2 off | ant searching, gear no, teeth no | battery: ant -, ble off in the settings -> none
HR on id=? | heart rate yes, straps TICKR (bluetooth: its battery is not read, the Edge's own link is left alone) | battery: ble not asked (no sensor number to look for) -> none
```

| En el registro | Qué quiere decir |
|---|---|
| `layout 209x118`, `edges=` | el tamaño real que da el Edge a la casilla y qué bordes tapa el marco |
| `draw … 2x2 arc=30 \| PWR live fill85 …` | lo que pinta cada bloque: `live` o `dimmed`; `fill85` (85 % medido), `approx80` (relleno por estado ANT+) o `track` (pista gris) |
| `theme=light` / `theme=dark` | el tema aplicado según el modo de pantalla que reportó el Edge |
| `on id=12345`, `on id=?`, `off` | conectado con identificador, conectado sin identificar o desconectado. El identificador puede venir de ANT+ o de un nombre Bluetooth configurado. |
| `ant tracking#12345` | el canal ANT+ del campo para ese tipo: `dead`, `closed`, `searching` o `tracking`, y el número que sigue |
| `ant 3 (c1=2 c2=3)` | estado ANT+ de la batería: 1 nueva, 2 buena, 3 OK, 4 baja, 5 crítica, 0 nada; uno por componente (`c…`) y el peor |
| `light 2 (radar serial …, lights 1:98765=radar)` | el estado de la luz de la red de luces que es el propio radar (mismo número de serie) |
| `ble 85% from 12345` | porcentaje leído por Bluetooth del dispositivo cuyo nombre lleva ese número; `(another sensor: not used)` si era otro |
| `-> 85%`, `-> state 3`, `-> none` | lo que llega al arco: porcentaje, estado ANT+ o pista gris |
| `heart rate no, straps …` | el Edge no está pasando pulso; las bandas que tiene activadas y por dónde |

Las líneas `BLE<n> scan for …`, `BLE<n> connect …` y `BLE<n> ok/failed (…)` son los pasos de cada lectura
por Bluetooth.

## Compilar y probar

Hace falta el SDK de Connect IQ y una clave de desarrollador. `tools/env.sh` la busca en
`$CIQ_DEVELOPER_KEY`, en `.keys/developer_key.der` o en la de Workout Page (la usa donde está, no la
copia).

| | |
|---|---|
| `tools/package.sh` | el `.prg` para el Edge 850 |
| `tools/package.sh --store` | el `.iq` firmado para Connect IQ Store |
| `tools/test.sh` | las pruebas unitarias, en el simulador |
| `tools/demo.sh <escenario> [segundos]` | el campo en el simulador con sensores guionizados; los escenarios están descritos en `source-demo/Demo.mc` (1: los cuatro; 2: un ciclo completo; 6: estados; 10: todos sin conexión; 15: la pantalla de Música de la foto; 16: toques en media casilla; 17: conexión, desconexión y reconexión…) |
| `tools/sim-tap.sh <x> <y>` | un toque en la pantalla del simulador |
| `tools/sim-capture.sh <archivo.png>` | captura de la pantalla del simulador |

Para ver el `.prg` de entrega con datos sin tener sensores: `tools/sim-run.sh bin/SensorPage-edge850.prg
edge850 120` lo abre en el simulador y, allí, *Simulation > Activity Data* y el botón ▶ le dan potencia y
pulso. Llegan sin identificador de sensor ni batería, así que los arcos quedan grises; al pausar los
datos los dos bloques quedan atenuados y sin cifras.

El simulador no tiene sensores ANT+ ni Bluetooth. Las lecturas de batería por radio se prueban en
el Edge con los sensores reales.

**La pila de Connect IQ es pequeña**, y quedarse sin ella en el Edge cierra el campo en plena salida. Por
eso el dibujo es plano a propósito: `onUpdate()` dibuja cada bloque él mismo y `compute()` llama a la
fuente paso a paso, sin funciones pequeñas de por medio. La prueba `testStackRoom` dibuja la franja más
cargada (en fila y en 2 × 2) y ejecuta un segundo de la fuente real desde 6 llamadas más abajo en la
pila. Si esa prueba falla, un cambio se ha comido el margen: toca aplanar llamadas, no bajar el número.
Por eso el registro se arma fuera del dibujo y de la lectura de sensores (en `told()` y en `tick()`),
a partir de lo que estos dejan apuntado.

## Imágenes y letra

- **Imágenes de los sensores**: una biela y plato, la unidad del radar, el desviador Di2 y la banda
  (`art/*.svg`). Se generan para fondo claro y oscuro, con bordes suavizados y fondo transparente.
  Para usar las tuyas,
  deja un PNG cuadrado con fondo transparente en `art/power.png`, `art/radar.png`, `art/di2.png` o
  `art/hr.png` y ejecuta `tools/icons.sh`: genera todos los tamaños que usa el campo (y la versión gris
  de cada una). Los iconos de lectura salen de `art/m-*.svg`: 16 px de altura visible en cajas de 19 px.
- **Letra**: Roboto de ancho normal (licencia SIL Open Font en `art/fonts/OFL-Roboto.txt`), seminegrita para las cifras y
  media para los textos pequeños. El Edge 850 no ofrece fuentes escalables a las apps y sus tamaños
  saltan de 19 a 23 px, así que `tools/fonts.sh` dibuja cada tamaño una vez (cifras de 19 px, con
  16 y 14 px para lecturas estrechas, y textos de 13 px).

## El código

| | |
|---|---|
| `source/SensorPageApp.mc`, `SensorPageDelegate.mc` | la app, la vista con su `InputDelegate` (`onTap`) |
| `source/SensorPageView.mc` | el `DataField`: diseño según el tamaño recibido (fila o 2 × 2), arcos (`drawArc`), imágenes (`drawBitmap`), lecturas, áreas táctiles, registro de tamaño y de lo que pinta |
| `source/Blocks.mc` | lectura, arco de batería, colores e información que se muestra en cada bloque |
| `source/Model.mc` | estado de los cuatro tipos, historial en `Application.Storage`, medias de potencia, zonas |
| `source/EdgeSource.mc` | los sensores tal como los tiene el Edge: canales ANT+, datos de la actividad, batería ANT+ y de la red de luces, registro por sensor |
| `source/BleBattery.mc` | lectura de batería por Bluetooth y a qué sensor pertenece cada nombre |
| `source/Config.mc`, `SettingsMenu.mc` | ajustes |
| `source/Types.mc`, `Log.mc`, `ViewFactory.mc` | tipos comunes (de dónde salen los sensores, qué se sabe de cada uno), registro, qué vista se crea |
| `source/Pics.mc`, `source/Fonts.mc` | generados por `tools/icons.sh` y `tools/fonts.sh` |
| `source-demo/` | sensores guionizados para el simulador (no entran en el `.prg` del Edge) |
| `tests/Tests.mc` | pruebas unitarias |
