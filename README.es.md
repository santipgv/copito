# Copito ❄︎

Nieve en el escritorio del Mac. Vive en la barra de menús, sin icono en el Dock, y gasta muy poca memoria y batería. La app sale en español si el Mac está en español, y en inglés en cualquier otro idioma.

**[Descargar la última versión](https://github.com/santipgv/copito/releases/latest)** · [Instalar](#instalar) · [English](README.md)

## Lo que hace

- **Nieve que cae** en tres profundidades, con ráfagas suaves de viento.
- **Cuaja** encima de las ventanas y de los widgets del escritorio, sigue las esquinas redondeadas y resbala al mover una ventana. Si cierras una ventana, su nieve cae.
- **Nieve en el suelo** a lo largo del borde de abajo y sobre el Dock. Cuando se llena, pasa un quitanieves que hace bolas y las deja abajo a la izquierda.
- **Escarcha** en las esquinas mientras nieva: se limpia pasando el ratón. **Carámbanos** bajo la barra de menús y en las ventanas: si tocas uno, se parte.
- **El ratón sopla la nieve:** rápido levanta copos; despacio por el suelo deja un surco.
- **Visitas navideñas:** Papá Noel, los Reyes Magos con su estrella, elfos por las ventanas y estrellas fugaces en las noches de las Gemínidas.
- **Sonidos** para todo lo anterior (se pueden quitar).

## Cómo se juega (sin menús)

| Gesto | Resultado |
|---|---|
| Arrastrar una bola y soltarla despacio | Empieza un muñeco. Suelta una segunda y una tercera encima para terminarlo. |
| Arrastrar una bola y lanzarla | Revienta contra las ventanas. |
| Doble clic en la nieve del borde de abajo | Planta un árbol de Navidad. |
| Clic en un árbol | Le pone adornos: luces, bolas, bastones y estrella. |
| Clic derecho en un muñeco o un árbol | Viene un elfo que derrite el muñeco o tala el árbol y se lo lleva. |
| Clic en el saludo de nieve | Una sorpresa navideña. |

La primera vez que se abre, una bienvenida corta explica todo esto. Se puede volver a ver desde el menú.

## Las trastadas de Copito

Copito, la mascota de la app, es un gorila blanco pequeño con gorro de Papá Noel, inspirado en Copito de Nieve, el gorila albino del Zoo de Barcelona. Cada noche de la temporada prepara una trastada que descubres por la mañana. Si el Mac estaba apagado o dormido, la hace la próxima vez que arranca Copito o se enciende la pantalla, a partir de las 5 de la mañana. Solo una al día: la fecha queda guardada.

Trastadas de esta versión (todas con mecánicas que ya existían). Cuanto más cerca está Navidad, más se le va la mano:

| Trastada | Qué te encuentras |
|---|---|
| Muñecos | Seis o más muñecos de nieve a lo largo del borde de abajo, y un par de árboles. |
| Bosque | Seis o más árboles de Navidad con adornos al azar, y un par de muñecos. |
| Nevada | 25 minutos de ventisca de verdad, más unos cuantos muñecos y árboles (no se hace con el ahorro de batería). |
| Mensaje | Un mensaje divertido escrito en la nieve en lugar del saludo, más muñecos y algún árbol. |
| Noche loca | Todo lo anterior a la vez (no se hace con el ahorro de batería). |

Todo queda fuera del Dock, para que Copito y su obra siempre se puedan tocar. "Ver la trastada" en el panel la repite delante de ti.

Después, Copito entra andando sobre los nudillos y se sienta abajo en el escritorio, por encima de los iconos y por debajo de las ventanas. Al hacer clic saluda y enseña una tarjeta con una frase, "¿Quién era Copito de Nieve?" (abre la Wikipedia solo si pulsas) y "Deshacer la trastada". Se puede arrastrar a otro sitio.

- Menú: "Copito y sus trastadas" (activar o desactivar) y "Deshacer la trastada de Copito". Con Opción pulsada aparece "Que Copito haga una trastada" para probarlo al momento.
- Respeta todas las pausas (llamadas, presentaciones, batería baja, escritorio tapado) y la temporada.
- No toca archivos, fondos de pantalla ni ajustes del sistema; todo se puede deshacer.

## Calendario de Adviento (1 al 24 de diciembre)

Cada día el saludo pasa a ser "Adviento · día N". Al hacer clic aparece la sorpresa del día: una lectura navideña (Reina-Valera 1909) o una historia real y bonita de la Navidad, a veces con visita o lluvia de estrellas.

## Fondo de pantalla

Copito nunca cambia tu fondo de pantalla por su cuenta. Si eliges uno de sus fondos en el menú, guarda el que tenías, deja una copia en `~/Library/Application Support/Copito` (así, aunque borres la app, el escritorio no se queda en gris) y te devuelve el tuyo al acabar la temporada o con "Volver al fondo original".

## Temporada

Copito nieva del 1 de diciembre al 6 de enero. El día después de Reyes todo se deshiela, los muñecos se derriten en charcos y Copito se duerme hasta el 1 de diciembre. Los árboles se guardan para el año siguiente. Con "Que nieve igualmente" en el menú se puede saltar.

## Pausas

- En videollamadas (micrófono en uso) y presentaciones de Keynote o PowerPoint, Copito lo esconde todo y vuelve 20 segundos después de colgar.
- Con el ahorro de batería activado: menos nieve con batería y ninguna por debajo del 20 %.
- No cae nieve nueva cuando las ventanas tapan todo el escritorio.

## Versiones

La versión vive en el archivo `VERSION` ([versionado semántico](https://semver.org/lang/es/): `MAYOR.MENOR.PARCHE`).

- `build.sh` la mete en la app, con el número de commits como número de build y el commit, y deja además `dist/Copito-<versión>.zip`.
- La app la enseña en la cabecera del panel de ajustes, al final del menú del copo (clic derecho), en "Acerca de Copito" y en el registro de diagnóstico.
- Tras actualizar, Copito saluda una vez con la versión nueva; "Novedades" en el menú abre las notas de esa versión.
- Los cambios están en [CHANGELOG.md](CHANGELOG.md).

Para publicar una versión:

```bash
./release.sh 1.1.0        # o bien: ./release.sh patch | minor | major
git push origin main --tags
```

`release.sh` comprueba que no haya cambios sin guardar, actualiza `VERSION`, convierte la sección "Unreleased" del changelog en esa versión, hace el commit, crea la etiqueta `v1.1.0` y compila el zip. Si tienes la línea de comandos de GitHub (`gh`), te ofrece crear la release en GitHub con el zip adjunto.

## Instalar

No hace falta compilar nada.

1. Descarga **Copito-x.y.z.zip** de la [última versión](https://github.com/santipgv/copito/releases/latest) (en "Assets"). No uses "Code → Download ZIP": eso es el código, no la app.
2. Descomprímelo y arrastra **Copito** a **Aplicaciones**.
3. Ábrelo. Copito aún no está firmado con cuenta de desarrollador de Apple, así que la primera vez macOS dice que no puede verificarlo y ofrece moverlo a la papelera. Pulsa **Hecho**, no "Mover a la papelera".
4. Abre **Ajustes del Sistema → Privacidad y seguridad**, baja hasta el final y pulsa **Abrir igualmente** junto a Copito. Confirma con tu contraseña. Solo se hace una vez.
5. En el menú del copo, activa **Abrir al iniciar sesión**.

En las versiones recientes de macOS el clic derecho → Abrir ya no se salta este aviso; el paso 4 es el camino.

## Compilar desde el código (desarrolladores)

`Install Copito.command` construye la app desde el código, la copia a Aplicaciones y la abre. Necesita las herramientas de desarrollo de Apple para la línea de comandos (`xcrun`, `swiftc`); si faltan, el script abre su instalador. Lo mismo en Terminal:

```bash
xcode-select --install   # una vez
bash build.sh            # deja Copito.app, Copito.zip y dist/Copito-<versión>.zip
```

Cada versión publicada en GitHub lleva su zip automáticamente: al publicar una release (etiqueta `vX.Y.Z`) se ejecuta el flujo "Release", que compila la app en un Mac de GitHub y adjunta `Copito-X.Y.Z.zip`.

## Por qué gasta poco

- La nieve que cae y las ráfagas las anima Core Animation en la GPU; la app no hace nada por fotograma.
- Para cuajar, Copito solo lee la posición de las ventanas (no títulos ni contenido), unas pocas veces por segundo.
- Cada montón de nieve solo se redibuja cuando cambia.
- Todo se para con la pantalla apagada, y la nieve se pausa con el ahorro de batería, en llamadas y en presentaciones.
