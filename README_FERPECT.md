# openMSX FERPECT

Versión hecha a partir de **openMSX 22.0** (código de [openMSX/openMSX](https://github.com/openMSX/openMSX), commit `b34dbbd`) con cambios pensados para quien carga cintas TSX, para quien juega en MSX1 o turbo R y para quien programa para MSX. Sirve para probarlos antes de proponerlos al proyecto original.

Todo lo demás es openMSX tal cual: mismas máquinas, mismas ROM de sistema (`share/systemroms`), mismos ajustes.

## Cambios

### 1. Cintas TSX: pulsos con su duración exacta

openMSX convertía cada TSX en una onda muestreada a 58 900 Hz, de modo que cada pulso podía alargarse o acortarse hasta 17 µs. A 1200 baudios eso no importa, pero a 2400 baudios (pulsos de unos 100 µs) muchas cintas ni siquiera pasan la detección de cabecera de la BIOS.

Ahora la cinta se guarda como una lista de tramos con su duración exacta en T-states (3,5 MHz, la unidad del formato TZX), y el MSX lee el nivel justo en el instante en que lo pide. El sonido de la cinta se sigue generando a 58 900 Hz. Además ocupa mucha menos memoria: una cinta de revista de 41 minutos pasa de unos 145 MB a unos 33 MB.

Pruebas hechas:
- Congo Bongo (Sega, 2400 baudios) y una cinta de revista de Edigamma no llegaban a «Found:» y ahora cargan.
- Con 37 TSX de una colección de cintas en un Sony HB-20P, en 6 minutos de emulación, 25 terminan igual que con openMSX 22.0 y en 7 solo cambia el momento de la demo. Las 5 restantes van mejor: Rambo III (que antes no cargaba), Asquad, Score 3020, Shit! y Livingstone... I Presume.
- Ninguna cinta probada carga peor.

Si una TSX sigue sin cargar, puede que el fallo esté en la propia TSX. Por ejemplo, un cargador que necesite un hueco entre bytes que el bloque 4B no conserva (2 bits de parada en vez de 3). Eso no se arregla en el emulador. (El bloque 4B admite hasta 3 bits de parada en su byte de configuración, y FERPECT los respeta: si el hueco es regular, se arregla volviendo a generar la TSX.)

**v0.22af, a partir de una revisión externa del código.** El bloque #5A (Glue), que dejan las herramientas que unen varias TSX, se saltaba con un byte de más y la cinta daba «Unsupported block»; venía de openMSX. Bloques nuevos: #14 (datos sin tono piloto), #24 y #25 (bucles); los bloques #2A, #31 y #33, que solo informan, se ignoran en vez de dar error. No se ha cambiado que el bloque #12 redondee a un número par de pulsos ni que el #11 empiece en nivel bajo: es lo que hace openMSX y no hay ninguna cinta de MSX que falle por ello.

### 2. Aviso al escribir R#9 o R#18 de la VDP durante un comando

En un V9938/V9958 real, escribir R#9 o R#18 mientras se ejecuta un comando de la VDP (CE = 1) lo estropea. openMSX no lo emula porque el efecto exacto no se conoce. Ahora puede avisar:

```
set VDP.reg_write_during_command_callback regwriteduringcommandcallback
```

Muestra el registro, el valor y el PC. Fuentes:
- Nota del editor en la transcripción del *V9938 Technical Data Book* de Grauw ([map.grauw.nl](https://map.grauw.nl/resources/video/v9938/v9938.xhtml)).
- *MSX Documents*, de HRA! (Takayuki Hara) ([hra1129/msx_documents](https://github.com/hra1129/msx_documents)).

### 3. Aviso de escritura demasiado rápida al YM2413 (MSX-MUSIC / FM-PAC)

El YM2413 necesita 12 ciclos (a 3,58 MHz) después de escribir la dirección y 84 después de escribir el dato. En un turbo R en modo R800, o con código Z80 muy apretado, es fácil ir más deprisa. En el aparato real esas escrituras se pierden, pero en openMSX la música suena bien. Es la propuesta del [issue #935](https://github.com/openMSX/openMSX/issues/935) de openMSX, con las medidas de Grauw. Para activarlo:

```
set too_fast_opll_access_callback toofastopllaccesscallback
```

Avisa por la consola de errores con el puerto (0 = dirección, 1 = dato) y el nombre del aparato. Usa el tiempo emulado, así que no depende de la velocidad ni del procesador elegidos.

### 4. MSX1: escritura en la VRAM medida en un aparato real

openMSX supone que la VDP de un MSX1 (TMS9918/9928/9929) necesita al menos 27 T-states entre dos escrituras en la VRAM con la imagen encendida. Si van más seguidas, pierde bytes. El propio código de openMSX reconoce que ese valor es una suposición, que ya tuvieron que retocar por Chase HQ.

Un ejemplo es War in Middle Earth: dibuja el mapa escribiendo un byte cada 25 T. En openMSX se pierden bytes y el mapa sale revuelto, pero en un Sony HB-20P de verdad se ve bien.

Para comprobarlo se hizo una ROM de prueba (`ferpect/prueba_vram/vramtest.asm`). Escribe 1024 bytes en SCREEN 2 con la imagen encendida, separando las escrituras de 17 a 32 T, y lo repite en 4 momentos distintos de la imagen. En el HB-20P (Toshiba T6950A, PAL):
- con 23 T o menos se pierden muchos bytes;
- con 24 T o más no se pierde prácticamente ninguno (como mucho 1 de 1024). (Ese «1» de 26 T era un fallo de la propia prueba: su fila de 26 T usaba `ADD A,1 / RET C` y solo escribía 256 bytes.)

FERPECT espera ahora 4 ciclos de la VDP en vez de 7 antes de buscar el hueco de acceso. Con eso da el mismo límite que el aparato: pierde bytes con 23 T o menos y ninguno con 24 T o más. Así, War in Middle Earth se ve bien con el ajuste normal (`too_fast_vram_access real`).

**Chips de Texas (v0.22e).** La misma ROM en un Toshiba HX-10D, que lleva un TMS9918A de Texas, pierde bytes también con 24 T y 25 T (en algunas pasadas, y muchos) y ninguno desde 26 T. El HB-20P lleva un Toshiba T6950A. FERPECT da ahora a los chips de Texas 9 ciclos más de retraso: pierden con 24 T y 25 T. Los Toshiba siguen como el HB-20P.

**Cómo falla, y por qué cambia de un día a otro (v0.22i).** Con `ferpect/prueba_vram/vramtest4.asm`, que llena la VRAM con EEh, escribe 00, 01, 02… y enseña los bytes del primer fallo, el HB-20P da siempre lo mismo: `2B 2C 2E EE 2F 30`. Cuando una escritura llega antes de que la VDP haya hecho la anterior, la anterior se hace con el dato nuevo y la nueva no se hace, pero el puntero avanza por las dos. Queda un byte equivocado y otro sin escribir, y el resto en su sitio. openMSX, en cambio, corría todos los bytes siguientes una posición, y por eso el mapa de War in Middle Earth salía revuelto en vez de con algún punto suelto como en el aparato.

Ese mismo HB-20P, el 21-11 y después de apagarlo y encenderlo cuatro veces, pierde siempre parecido: con 24 T unos 40 fallos de cada 1024 escrituras, con 25 T de 5 a 12, con el patrón de War in Middle Earth de 5 a 10, y ninguno con 26 T (en el HB-20P la VDP y el Z80 tienen relojes independientes, así que su fase va girando). La prueba del 19-11, sin fallos a 24-25 T, fue la excepción. FERPECT v0.22j da esas cifras: los Toshiba ven la petición 9 ciclos de VDP después, como los de Texas (la v0.22i elegía una fase al azar al arrancar; se ha quitado). Los chips de Texas, medidos con la misma ROM en un Toshiba HX-21 (TMS9928A, 21-11), tampoco corren los bytes: unas veces fallan igual que el Toshiba (un byte erróneo y otro sin escribir) y otras, cuando la escritura llega justo después de la anterior, solo dejan un byte erróneo con el valor del siguiente. FERPECT v0.22m lo emula así (ventana de 18 ciclos de VDP): 24 T 162/99 fallos (real 108/97), 25 T 76/67 (89/78), WME 59/58 (69/64) y ninguno a 26 y 27 T.

La regla para programar no cambia: deja al menos 29 T entre escrituras con la imagen encendida, porque no todos los MSX1 tienen por qué ser iguales que el HB-20P.

### 5. Turbo R: velocidad del R800 medida en un FS-A1ST real

Con dos ROM de prueba (`ferpect/prueba_turbor/`) que miden con el temporizador del turbo R (E6h) cuánto tardan 2048 operaciones de cada tipo, en un Panasonic FS-A1ST. Se repitió con dos cartuchos distintos, con expansor y sin él, y salió lo mismo.
- Con el Z80, la VDP, la RAM, el PSG y el OPLL, openMSX ya coincidía (diferencias de un 1 %).
- **Modo R800 DRAM:** leer la BIOS va igual de rápido que la RAM, pero openMSX la seguía leyendo a velocidad de ROM. Era un fallo: al pasar a modo DRAM no se actualizaba la página que ya estaba seleccionada. Arreglado.
- **Cartuchos con el R800:** en el aparato van más lentos que en openMSX. El código ejecutado desde un cartucho iba hasta un 34 % más rápido de la cuenta. FERPECT pone ahora 3 ciclos de espera en las ranuras externas (antes 2) y alinea cada acceso con el bus de 3,5 MHz, como ya se hacía con la E/S. Así todas las medidas quedan a menos de un 2,5 % del aparato.

### 6. V9990: el WAIT del GFX9000, emulado

Medido con tres ROM de prueba (`ferpect/prueba_v9990/`) en el mismo FS-A1ST con un GFX9000:
- Escribir la paleta o los registros no frena nunca. Con la pantalla apagada, el Z80 tampoco espera al acceder a la VRAM.
- Un acceso suelto a la VRAM no espera nunca, caiga donde caiga en la línea (`v9test3.asm`).
- Los accesos seguidos sí esperan con la imagen encendida (`v9test2.asm`). Con el Z80, separados de 17 a 32 T, se pierden hasta 2,3 T por acceso en P1 y hasta 0,5 T en B1. Con 40 T o más no se pierde nada.
- Con el R800 (OTIR e INIR, `v9test.asm`), escribir la VRAM va entre un 5 % y un 55 % más lento, y leerla, hasta el doble.

FERPECT lo emula así: el V9990 guarda un acceso de la CPU y lo completa más tarde. Si la CPU vuelve a acceder antes de que el anterior se haya completado, espera. En las líneas visibles, la VRAM está ocupada al principio de cada línea: unos 36 T del Z80 en P1 y 22 T en B1. El acceso se completa después, más un tiempo de servicio en P1. Con eso, las medidas del Z80 quedan cerca del aparato y el R800 pasa de no esperar nada a esperar más o menos lo que espera en el aparato. P2 y los demás modos B no se han medido: usan los valores de P1 y B1.

### 7. MSX1: carrera del flag F medida en un Toshiba HX-21 (v0.22f)

Si un programa espera el cuadro leyendo S#0 en bucle y la lectura cae justo cuando el VDP pone a 1 el flag F, la lectura lo borra sin que el Z80 lo vea y se pierde ese cuadro. openMSX ya lo emula en V9938 y V9958 (medido por su equipo), pero suponía que los VDP de MSX1 eran iguales que el V9938. Con la ROM `ferpect/prueba_flag/flagtest.asm` (1000 esperas con bucles de 39 a 134 T), un Toshiba HX-21 (TMS9928A) pierde unas 0,42 veces lo que suponía openMSX: la ventana dura unos 1,9 T, no 4,7. FERPECT usa ahora esa ventana en todos los VDP de MSX1 y da lo mismo que el aparato (por ejemplo, con IN cada 39 T: 50 cuadros perdidos de 1000 en el HX-21, 48 en FERPECT, 113 en openMSX 22). El FS-A1ST (V9958) ya daba lo mismo que openMSX. **v0.22g/h:** el Sony HB-20P (Toshiba T6950A) y el Toshiba HX-10D (TMS9918A) pierden la mitad que el HX-21 (ventana de 1 T): el HX-10D, 22 de 1000 con IN cada 39 T y 6 con IN cada 134 T (FERPECT: 19 y 6). FERPECT usa la ventana ancha (1,9 T) en los TMS9928A y TMS9929A, y la estrecha (1 T) en los demás VDP de MSX1. Dato curioso sin explicar: en el HB-20P el bucle da 1684 vueltas por cuadro y en openMSX 1806, como si cada vuelta tardase un 7 % más en el aparato.

**Regla:** no esperar el cuadro leyendo S#0 en bucle; usar la interrupción y una marca en RAM.

### 8. Yamanooto: el registro BFFEh como en un SCC+ real (v0.22n)

En el SCC+ de Konami (SCC-I), el registro de modo (BFFEh) puede poner bancos en «RAM»: el bit 4 los pone todos, y los bits 0, 1 y 2+5 los bancos 0, 1 y 2. Un banco en RAM no cambia aunque se escriba en su registro. openMSX ya lo emula en el cartucho SCC+, pero en el Yamanooto solo miraba el bit 5 (registros del SCC+), así que allí todo funcionaba.

El SD Snatcher en castellano para Yamanooto escribe 3Fh en BFFEh después de cada acceso al SCC+. En un FS-A1ST real con Yamanooto se queda sin música, sin la imagen de Moscú y colgado en el prólogo («Los misteriosos bioroides…»). En openMSX 22 iba bien. FERPECT respeta ahora esos bits en el Yamanooto y falla igual que el aparato. Con un parche de un byte en la ROM (3Fh → 20h) funciona en FERPECT; falta probarlo en el aparato.

Los dos avisos están **desactivados por defecto** y no cambian la emulación. Para quitarlos, basta con dejar el ajuste vacío (`set too_fast_opll_access_callback ""`).

### 9. MSX1 Toshiba (T6950A): escrituras muy seguidas, medidas con calibración (v0.22o)

Las medidas anteriores del HB-20P se hacían con rutinas «de N ciclos» contados a mano. `ferpect/prueba_vram/VRAMMED3.ASM` y `VRAMMED4.ASM` (programas de MSX-DOS; la idea de hacerlo todo en un programa que escribe a fichero es de un colaborador) **miden el ritmo real de cada rutina contra el propio VDP**: cuentan las vueltas de un bucle entre dos borrados verticales, con y sin la rutina. En el emulador dan la cuenta teórica con ±0,02 T.

Lo que salió:
- Con el DOS arrancado desde una PicoVerse 2350, el programa corre desde la RAM del cartucho y cada lectura de memoria tarda más: un NOP 5,68 T, LD A,(HL) 10,5 T, OUTI 21,9 T. Las rutinas «de 20 T» eran de 25,6 T. Cualquier medida de tiempos hecha así no vale para el MSX solo.
- Desde la RAM interna (VRAMMED4) las instrucciones tardan lo teórico, salvo un factor 0,991: en este HB-20P (PAL) el Z80 y el VDP van con cristales distintos, y la relación es justo la de las subportadoras NTSC/PAL (3,579545 / 3,546895).
- Nada cambia en media hora encendido (55 ciclos iguales).
- Fallos por 16 pasadas de 1024 escrituras, aparato / FERPECT v0.22o: 22 T: 121 del tipo conocido y 385 corridos / 153 y 423; 23 T: 533 y 144 / 517 y 91; 24 T: 339 / 383; 25 T: 68 / 86; 26 T o más: 0 / 0. A 21 T o menos todo queda corrido en los dos.

El cambio: en los chips Toshiba, si una escritura llega menos de 128 a 140 ciclos del VDP (21,3 a 23,3 T) después de la anterior y esta sigue pendiente, la nueva se pierde entera (dato e incremento del puntero). El límite exacto depende de la posición en el cuadro, para que la emulación siga siendo determinista.

**Regla:** la de siempre, 29 T o más entre escrituras a la VRAM con la imagen encendida. Y para medir tiempos en un MSX real, calibrar antes contra el VDP y no fiarse de cartuchos que sirven la memoria con un microcontrolador.

### 10. MSX1 Toshiba (T6950A): los huecos de acceso del chip, sacados del volcado (v0.22p)

`ferpect/prueba_vram/VRAMMED5.ASM` hace 1024 escrituras seguidas a 17, 18, ... 24 T (y con las dos rutinas rápidas de Bestial Warrior), empezando en 8 puntos del cuadro, y guarda en un CSV lo que se lee después. `tipos5.py` y `resumen5.py` lo resumen. Con el volcado de un Sony HB-20P:

- Las pérdidas no dependen del calor ni del azar: se repiten cada 20,84 ciclos del Z80 y, a mayor escala, cada 229,23, que es lo que dura una línea del VDP en ese aparato (64 µs; openMSX supone 228). El Z80 y el VDP llevan cristales distintos.
- En las líneas con imagen (SCREEN 2) el chip atiende al Z80 en 12 momentos por línea: 9 seguidos cada 20,6 T y 3 más a 8,9, 18,5 y 11,9 T; hasta el primero de la línea siguiente pasan 25,4 T. En el borde de arriba y de abajo y en el retrazado no se pierde nada ni a 17 T.
- Un byte se pierde de dos maneras. Si la escritura siguiente llega antes del hueco, sustituye a la que esperaba y todo lo que sigue queda corrido una posición. Si llega de 2,1 a 4,5 T después de un hueco que se hizo esperar 16,3 T o más, cambia el byte recién escrito; y si la espera pasó de 19,2 T queda además una dirección sin escribir.

FERPECT usa esa tabla para los Toshiba, esas dos reglas y, en el HB-20P, la relación de relojes medida (`z80_freq_for_vdp_line` en la configuración de la máquina). Bytes perdidos por pasada de 1024 dentro de la imagen, corridos + con byte sin escribir, aparato / FERPECT:

| Ritmo | HB-20P | FERPECT v0.22p |
|---|---|---|
| 17 T | 156 + 12 | 167 + 0 |
| 18 T | 120 + 12 | 124 + 0 |
| 19 T | 111 + 8 | 107 + 0 |
| 20 T | 84 + 3 | 87 + 0 |
| 21 T | 85 + 10 | 80 + 0 |
| 22 T | 53 + 29 | 54 + 26 |
| 23 T | 36 + 57 | 41 + 45 |
| 24 T | 2 + 38 | 19 + 33 |
| Carga de Bestial Warrior | 90 + 6 | 76 + 0 |
| Juego de Bestial Warrior | 76 + 12 | 73 + 0 |

A 26 T o más no se pierde nada en ninguno de los dos; a 25 T FERPECT pierde algo menos que el aparato. Las dos rutinas de Bestial Warrior no se usaron para ajustar: sirven de comprobación. Queda sin modelar que, a ritmos rápidos, 1 de cada 10 pérdidas del aparato deja además un byte sin escribir. La posición de los huecos dentro de la línea no se puede medir así (solo sus distancias); se ha tomado la de los Texas.

### 11. Yamanooto: lo que faltaba de su referencia de hardware (v0.22q)

openMSX emula el Yamanooto de 2023-2024. Con la «Yamanooto Hardware Reference» del 5-12-2025 y la lista de chips de su autor, FERPECT añade:

- **ASCII8 y ASCII16**: bit 2 de CFGR (7FFDh), solo o junto con K4. Ese bit era antes ROMDIS, que ya no existe.
- **OFFR** (7FFEh): al escribirlo se borran los dos bits SUBOFF de CFGR.
- **LOFF** (bit 5 de ENAR): el desplazamiento cuenta en pasos de 2 MB, para chips de más de 8 MB.
- **MSTEN / MOFFR** (bit 2 de ENAR): desplazamiento maestro, de solo escritura, que se suma al normal.
- **SD por SPI** (bit 1 de ENAR): SPICON en 7FFEh (listo, tarjeta presente, CS y destino) y SDAT en 7FFCh. La imagen de la tarjeta se inserta con `hda`.
- **Flash según el tamaño de la ROM**: hasta 8 MB el S29GL064N; para 16, 32, 64 y 128 MB los S29GL128P, 256P, 512P y 01GP (sectores de 128 KB, identificación 01h 7Eh 21h/22h/23h/28h 01h). También se puede fijar con `<flash>` en la configuración.

Dos cosas no vienen en la referencia y están supuestas: que el desplazamiento maestro usa el mismo paso que OFFR, y que escribir en 7FFCh-7FFFh no cambia bancos en los modos ASCII. Probado con una imagen de 32 MB (cada modo y cada desplazamiento) y con los primeros comandos de una SD; falta software real que lo use.

### 12. V9968 (la VDP del MSX2++), con el código de buppu3 (v0.22r)

FERPECT lleva ahora la emulación del **V9968** que **buppu3** tiene en su rama `msx2pp` de openMSX (https://github.com/buppu3/openMSX, commit `aea339b`): registros nuevos (R#20 y R#21, que hay que desbloquear escribiendo 0 en el puerto 9Ch/8Ch), VRAM de 256 KB, modo rápido de comandos (HS), comandos nuevos, 16 sprites por línea, sprites modo 3, paleta ampliada, interrupción de fin de comando y los modos de pantalla añadidos. Todo el mérito de esa emulación es suyo.

- Máquina de ejemplo: `Panasonic_FS-A1ST_V9968` (un turbo R con V9968). En cualquier otra: `<version>V9968</version>` dentro de `<VDP id="VDP">`.
- Cartucho: extensión `HRA_V9968` (puertos 88h-8Ch).
- Al arrancar, la BIOS deja R#21 = 3Bh y el chip se comporta como un V9958.

Qué no es igual que en su versión: buppu3 cuadruplica el reloj del VDP y tiene tablas de huecos propias para el V9968. FERPECT mantiene el reloj de openMSX y sus tablas medidas en aparatos reales (V9938/V9958 y los MSX1), así que la **temporización del V9968 es aproximada**: en la prueba (un programa en BASIC, tiempo en la variable TIME) con modo rápido tarda 64 en su versión y 65 en FERPECT, y sin modo rápido 275 y 290 (un 5 % más lento). El contenido de la VRAM y la imagen salen iguales en las pruebas hechas (BASIC con LINE, PAINT, COPY y sprites, con HS, 16 sprites, paleta ampliada y sprites modo 3). El depurador (visores de sprites, mapa de bits y registros) aún no conoce lo nuevo del V9968.

Comprobado que no cambia nada de lo anterior: la prueba `VRAMMED5` del HB-20P y una prueba de comandos en el HB-F900 dan byte a byte lo mismo que en v0.22q.

### 13. MSX1 Toshiba (T6950A): direcciones saltadas a ritmos rápidos (v0.22s)

Con escrituras cada 17-21 T el HB-20P deja, además de bytes perdidos, alguna dirección **sin escribir**; hasta la v0.22r FERPECT no dejaba ninguna. Del volcado de `VRAMMED5` salen dos reglas:

- Si la escritura que pisa a la que estaba esperando llega **menos de 2 T antes del hueco**, el chip la vuelve a ver después del acceso y hace un acceso «vacío» (solo avanza el puntero) en el hueco siguiente, salvo que antes llegue otra escritura. Con huecos cada 20,6 T siempre llega antes, así que solo se nota al final de la línea, donde hay dos huecos a 8,9 T.
- Si la escritura llega **menos de 0,8 T después** de un acceso que se hizo esperar casi un hueco entero (19,8 T o más), el puntero avanza una vez de más: una dirección saltada y ningún dato perdido.

| Por pasada de 1024 (HB-20P / FERPECT) | 17 T | 18 T | 19 T | 20 T | 21 T | Rutina del juego |
|---|---|---|---|---|---|---|
| Perdido + sin escribir | 13 / 14 | 12 / 10 | 7 / 7 | 4 / 2 | 8 / 1 | 8 / 4 |
| Solo saltada | 0 / 0 | 0 / 0 | 1 / 0 | 5 / 7 | 14 / 14 | 7 / 5 |

En **Bestial Warrior** son las rayitas de otro color que aparecen en la pared al entrar en cada pantalla, cada vez en un sitio (ahí queda el color de la pantalla anterior). Queda corto a 20-21 T en el primer tipo y se pasa un poco a 22-24 T.

Esta versión arregla también la carga de estados guardados de versiones anteriores a la v0.22r.

### 14. Sony HB-20P: contenido de la RAM al encender (v0.22t)

`ferpect/prueba_ram/MEMINI.COM` vuelca a disco la RAM tal como la deja el encendido (la del DOS y, sin escribir en ellos, el resto de slots). En un HB-20P real, en frío: **128 bytes a 00h y 128 a FFh**, repetido, sin ninguna desviación de 0000h a BFFFh (la página 3 ya la ha usado la BIOS). FERPECT arranca ahora así; antes toda a FFh. Los programas que leen memoria sin inicializar se comportan como en el aparato.

### 15. MSX1 Toshiba (T6950A): la dirección saltada espera a un hueco libre (v0.22u)

Visto al comparar el Obliterator (ráfagas de 8 escrituras a 17 T) en el HB-20P y en FERPECT. La dirección que el chip se salta (segunda regla del apartado 13) no se salta en el momento: el acceso «vacío» se hace en el primer hueco que las escrituras dejan libre. En ráfagas eso es casi siempre al terminar la ráfaga. Direcciones saltadas tras cada una de las 8 escrituras, rutina de carga de Bestial Warrior en `VRAMMED5`, aparato / FERPECT: 0, 0, 3, 2, 5, 4, 7, 32 / 0, 0, 0, 2, 2, 5, 8, 45. Pendiente: en ráfagas el aparato pierde más la primera escritura y menos la segunda que FERPECT.

### 16. MSX1 Toshiba (T6950A): margen antes del hueco (v0.22v)

En ráfagas el HB-20P pierde bytes encadenados cada dos escrituras. El chip necesita que la escritura llegue unos 2,2 ciclos de Z80 antes del hueco; si no, espera al siguiente. Los huecos muy seguidos del final de la línea no lo piden. Con esa regla y las anteriores reajustadas, las cuentas de `VRAMMED5` cuadran mejor a casi todos los ritmos (17, 20 y 24 T casi exactas) y por primera vez en la forma de las ráfagas (`ferpect/prueba_vram/rafagas5.py`). El detalle está en las notas de la versión, punto 21.

### 17. Proporción de imagen PAL (v0.22w, v0.22x, v0.22y, v0.22ai)

**Desactivada por defecto desde la v0.22ai** (decisión de Rubén): todas las máquinas se ven a 50 Hz como en el openMSX original hasta que la proporción se mida mejor. Lo que sigue describe el ajuste, que se puede activar para hacer pruebas con `set pal_aspect on`.

Un televisor PAL enseña unas 288 líneas de imagen y uno NTSC unas 240. openMSX dibuja siempre 240 líneas y las estira a toda la altura de la ventana, lo que está bien para una máquina a 60 Hz pero deja la imagen de una máquina a 50 Hz más alta de lo que era: en el televisor el área de juego de un MSX europeo se ve más alargada.

El ajuste `pal_aspect` lo corrige: cuando el VDP está a 50 Hz, las 240 líneas dibujadas ocupan 240/288 de la altura y arriba y abajo se añaden 24 líneas que repiten la segunda y la penúltima línea dibujada, que son de borde (desde la v0.22x; la primera y la última traían basura en algún equipo). El área de 256x192 pasa de 1,52:1 a 1,83:1 (con `horizontal_stretch` 280).

- Ajuste `pal_overscan` (v0.22y; 5 por defecto, de 0 a 15): porcentaje de la imagen que se recorta por cada uno de los cuatro lados cuando `pal_aspect` está activo, como el sobrebarrido de un televisor. Con 5 quedan a la vista unas 259 líneas de las 288 y el área de juego se ve un 11 % más grande con la misma forma. `set pal_overscan 0` enseña la imagen entera.
- A 60 Hz no cambia nada. Un MSX2 europeo que arranque a 60 Hz se ve como antes hasta que el programa ponga 50 Hz.
- No se aplica con `display_deform 3d`.
- La pistola de luz tiene en cuenta la corrección.
- `set pal_aspect off` deja la imagen como en openMSX.

### 18. macOS: interfaz nativa de Mac (v0.22z)

Parte de una propuesta de FX, autor de BlueMSXFX y de otras aplicaciones de Mac para MSX. Solo afecta a macOS.

- **Menús en la barra de menús del sistema**: Archivo, Edición, Máquina, Visualización, Ajustes, Herramientas, Depurador, Ventana y Ayuda. Cada opción lanza la misma orden de openMSX que el menú de siempre, así que la emulación no cambia. Se mantienen los atajos de openMSX en Mac (⌘P, ⌘D, ⌘T, ⌘L, ⌘U, ⌘Q) y se añaden los habituales de Mac (⌘O, ⌘W, ⌘M, ⌃⌘F, ⌘R, ⌘S).
- **Idioma**: castellano si macOS está en castellano, inglés en otro caso. En Ajustes, «Idioma de los menús» permite fijar inglés o castellano (el resto de openMSX está en inglés). Los textos están en `build/package-darwin/localize.py`, que genera `es.lproj/Localizable.strings`.
- **Diálogos de abrir y guardar de macOS** en todos los sitios donde openMSX pedía un archivo.
- **Ventanas de herramientas como ventanas de Mac**: depurador, visores, consola y demás tienen la barra de título y los botones de macOS y salen en el menú Ventana.
- Los menús de Mac llevan las opciones más usadas. La barra de menús completa de openMSX se enseña dentro de la ventana con Visualización, «Barra de menús de openMSX en la ventana» (⌘,). «Ventanas de herramientas como ventanas de Mac», en el mismo menú, vuelve a las ventanas de antes.

El código de Mac está en `src/macos/MacFrontEnd.mm`; el resto de openMSX solo le pasa una descripción de los menús (`ImGuiManager::buildNativeMenu`). Es una primera versión que no hemos podido probar en un Mac.

**v0.22ag, foco del teclado (aviso de FX).** Al jugar, el teclado del MSX dejaba de responder hasta hacer clic en la pantalla. El teclado del MSX solo recibe teclas mientras la pantalla del MSX tiene el foco dentro de la interfaz, y los iconos, la barra de `reverse`, los mensajes, la barra de estado y las ayudas emergentes podían quedarse con él aunque no usan el teclado. Ahora el foco vuelve solo a la pantalla del MSX (`src/imgui/ImGuiLayer.cc`). El cambio vale para todos los sistemas. Sin probar en un Mac.

**v0.22aj, dos sugerencias de la gente de Mac (valen para todos los sistemas).** (1) Aviso de Xavi Sorinas: al soltar una ROM, cinta o disco sobre la ventana cuando el foco lo tiene otro programa, la ventana pasa al frente, coge el foco y entonces trata el archivo; antes no hacía nada (`ImGuiManager.cc`). (2) Sugerencia de FX: en «Configure OSD icons», «Position» permite poner los iconos activados en una barra fija abajo, arriba, a la izquierda o a la derecha de la pantalla del MSX, en vez de la caja suelta (`ImGuiOsdIcons.cc`). La ventana crece lo que ocupa la barra y la imagen del MSX conserva su tamaño (`Display::setWindowInset`, `OutputSurface::calculateViewPort`). Sin probar en un Mac.

### 19. Cartucho JLPiCart (v0.22aa)

El [JLPiCart](https://github.com/MartinezTorres/jlpicart) de Manuel Martínez Torres es un cartucho hecho con un microcontrolador RP2350B. No tiene un comportamiento fijo: lo que ve el MSX lo decide el firmware. La extensión `JLPiCart` no emula el chip, reproduce lo que hace su firmware público (commit `273177e`) visto desde el MSX, y deja en manos de guiones Tcl lo que en el cartucho haría el firmware. Va en Windows, Linux y Mac. Es un añadido propio de FERPECT.

Se inserta como cualquier extensión (`openmsx -ext JLPiCart`) y se maneja con la orden `jlpicart` de la consola:

- **Cartuchos de ROM.** `jlpicart load juego.rom ROM_KONAMI` pone la ROM en el cartucho, como hace el firmware en cada reinicio; después se reinicia el MSX. Tipos (`jlpicart types`): `ROM` (imagen de 64 KB desde 0000h), `ROM_32K_MIRRORED` (16 o 32 KB en 4000h, repetida), `ROM_KONAMI`, `ROM_KONAMI_Z` (solo cambia de banco en 8000h-BFFFh), `ROM_ASCII8` y `ROM_ASCII16`. Los cambios de banco siguen al firmware también donde se aparta de los mappers clásicos (por ejemplo, `ROM_KONAMI` cambia de banco también al escribir en 4000h-5FFFh). Las páginas sin ROM se leen como 00h.
- **«Z80 stub».** Es el cartucho al insertar la extensión (o con `jlpicart stub` y un reinicio). Su ROM de 48 bytes copia un trampolín a E000h y deja al Z80 dando vueltas en 4030h con `JP (HL)`; a partir de ahí el cartucho le sirve las instrucciones que quiera y recoge el resultado cuando el Z80 escribe en 7FFFh. Las operaciones se encolan y se ejecutan en orden; cada una admite al final un procedimiento Tcl que recibe el resultado:
  - `jlpicart stub readb <dirección> ?proc?` y `jlpicart stub writeb <dirección> <valor> ?proc?`
  - `jlpicart stub readio <puerto> ?proc?` y `jlpicart stub writeio <puerto> <valor> ?proc?`
  - `jlpicart stub waitframe ?proc?` (EI, HALT, DI)
  - `jlpicart stub exec <lista de bytes> ?proc?`: código Z80 a medida, que debe acabar con `LD (DE),A` (12h)
  - `jlpicart stub return ?proc?` devuelve el control a la BIOS y `jlpicart stub trampoline ?proc?` salta al trampolín
  - `jlpicart stub busy`, `jlpicart stub result` y `jlpicart stub cancel`
- **Arrancar una ROM desde el stub.** `jlpicart boot juego.rom ROM_ASCII8` manda al Z80 al trampolín, cambia el cartucho mientras el Z80 espera en la RAM y este salta al arranque de la ROM nueva, sin reiniciar el MSX.
- **Puertos de E/S.** El cartucho real puede contestar a cualquier puerto. Los que use un firmware se declaran en `share/extensions/JLPiCart.xml` (hay un ejemplo comentado) y se contestan con `jlpicart io read <proc>` (recibe el puerto y devuelve el valor) y `jlpicart io write <proc>` (recibe puerto y valor). Sirve de «buzón» para probar firmwares propios.
- `jlpicart info` enseña el cartucho activo, los bancos y lo pendiente en el stub.

Ejemplo, leer la versión de MSX desde el cartucho: `jlpicart stub readb 0x2D {apply {{v} {message "MSX: $v"}}}`.

Lo que no hace: no emula el RP2350B ni ejecuta su firmware, no saca la imagen VGA ni la pantalla OLED, y no tiene red propia, porque el firmware todavía no enseña ninguna interfaz de red al MSX (se puede usar a la vez la extensión `unapinet`). El expansor de subslots del firmware, que su autor da por no terminado, tampoco está. Un reinicio del MSX conserva el cartucho cargado (el firmware actual pasa al siguiente de su lista). No se ha usado código del firmware, que no tiene licencia: el comportamiento está escrito de nuevo. Sin probar contra un cartucho real. El código está en `src/memory/JLPiCart.cc`.

### 20. Coprocesador geo3d v2.0 del V9968 (v0.22ab)

Aportado por Fran (FranSX74). Es el modelo de geo3d v2.0 de Alex Moncks, autor del coprocesador (licencia MIT, rama `geo3d-v2.0` de github.com/alexmoncks/openMSX), con los tiempos del motor que Hesoten le añadió en blueMSX+ (github.com/Hesoten/blueMSX-plus). geo3d transforma, recorta y dibuja caras rellenas y con textura a través del motor de comandos del VDP. Extensiones: `geo3d` (puertos 9Dh y 9Fh, junto a un V9968 en lugar del VDP de la máquina, por ejemplo `Panasonic_FS-A1ST_V9968`) y `geo3d88` (puertos 8Dh y 8Fh, junto al cartucho `HRA_V9968`). Se prueba con las demos de kanon-ai (V9968_Geo3D_SampleDemo), que se abren como ASCII16. Código en `src/video/Geo3D.cc` y `Geo3DCore.cc`.

Con él llega un arreglo del V9968: las partidas guardadas incluyen los registros de LRMM, la ventana de recorte (R#51 a R#58) y la caché de comandos, que antes volvían a sus valores de reset al cargar o con `reverse`.

### 21. Exportación MIDI y MIDI Tap (v0.22ab)

Aportado por Fran (FranSX74); es lo mismo que propuso al openMSX oficial. `midi_record start musica.mid` graba las escrituras en el PSG, el SCC y el MSX-Music con su tiempo de emulación, y `midi_record stop` las convierte en un fichero MIDI estándar con una pista por canal (vibratos como pitch bend, envolventes del PSG, ondas del SCC como instrumentos General MIDI, percusión del MSX-Music). También desde Herramientas, Captura, y con ALT+F6. La extensión `MIDI_Tap` manda esa conversión a una salida MIDI del sistema mientras se juega: `plug MIDI-Tap-out <salida>`. Todo está explicado en `doc/midi.md`.

### 22. MSX1 Toshiba (T6950A): parejas aisladas de escrituras (v0.22ac)

Las pruebas anteriores escribían bytes seguidos, y lo que le pasa a una escritura depende de varias anteriores. `ferpect/prueba_vram/VRAMMED6.ASM` escribe parejas: dos escrituras separadas N ciclos de Z80 (de 12 a 34), una pausa de 74 ciclos y otra pareja. `parejas6.py` resume el CSV. La pasó Tiburoncio en el HB-20P el 01-12-2026.

En el aparato solo se pierde el primer byte de la pareja. Si el segundo llega antes de que el VDP haya atendido al primero, lo sustituye. Hay además una franja de 1,5 ciclos en la que se pierde el primero y queda una dirección sin escribir: un 7 % de las parejas, igual de 12 a 23 ciclos. Con 26 ciclos o más no se pierde nada.

Cambios en FERPECT: el margen antes del hueco pasa de 13 a 17 ticks del VDP, la regla de la escritura tardía pide una espera de 106 ticks en vez de 102, y cinco huecos de la tabla se mueven de 1 a 5 ticks. El error sumado frente al aparato baja de 109 a 65 en las parejas y de 107 a 83 en las escrituras seguidas de `VRAMMED5`.

Se buscó un modelo con menos reglas. Las parejas se explican con dos reglas (margen y franja), pero ese modelo falla en las escrituras seguidas. Quitar la regla de la escritura tardía, la de las direcciones saltadas o la excepción del margen empeora el total, así que se mantienen. El VDP se comporta distinto después de una racha de escrituras que en una pareja aislada, y eso queda sin explicar.

Aviso sobre la prueba: la pausa entre parejas usa la pila. Si el DOS arranca desde un cartucho con microcontrolador, la pila queda en la RAM del cartucho, que frena al Z80, y el tiempo entre parejas varía. La separación dentro de la pareja no cambia y los recuentos valen, pero no se puede situar cada pareja dentro de la línea.

### 23. MSX1 Toshiba (T6950A): 14 huecos y tres reglas (v0.22ad)

`ferpect/prueba_vram/VRAMMD6B.ASM` es la prueba de parejas de la sección 22 con la pausa sin pila (ADC HL,HL / ADD HL,HL / LD HL,0). Todo el código medido usa solo la RAM interna, los tiempos son exactos y cada pareja se puede situar dentro de la línea (que dura 229,22 ciclos de Z80). La pasó Tiburoncio en el HB-20P el 01-12-2026.

**Los huecos.** El mapa de pérdidas por posición en la línea enseña 14 huecos de acceso: 10 separados 20,6 ciclos y 4 más a 6,7, 6,9, 14,2 y 3,9 ciclos, con 12,9 ciclos hasta el primero de la línea siguiente. La tabla anterior tenía 12: ponía un solo hueco donde hay dos juntos, dos veces. Las pruebas de escrituras seguidas no podían separarlos.

**Las reglas.** Con la tabla buena bastan tres:

1. Una escritura tiene que llegar 17 ticks del VDP (2,8 ciclos de Z80) antes de un hueco para usarlo. Si no, espera al siguiente.
2. Una escritura que llega mientras la anterior espera su hueco la sustituye: se pierde el byte anterior y lo demás queda corrido.
3. Un acceso dura 10 ticks (1,7 ciclos). La escritura que llega en ese tiempo mete su dato en la dirección que se está accediendo, y su propio acceso, en el hueco siguiente, queda vacío: el puntero avanza y no se guarda nada. Un acceso vacío también es un acceso: la escritura que llega mientras dura llena esa dirección y deja vacía la siguiente.

Se han quitado la regla de la escritura tardía (v0.22p), la de la petición vista dos veces (v0.22s), la de la dirección saltada (v0.22s, v0.22u) y la excepción del margen (v0.22v). Lo que describían sale de la regla 3 y de la tabla: las direcciones saltadas a 21 T, por ejemplo, son cadenas de accesos vacíos que la escritura siguiente va llenando.

**Resultado.** Error sumado frente al aparato (menos es mejor; dos pasadas del aparato difieren entre sí en unos 24):

| | v0.22ab | v0.22ac | v0.22ad |
|---|---|---|---|
| Parejas (`VRAMMD6B`) | 107 | 81 | 25 |
| Escrituras seguidas (`VRAMMED5`) | 107 | 83 | 74 |

Escrituras seguidas, por 1024 escrituras, corridos + sin escribir + saltados, aparato / v0.22ad: 17 T 159+13+0 / 158+13+0; 18 T 121+12+0 / 125+9+0; 19 T 112+7+1 / 113+7+0; 20 T 86+4+5 / 82+4+4; 21 T 78+8+14 / 70+7+15; 22 T 53+26+5 / 55+23+3; 23 T 32+52+2 / 25+59+1; 24 T 4+35+0 / 10+35+2. Flojo: la rutina de carga de Bestial Warrior pierde 85 bytes por pasada frente a 75 del aparato; la del juego, 78 frente a 76.

### 24. Sony HB-20P: línea de 228 ciclos de Z80 (v0.22ae)

Desde la v0.22p el XML del HB-20P llevaba `<z80_freq_for_vdp_line>3598900`: como el Z80 y el VDP tienen cristales distintos, una línea del VDP dura 229,23 ciclos de Z80 en el aparato (229,22 medido con `VRAMMD6B`), y ese ajuste lo reproducía. Tiburoncio compara los juegos con su HB-20P sin ese ajuste y le salen bien; con él, el Obliterator sale peor. A propuesta suya se quitan el ajuste y el código que lo leía.

En las pruebas de volcado ocurre lo contrario: el error sumado frente al aparato es 25 con el ajuste y 47 sin él en las parejas, y 74 frente a 114 en las escrituras seguidas. Sin el ajuste, 228 es múltiplo de 19, de 12 y de 57, y las escrituras a esos ritmos caen siempre en el mismo punto de la línea. Queda pendiente entender por qué los juegos se ven mejor sin él.

### 25. Una carpeta del PC como tarjeta SD (v0.22ak, v0.22al)

openMSX solo acepta como tarjeta SD un archivo de imagen. Para usar una carpeta grande del PC con la MegaFlashROM SCC+ SD hay una orden nueva, que hace la imagen y la pone en el cartucho:

```
ext MegaFlashROM_SCC+_SD
sd_from_dir D:/MSX/juegos
```

También está en el menú «Media», dentro de cada tarjeta SD: «Use a folder as SD card...».

- La imagen lleva una partición FAT16 de Nextor, del tamaño de la carpeta más 16 MB libres. `-free <MB>` cambia el espacio libre y `-size <MB>` fija el tamaño. El máximo es 2000 MB.
- Se copian los archivos y las subcarpetas. Los nombres largos quedan en formato 8.3.
- Con dos tarjetas, `-card hdb` elige la segunda.
- Después hay que reiniciar el MSX para que Nextor vea la tarjeta. La tarjeta de la primera ranura es la unidad **B:** y la de la segunda la C:. La A: es el disco ROM del cartucho y, en un turbo R, la D: es la disquetera.
- La imagen es una copia y se guarda en la carpeta `sd_from_dir` de los datos de usuario de openMSX. Los cambios hechos desde el MSX no llegan a la carpeta del PC hasta que se ejecuta `sd_to_dir` (en el menú, «Copy the card back to its folder»), que copia el contenido de la tarjeta a la carpeta de origen o a la que se indique.
- Al repetir la orden con la misma tarjeta, la imagen anterior se borra.

Estado: probado con la ROM del cartucho en un FS-A1GT emulado (tarjetas de 47 MB y de 600 MB, con subcarpetas, y copia de vuelta a la carpeta). En la v0.22ak la partición llevaba el tipo 0Eh, que el Nextor del cartucho (2013) no reconoce, y la tarjeta se quedaba sin letra de unidad; desde la v0.22al lleva el tipo 06h (aviso de Roberto Álvarez).

### 26. MoonSound con 2 MB de RAM de muestras (v0.22am)

La extensión `moonsound` de openMSX lleva 640 KiB de RAM de muestras. Hay una extensión nueva, `moonsound_2MB` (en el menú, «MoonSound 2MB»), igual que aquella pero con 2048 KiB, que es el máximo de una MoonSound. Usa la misma ROM `yrw801.rom`. Sirve para los programas que piden más de 640 KiB. No se puede poner a la vez que la `moonsound` normal, porque usan los mismos puertos.

### 27. Pinball Dreams (Maggoo) con mapper NEO-8 (v0.22an)

La base de datos (`share/softwaredb.xml`) marcaba las ROM de 8 MB de Pinball Dreams como ASCII8. La cabecera de las ROM dice `ROM_NEO8` y el juego usa segmentos por encima del 255. Con ASCII8 la versión MSX2 arrancaba, pero la versión «CPC» del menú inicial se quedaba colgada. Las compilaciones 124 y 142 llevan ahora el tipo NEO-8.

### 28. V9990: interrupción de línea en modo «overscan» (v0.22ao)

El V9990 tiene modos sin borde (B0, B2 y B4, con MCS = 1 en el puerto 67h) que en PAL muestran 290 líneas en lugar de 212. openMSX contaba la línea de interrupción (R#10 y R#11) desde la primera de esas 290. En un V9990 real se cuenta desde donde empieza la pantalla normal: 41 líneas más abajo en PAL y 14 en NTSC. Es el mismo desfase que openMSX ya aplicaba a las coordenadas del cursor.

Medida: programa PDTEST4 en un FS-A1ST con un GFX9000. Llena la VRAM con bandas numeradas y cambia R#17 en la interrupción de línea. Con la línea 54, el cambio se ve en la línea 96 de la imagen en PAL y en la 69 o 70 en NTSC; unas 2 líneas son la demora de la BIOS. En modo normal (PDTEST3) el aparato y openMSX ya coincidían.

Efecto: la versión V9990 de Pinball Dreams (Maggoo) parte la pantalla con esa interrupción. En openMSX salía bien, y en el MSX real sale con una franja de la mesa repetida bajo el marcador y la imagen cortada abajo. Ahora FERPECT la muestra como el aparato real. El cambio está en `V9990::scheduleHscan`.

### 29. V9990: 276 líneas visibles en overscan PAL (v0.22ap)

En overscan PAL el V9990 genera 290 líneas. openMSX enseña siempre 240, las del centro, y cortaba 25 por arriba y 25 por abajo. Un monitor real (Samsung SyncMaster 711MP, con PDTEST4) enseña de la línea 12 a la 285. FERPECT pinta ahora 276 líneas, de la 10 a la 285, cuando el V9990 está en overscan PAL. La ventana no cambia de tamaño, así que cada línea es un 13 % más baja, igual que en una pantalla PAL.

Cómo está hecho: los fotogramas del V9990 se crean con 276 líneas y `V9990SDLRasterizer::frameStart` usa 240 o 276 (`RawFrame::setVisibleHeight`). Los demás modos y el vídeo del MSX siguen con 240. Límites: con una altura que no es 240 ni 480, los escaladores `hq` no suavizan esas líneas, y las grabaciones de vídeo y las capturas `-raw` toman la línea más cercana.

### 30. turbo R: refresco de memoria del R800 con código en cartucho (v0.22aq)

El R800 para cada 210 ciclos para refrescar la memoria. openMSX cuenta 25 ciclos por refresco. En un FS-A1ST real, con el programa en un cartucho, cada refresco cuesta 28 ciclos. Con el programa en la RAM son 25, como en openMSX.

Medidas (cuentas del temporizador de 3,911 µs de los puertos E6h y E7h; código en cartucho, R800):

| Prueba | Real | Antes | Ahora |
|---|---|---|---|
| trtest, bucle vacío | 1025 | 1002 | 1025 |
| trtest, OPLL | 1702 | 1665 | 1701 |
| trtest, PSG | 1702 | 1664 | 1701 |
| trtest, leer RAM | 1186 | 1173 | 1186 |
| trtest, leer ROM | 1523 | 1507 | 1523 |
| trtest, NOP en ROM | 509 | 498 | 509 |
| trtest, escribir VRAM | 4540 | 4540 | 4541 |
| FHTEST2 B, bucle de espera | 20584 | 20223 | 20584 |
| FHTEST2 A, 240 lecturas de estado del VDP | 4476 | 4381 | 4423 (4474 desde la v0.22ar) |

Las pruebas con el código en RAM (trtest2) y todas las de Z80 dan lo mismo que antes. El cambio está en `R800::R800RefreshSlow`.

Iron Horse (port de Maggoo) seguía dando más saltos de imagen que en el aparato real: ver la sección 31.

### 31. turbo R: entrada en la interrupción del R800 y lectura del VDP tras un refresco (v0.22ar)

Iron Horse (port de Maggoo) parte la pantalla así: en cada interrupción de línea pone R#19 unas 5 líneas más abajo y espera el flag FH con lecturas seguidas de S#1 (`in a,(99h)`, `rra`, `jp c`). Si una lectura cae en el instante en que el VDP pone el flag, el flag se pierde y la imagen salta un cuadro. Pasa también en el aparato real, y el chip real pierde el flag con la misma frecuencia que el emulado (FHTEST1). Pero el juego daba unos 0,7 saltos por segundo en un FS-A1ST real y más de 3 en FERPECT: las lecturas del emulador caían en otro instante.

Medida: FHTEST3 copia la rutina de interrupción (IM 2, en RAM), la espera y el bucle principal del juego. Hace 900 esperas por columna y cuenta las que no ven el flag. Antes de cada espera ejecuta de 0 a 62 NOP en RAM, 1 ciclo del R800 cada uno. El resultado es una curva con un pico y un valle. En el FS-A1ST real el pico cae unos 30 ciclos antes que en la v0.22aq.

Dos cambios dejan la curva como en el aparato:

- El R800 tarda 20 ciclos más en aceptar una interrupción (`CC_IRQ1` y `CC_IRQ2` en `R800.hh`; openMSX tenía ese valor marcado como pendiente de comprobar). Medido en IM 2; en IM 1 se supone igual.
- Un acceso al VDP que llega entre 62 y 82 ciclos después del anterior tarda 2 ciclos más (`VDPIODelay::delay`). Pasa en un bucle de lecturas cuando cae un refresco de memoria. Con esto FHTEST2 A da 4474 (real 4476).

| Fallos de 900 con K NOP | K=0 | 8 | 16 | 24 | 32 | 40 | 48 | 56 |
|---|---|---|---|---|---|---|---|---|
| FS-A1ST real | 216 | 50 | 53 | 39 | 34 | 133 | 248 | 258 |
| v0.22aq | 35 | 73 | 202 | 196 | 204 | 42 | 27 | 33 |
| v0.22ar | 189 | 29 | 32 | 30 | 71 | 77 | 195 | 270 |

Iron Horse, 32 segundos de juego con las mismas teclas: 118 saltos en la v0.22aq y 35 en la v0.22ar (1,1 por segundo). Las demás pruebas de turbo R (trtest, trtest2, FHTEST1, FHTEST2 B) dan lo mismo que antes.

### 32. Cintas TSX con versión anterior a la 1.21 (v0.22as)

La cabecera de un TSX lleva un número de versión. openMSX rechazaba los ficheros con menos de 1.21 y decía «TSX version below 1.21». Los bloques que sabe leer existen desde versiones anteriores del formato, y hay cintas marcadas 1.13: MAKETSX lo pone así cuando la cinta no lleva ningún bloque propio de MSX (#4B). Es el caso de las partes 2 (Unarmed Combat) y 3 (Sword Fighting) de The Way of the Tiger, que solo llevan bloques turbo.

FERPECT acepta ahora cualquier versión 1.xx. Con las cuatro cintas de The Way of the Tiger en un Sony HB-20P emulado, la cinta maestra carga, se elige la práctica 2, y la parte 2 carga y arranca.

### 33. Mac: atajos de teclado que se ejecutaban dos veces (v0.22at)

Con los menús en la barra del sistema, macOS ejecuta la opción del menú que tiene el atajo y además SDL entrega la tecla a openMSX, que tenía la misma orden asignada. El resultado: ⌘P, ⌘T, ⌘U y ⌘L no hacían nada (la orden se ejecutaba dos veces) y ⌘R reiniciaba el MSX y a la vez intentaba cargar el estado rápido.

- Las órdenes ⌘D, ⌘P, ⌘T, ⌘L, ⌘U y ⌘Q quedan solo en el menú.
- ⌘R es Reiniciar. El estado rápido se guarda con ⌘S y se carga con ⇧⌘R (antes ⌘R).
- El menú Visualización ya no ofrece el tamaño x1: openMSX no baja de x2.

Aviso de Xavi Sorinas (macOS 10.13). Sin probar en un Mac.

## Descarga

En [Releases](../../releases) están los paquetes (desde la v0.22j):
- **Windows** de 64 bits (`windows-x86_64.zip`): se descomprime y se ejecuta `openmsx.exe`.
- **Linux** de 64 bits (`linux-x86_64.zip`): se descomprime y se ejecuta `bin/openmsx`.
- **macOS 10.13 «High Sierra» a 13.2** (`mac-10.13-x86_64.dmg`, solo Intel, desde la v0.22ah): los otros dos paquetes piden macOS 13.3. Este lleva dentro su propia biblioteca de C++ y está compilado con 10.13 como mínimo (`FERPECT_OSX_VER` y `FERPECT_LIBCXX` en `build/platform-darwin.mk`; `.github/actions/libcxx-static`; comprobación en `build/package-darwin/comprobar_minimo.sh`). Hecho a petición de FX y con su informe. Sin probar en un Mac con High Sierra. Se abre igual que los otros (ver abajo).
- **macOS** (`mac-arm64.dmg` para Apple Silicon, `mac-x86_64.dmg` para Intel): desde la v0.22l la aplicación va firmada «ad hoc» (sin certificado de Apple). Ya no sale «está dañado», pero la primera vez macOS avisa de que no puede comprobarla: en macOS 15 o posterior, Ajustes del Sistema → Privacidad y seguridad → «Abrir igualmente»; en versiones anteriores, clic derecho → Abrir. También vale quitarle la cuarentena en Terminal con `xattr -cr /Applications/openMSX.app`. Quitar el aviso del todo exige una cuenta de desarrollador de Apple (99 $ al año) para firmar y notarizar.

Las ROM de sistema se ponen en `share/systemroms`, igual que en openMSX. Todo lo compila GitHub Actions (`.github/workflows/ferpect.yml`) con las mismas recetas que las versiones de prueba oficiales.

## Licencia y créditos

- openMSX es © el openMSX Team, con licencia **GPL v2** (`doc/GPL.txt`). Esta versión, con sus cambios, tiene la misma licencia.
- Cambios de araubi, desarrollados con Claude (Anthropic).
- Emulación del V9968: **buppu3** (rama `msx2pp` de https://github.com/buppu3/openMSX), adaptada aquí al reloj y a las tablas de FERPECT.
- Datos técnicos: Grauw (MSX Assembly Page), HRA! (Takayuki Hara) y la documentación de Yamaha que ellos citan.
- No es una versión oficial de openMSX. Los fallos de estos cambios no son responsabilidad del equipo de openMSX.
