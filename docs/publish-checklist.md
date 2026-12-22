# Checklist para publicar "Football Powers"

Para el dueño del juego. Nada de esto se hace solo: cada paso lo haces tú en Studio o en el Creator Hub
(create.roblox.com). Si algo pide pagar o gastar Robux, pregúntalo antes.

## 1. Antes de compilar
- [ ] En `src/shared/Config.luau` comprobar que están así:
  - `Config.DebugOwnAllInStudio = false`
  - `Config.DebugStadiumLevel = 1`
  - `Config.StartCash = 15`
- [ ] Compilar el lugar: `rojo build -o build/FootballPowers.rbxlx` (o `rojo serve` con el plugin de Rojo).
- [ ] Abrir `build/FootballPowers.rbxlx` en Studio y darle a **Play** una vez: en la ventana Output solo debe salir `[Football Powers] server ready` (el aviso de ProfileStore "API services unavailable" es normal en Studio; en el juego publicado sí guarda).

## 2. Publicar el lugar (te lo pregunto antes)
- [ ] En Studio: **Archivo → Publicar en Roblox como…** (o en el Creator Hub: Creations → Create new experience).
- [ ] Nombre: **Football Powers**. Descripción corta y clara (fútbol, tycoon, poderes; sin marcas reales).
- [ ] Género: Sports (o Tycoon). Dispositivos: PC, móvil, tablet y consola.

## 3. Ajustes del juego (Game Settings / Place Settings)
- [ ] Jugadores máximos: 8–12 (hay 8 parcelas).
- [ ] Público: sí (si quieres probarlo antes con amigos, déjalo privado y luego lo abres).
- [ ] Avatar: se admite R6 y R15 (Player Choice). No hace falta cambiar nada más.
- [ ] StreamingEnabled: desactivado (ya viene así en `default.project.json`).
- [ ] No activar HTTP Requests ni Third Party Sales.
- [ ] Chat: el de Roblox por defecto. Los nombres de club y de camiseta ya pasan por el filtro de texto.
- [ ] **Maturity & Compliance Questionnaire** (Cuestionario de madurez): responder con verdad. Es un juego de fútbol cartoon, sin violencia ni sangre → **Minimal**. Sin esto el juego no se puede jugar.
- [ ] Social Links (opcional): solo enlaces permitidos por Roblox; nada de webs externas en el juego.

## 4. Icono y miniaturas
- [ ] Icono 512×512 (el escudo del club o un estadio) y 2–3 miniaturas.
- [ ] Sin escudos, marcas ni jugadores reales.

## 5. Tienda con Robux (M5) — solo cuando tú quieras
El código ya está hecho (`src/server/Robux.luau`, `src/client/RobuxUI.luau`, `Config.Robux`). Los botones
muestran "Coming soon" hasta que existan los IDs.
- [ ] Crear en el Creator Hub → Monetization los **game passes**: 2x Cash y Auto-Collect (los otros tres
      — Extra Power Slot, VIP Lounge, Club Customizer+ — están marcados como "coming soon" en `Config.Robux`).
- [ ] Crear los **developer products**: Pocket Cash, Bag of Cash, Safe Full of Cash, 2x Cash Boost (15 min), Season Pass (se compra una vez por temporada de 28 días) y Starter Pack.
- [ ] Decidir tú los precios finales en Robux (los de `Config.Robux` son solo sugerencias) y ponerlos iguales en el Creator Hub y en `Config.Robux`.
- [ ] Copiar cada ID a `Config.Robux`: `passId = ...` para los pases y `productId = ...` para los productos (0 = sin configurar).
- [ ] Volver a compilar y publicar los cambios.
- [ ] Probar una compra real: el premio debe llegar una sola vez (los recibos se guardan en `PurchaseIds`).
- [ ] Recordatorio de reglas: nunca vender Scout Tokens y nada que haga ganar partidos.

## 6. Prueba final en el juego publicado
- [ ] Entrar con tu cuenta y con otra cuenta (o un amigo): cada uno recibe su club y su parcela.
- [ ] Salir y volver a entrar: el dinero, instalaciones, futbolistas y equipaciones siguen ahí (DataStore).
- [ ] Comprar una instalación, abrir la tienda con NPC, comer palomitas, sentarse en la grada, entrar a la academia y al mercado.
- [ ] Jugar un partido vs CPU y uno contra otro jugador: música, silbato, animación de regate/entrada, marcador y recompensa.
- [ ] Revisar que la música y los sonidos suenan (los IDs de `Config.Audio` son gratis del Creator Store; se pueden cambiar por otros gratis).

## 7. Después de publicar
- [ ] Cada cambio: `git commit` pequeño → `git push` → `rojo build` → publicar de nuevo.
- [ ] Leer los comentarios y el análisis del Creator Hub para ver dónde se atascan los jugadores.

## Pendiente para más adelante (no bloquea publicar)
- Torneos (copas).
- Promoción de división / renacimiento (Divisiones 4 a 1).
- Los 3 pases marcados como "coming soon" (Extra Power Slot, VIP Lounge, Club Customizer+).
- Más estilos de estadio y celebraciones.
