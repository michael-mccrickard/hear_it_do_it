class_name UiText
extends RefCounted
## Every piece of on-screen text Godot draws, by id, in each language: one
## table for the translator, as Phrases is for speech. (Text baked into art,
## like the building signs, isn't here. Debug and dashboard status lines
## aren't either: they're for development only.)
##
## Each caller picks the language. Text written to the learner (the opening
## card, caption speaker names, the CC tooltip) is in L1:
## UiText.t(id, Episode.l1()). Text that belongs to the story's world (the
## order board, Sí / No, the lists, the order papers, Jorge's note) is in L2:
## UiText.t(id, Episode.language).
##
## A new language is a new key in each entry. A missing one falls back to
## English, then to the id itself, so a gap shows on screen instead of
## breaking. "{l2}" in a string is replaced by the name of the language being
## learned (pass it as `l2`), written in the string's language ("Spanish",
## "inglés").

const TEXT := {
	# --- episode titles (dashboard menu) ---------------------------------------------
	"ep1_title": {"en": "Rosa's Birthday", "es": "El cumpleaños de Rosa"},
	"ep2_title": {"en": "Where's Canela?", "es": "¿Dónde está Canela?"},
	"ep3_title": {"en": "The Cake Contest", "es": "El concurso de pasteles"},
	"ep4_title": {"en": "The Post Office", "es": "Correos"},
	"ep5_title": {"en": "The New Café", "es": "El café nuevo"},
	"ep6_title": {"en": "Orders", "es": "Pedidos"},
	"ep7_title": {"en": "The Clinic", "es": "La clínica"},
	"ep8_title": {"en": "Dance Test", "es": "Prueba de baile"},

	# --- opening cards (L1) ------------------------------------------------------------
	"intro_start": {"en": "START", "es": "EMPEZAR"},
	"ep1_intro_title": {"en": "Congratulations!", "es": "¡Felicidades!"},
	"ep1_intro_body": {
		"en": "You've been hired to work at Jorge's Produce Stand.\nYou'll be packing and delivering orders.\nEveryone will speak to you in {l2}.",
		"es": "Te contrataron para trabajar en el puesto de frutas de Jorge.\nVas a empacar y entregar pedidos.\nTodos te van a hablar en {l2}.",
	},
	"ep2_intro_title": {"en": "Welcome back!", "es": "¡Hola otra vez!"},
	"ep2_intro_body": {
		"en": "Today Jorge's Produce Stand has new fruit and vegetables...\nand a visitor.\nEveryone will speak to you in {l2}.",
		"es": "Hoy el puesto de Jorge tiene frutas y verduras nuevas...\ny una visita.\nTodos te van a hablar en {l2}.",
	},
	"ep3_intro_title": {"en": "The Cake Contest", "es": "El concurso de pasteles"},
	"ep3_intro_body": {
		"en": "You arrive at Jorge's and find this note:",
		"es": "Llegas al puesto de Jorge y encuentras esta nota:",
	},
	# Jorge's note on Episode 3's card: in L2, the first thing the player reads.
	"ep3_intro_note": {
		"es": "Hoy es el concurso de pasteles.\nPor favor, ve a la panadería ahora.\n\n—Jorge",
		"en": "Today is the cake contest.\nPlease go to the bakery now.\n\n—Jorge",
	},
	"ep4_intro_title": {"en": "The Post Office", "es": "Correos"},
	"ep4_intro_body": {
		"en": "Julia at the clothing store needs your help today.",
		"es": "Julia, de la tienda de ropa, necesita tu ayuda hoy.",
	},
	"ep5_intro_title": {"en": "The New Café", "es": "El café nuevo"},
	"ep5_intro_body": {
		"en": "Julia and Gabriel are opening a café. You find this note:",
		"es": "Julia y Gabriel van a abrir un café. Encuentras esta nota:",
	},
	# Julia's note on Episode 5's card, in L2.
	"ep5_intro_note": {
		"es": "Estoy en el café nuevo.\nPor favor, ven a ayudarme.\n\n—Julia",
		"en": "I'm at the new café.\nPlease come and help me.\n\n—Julia",
	},

	"ep6_intro_title": {"en": "Orders", "es": "Pedidos"},
	"ep6_intro_body": {
		"en": "Julia and Gabriel's café is very busy today. Go and help them!",
		"es": "El café de Julia y Gabriel tiene mucho trabajo hoy. ¡Ve a ayudarlos!",
	},
	"ep7_intro_title": {"en": "The Clinic", "es": "La clínica"},
	"ep7_intro_body": {
		"en": "There's a new clinic in town. You find this note:",
		"es": "Hay una clínica nueva en el pueblo. Encuentras esta nota:",
	},
	# Juan's note on Episode 7's card, in L2.
	"ep7_intro_note": {
		"es": "Hoy abro la clínica nueva.\nNecesito ayuda en la recepción.\n\n—Juan",
		"en": "I'm opening the new clinic today.\nI need help at the front desk.\n\n—John",
	},
	# Episode 8 is a test scene with no card (Story.opening_scene); these are
	# here so nothing is missing.
	"ep8_intro_title": {"en": "Dance Test", "es": "Prueba de baile"},
	"ep8_intro_body": {
		"en": "Jorge, Rosa and Lucy dance.",
		"es": "Jorge, Rosa y Lucía bailan.",
	},
	# Episode 6's order slip button (L2, translated on mouseover).
	"e6_send": {"es": "ENVIAR", "en": "SEND"},

	# --- language names, for "{l2}" and the dashboard ---------------------------------
	"lang_es": {"en": "Spanish", "es": "español"},
	"lang_en": {"en": "English", "es": "inglés"},
	# The dashboard's language buttons, each in its learner's L1.
	"learn_es": {"en": "Learn Spanish", "es": "Aprender español"},
	"learn_en": {"en": "Learn English", "es": "Aprenda inglés"},

	# --- dialog buttons ----------------------------------------------------------------
	# Sí / No are the player's answers, in L2 (each plays the player's voice).
	"dialog_yes": {"es": "Sí", "en": "Yes"},
	"dialog_no": {"es": "No", "en": "No"},
	# CONTINUE / RESTART are in L2 too, translated on mouseover (with CC on).
	"dialog_continue": {"en": "CONTINUE", "es": "CONTINUAR"},
	"dialog_restart": {"en": "RESTART", "es": "REINICIAR"},

	# --- the stand's order board (L2) ---------------------------------------------------
	"sign_welcome": {"es": "¡Bienvenidos a Frutas Jorge!", "en": "Welcome to Jorge's!"},
	"sign_order": {"es": "Pedido #%d", "en": "Order #%d"},
	"sign_customer": {"es": "Cliente: %s", "en": "Customer: %s"},
	"sign_count": {"es": "%d de %d", "en": "%d of %d"},
	"shop_bakery": {"es": "Panadería", "en": "Bakery"},
	"shop_clothing": {"es": "Tienda de ropa", "en": "Clothing store"},
	"shop_beverage": {"es": "Tienda de bebidas", "en": "Beverage store"},

	# --- Episode 1: the word beside each sketch on Jorge's list, by item (L2) -------------
	"ep1_list_cake_chocolate": {"es": "chocolate", "en": "chocolate"},
	"ep1_list_cake_strawberry": {"es": "fresa", "en": "strawberry"},
	"ep1_list_cake_lemon": {"es": "limón", "en": "lemon"},
	"ep1_list_dress_blue": {"es": "azul", "en": "blue"},
	"ep1_list_dress_red": {"es": "rojo", "en": "red"},
	"ep1_list_dress_yellow": {"es": "amarillo", "en": "yellow"},
	"ep1_list_wine_white": {"es": "blanco", "en": "white"},
	"ep1_list_wine_red": {"es": "tinto", "en": "red"},

	# --- Episode 4: order papers and lists (L2) ------------------------------------------
	"name_label": {"es": "Nombre:", "en": "Name:"},
	# Countries by the customer's flag code.
	"country_GT": {"es": "Guatemala", "en": "Guatemala"},
	"country_CO": {"es": "Colombia", "en": "Colombia"},
	"country_US": {"es": "Estados Unidos", "en": "the United States"},
	"country_AR": {"es": "Argentina", "en": "Argentina"},
	"country_ES": {"es": "España", "en": "Spain"},

	# --- names on mouseover (hover_names.gd): L2, and L1 too with captions on ------------
	# Bare nouns: no colors, sizes or flavors (that's what the player listens for).
	# Spanish with its article, for the gender. "person_" ids are proper names
	# (some characters go by another name in English).
	"person_jorge": {"es": "Jorge", "en": "Jorge"},
	"person_rosa": {"es": "Rosa", "en": "Rosa"},
	"person_gabriel": {"es": "Gabriel", "en": "Gabriel"},
	"person_julia": {"es": "Julia", "en": "Julia"},
	"person_carlos": {"es": "Carlos", "en": "Carlos"},
	"person_maria": {"es": "María", "en": "María"},
	"person_lucia": {"es": "Lucía", "en": "Lucy"},
	"person_isabella": {"es": "Isabella", "en": "Elizabeth"},
	"person_juan": {"es": "Juan", "en": "John"},
	"person_manuel": {"es": "Manuel", "en": "Manny"},
	"name_e6_cafe": {"es": "el café", "en": "coffee"},
	"name_e6_cerveza": {"es": "la cerveza", "en": "beer"},
	"name_e6_te": {"es": "el té", "en": "tea"},
	"name_e6_chocolate": {"es": "el chocolate caliente", "en": "hot chocolate"},
	"name_e6_jugo": {"es": "el jugo de naranja", "en": "orange juice"},
	"name_e6_agua": {"es": "el agua", "en": "water"},
	"name_e6_medialuna": {"es": "la medialuna", "en": "croissant"},
	"name_e6_tostada": {"es": "la tostada", "en": "toast"},
	"name_e6_sandwich": {"es": "el sándwich", "en": "sandwich"},
	"name_e6_sopa": {"es": "la sopa", "en": "soup"},
	"name_e6_ensalada": {"es": "la ensalada", "en": "salad"},
	"name_e6_pastel": {"es": "el pastel", "en": "cake"},
	"name_e6_leche": {"es": "la leche", "en": "milk"},
	"name_e6_azucar": {"es": "el azúcar", "en": "sugar"},
	"name_e6_hielo": {"es": "el hielo", "en": "ice"},
	"name_e6_limon": {"es": "el limón", "en": "lemon"},
	"name_e6_crema": {"es": "la crema", "en": "whipped cream"},
	"name_e6_cremacafe": {"es": "la crema para café", "en": "creamer"},
	"name_e6_mantequilla": {"es": "la mantequilla", "en": "butter"},
	"name_e6_mermelada": {"es": "la mermelada", "en": "jam"},
	"name_e6_jamon": {"es": "el jamón", "en": "ham"},
	"name_e6_queso": {"es": "el queso", "en": "cheese"},
	"name_e6_tomate": {"es": "el tomate", "en": "tomato"},
	"name_e6_lechuga": {"es": "la lechuga", "en": "lettuce"},
	"name_e6_pollo": {"es": "el pollo", "en": "chicken"},
	"name_e6_cebolla": {"es": "la cebolla", "en": "onion"},
	"name_e6_aguacate": {"es": "el aguacate", "en": "avocado"},
	"name_e6_malvaviscos": {"es": "los malvaviscos", "en": "marshmallows"},
	"name_e6_bag": {"es": "la bolsa", "en": "bag"},
	"name_e6_plate": {"es": "el plato", "en": "plate"},
	"name_e6_glass": {"es": "el vaso", "en": "glass"},
	"name_e6_spoon": {"es": "la cuchara", "en": "spoon"},
	"name_e6_microwave": {"es": "el microondas", "en": "microwave"},
	"name_e6_tray": {"es": "la bandeja", "en": "tray"},
	"name_clinic": {"es": "la clínica", "en": "clinic"},
	"name_e7_chart": {"es": "el cuerpo", "en": "body"},
	"e7_chart_sign": {"es": "Ficha", "en": "Chart"},
	"e7_chart_where": {"es": "¿Dónde duele?", "en": "Where does it hurt?"},
	"e7_chart_heart": {"es": "Dolor de corazón", "en": "Heartache"},
	"e7_chart_photo": {"es": "Foto del paciente", "en": "Patient photo"},
	"e7_chart_heart_ok": {"es": "Corazón: OK", "en": "Heart: OK"},
	"name_e7_hielo": {"es": "el hielo", "en": "ice pack"},
	"name_e7_venda": {"es": "la venda", "en": "bandage"},
	"name_e7_curita": {"es": "la curita", "en": "small bandage"},
	"name_e7_muleta": {"es": "la muleta", "en": "crutch"},
	"name_e7_agua": {"es": "el agua", "en": "water"},
	"name_e7_bolsa": {"es": "la bolsa de agua caliente", "en": "hot water bottle"},
	"name_e7_termometro": {"es": "el termómetro", "en": "thermometer"},
	"name_e7_medicina": {"es": "la medicina", "en": "medicine"},
	"name_e7_aspirina": {"es": "la aspirina", "en": "aspirin"},
	"name_e7_gotas": {"es": "las gotas", "en": "drops"},
	"name_e7_cabinet": {"es": "el botiquín", "en": "supply cabinet"},
	"name_e6_bell": {"es": "la campana", "en": "bell"},
	"name_e6_small": {"es": "la taza", "en": "cup"},
	"name_e6_big": {"es": "la taza", "en": "cup"},
	"name_e6_phone": {"es": "el teléfono", "en": "phone"},
	"name_e6_slip": {"es": "el pedido", "en": "order"},
	"name_e6_tablet": {"es": "la tableta", "en": "tablet"},
	"name_e6_clock": {"es": "el reloj", "en": "clock"},
	"name_produce_stand": {"es": "el puesto de frutas", "en": "produce stand"},
	"name_bakery": {"es": "la panadería", "en": "bakery"},
	"name_cafe": {"es": "el café", "en": "café"},
	"name_beverage_store": {"es": "la tienda de bebidas", "en": "beverage store"},
	"name_clothing_store": {"es": "la tienda de ropa", "en": "clothing store"},
	"name_park": {"es": "el parque", "en": "park"},
	"name_post_office": {"es": "la oficina de correos", "en": "post office"},
	"name_banana": {"es": "el plátano", "en": "banana"},
	"name_apple": {"es": "la manzana", "en": "apple"},
	"name_orange": {"es": "la naranja", "en": "orange"},
	"name_cherry": {"es": "la cereza", "en": "cherry"},
	"name_pear": {"es": "la pera", "en": "pear"},
	"name_lemon": {"es": "el limón", "en": "lemon"},
	"name_strawberry": {"es": "la fresa", "en": "strawberry"},
	"name_grapes": {"es": "las uvas", "en": "grapes"},
	"name_pepper": {"es": "el pimiento", "en": "pepper"},
	"name_cherry_bag": {"es": "la bolsa de cerezas", "en": "bag of cherries (1/2 kilogram, about a pound)"},
	"name_strawberry_box": {"es": "la caja de fresas", "en": "box of strawberries"},
	"name_crate": {"es": "la caja", "en": "crate"},
	"name_box": {"es": "la caja", "en": "box"},
	"name_cake": {"es": "el pastel", "en": "cake"},
	"name_plate": {"es": "el plato", "en": "plate"},
	"name_table": {"es": "la mesa", "en": "table"},
	"name_chair": {"es": "la silla", "en": "chair"},
	"name_flowers": {"es": "las flores", "en": "flowers"},
	"name_cart": {"es": "el carrito", "en": "cart"},
	"name_dress": {"es": "el vestido", "en": "dress"},
	"name_shirt": {"es": "la camisa", "en": "shirt"},
	"name_wine": {"es": "el vino", "en": "wine"},
	"name_dog": {"es": "el perro", "en": "dog"},
	"name_leash": {"es": "la correa", "en": "leash"},
	"name_medal": {"es": "la medalla", "en": "medal"},
	"name_money": {"es": "el dinero", "en": "money"},
	"name_bill": {"es": "el billete", "en": "bill"},
	"name_list": {"es": "la lista", "en": "list"},
	"name_order": {"es": "el pedido", "en": "order"},
	"name_note": {"es": "la nota", "en": "note"},
	"name_poster": {"es": "el cartel", "en": "poster"},

	# --- scene titles in the pause menu's review list (L1; see UiText.scene) ------------
	# {place} is a "name_..." of a place, {n} the order's number.
	"scene_packing": {"es": "Pedido {n}: preparar la caja", "en": "Order {n}: packing the crate"},
	"scene_order_stand": {"es": "Pedido {n}: de vuelta en el puesto", "en": "Order {n}: back at the stand"},
	"scene_order_shop": {"es": "Pedido {n}: en {place}", "en": "Order {n}: at the {place}"},
	"scene_at": {"es": "En {place}", "en": "At the {place}"},
	"scene_search": {"es": "La búsqueda: en {place}", "en": "The search: at the {place}"},
	"scene_julia_help": {"es": "Julia necesita tu ayuda", "en": "Julia needs your help"},
	"ep1_scene_errand": {"es": "Jorge necesita un favor", "en": "Jorge needs a favor"},
	"ep1_scene_shopping": {"es": "De compras: en {place}", "en": "Shopping: at the {place}"},
	"ep1_scene_check": {"es": "Jorge revisa las compras", "en": "Jorge checks the shopping"},
	"ep1_scene_party": {"es": "La fiesta de Rosa", "en": "Rosa's party"},
	"ep2_scene_favor": {"es": "Rosa necesita tu ayuda", "en": "Rosa needs your help"},
	"ep2_scene_rosa": {"es": "De vuelta con Rosa", "en": "Back with Rosa"},
	"ep2_scene_dog": {"es": "¿Es Canela?", "en": "Is this Canela?"},
	"ep3_scene_list": {"es": "Pedido {n}: recibir la lista", "en": "Order {n}: getting the list"},
	"ep3_scene_contest": {"es": "Empieza el concurso", "en": "The contest begins"},
	"ep3_scene_bronze": {"es": "La medalla de bronce", "en": "The bronze medal"},
	"ep3_scene_silver": {"es": "La medalla de plata", "en": "The silver medal"},
	"ep3_scene_gold": {"es": "La medalla de oro", "en": "The gold medal"},
	"ep3_scene_surprise": {"es": "Una sorpresa", "en": "A surprise"},
	"ep3_scene_stolen": {"es": "¿Dónde está Canela?", "en": "Where's Canela?"},
	"ep3_scene_back": {"es": "Canela vuelve", "en": "Canela comes back"},
	# {who}: the customer, as the player hears their name.
	"ep4_scene_pack": {"es": "Pedido de {who}: preparar la caja", "en": "{who}'s order: packing the box"},
	"ep4_scene_mail": {"es": "Pedido de {who}: en el correo", "en": "{who}'s order: at the post office"},
	"ep4_scene_more": {"es": "Más pedidos", "en": "More orders"},
	"ep4_scene_packed": {"es": "Todas las cajas están listas", "en": "All the boxes are ready"},
	"ep4_scene_note": {"es": "Una nota de Julia", "en": "A note from Julia"},
	"ep4_scene_lovers": {"es": "Julia y Gabriel", "en": "Julia and Gabriel"},
	"ep4_scene_buying": {"es": "Comprar el vino", "en": "Buying the wine"},
	"ep4_scene_wine": {"es": "El vino", "en": "The wine"},
	# {part}: the part of the round (tables, flowers, chairs: not said, since
	# that's what the player is listening for).
	"ep5_scene_r1": {"es": "Con Julia: parte {part}", "en": "With Julia: part {part}"},
	"ep5_scene_r2": {"es": "Con Gabriel: parte {part}", "en": "With Gabriel: part {part}"},
	"ep5_scene_r3": {"es": "Los tres juntos: parte {part}", "en": "All together: part {part}"},
	"ep5_scene_julia_done": {"es": "El café de Julia está listo", "en": "Julia's café is ready"},
	"ep5_scene_gabe": {"es": "Llega Gabriel", "en": "Gabriel arrives"},
	"ep5_scene_conflict": {"es": "Vuelve Julia", "en": "Julia comes back"},
	"ep5_scene_finale": {"es": "El café está listo", "en": "The café is ready"},
	"ep6_scene_kitchen": {"es": "En la cocina: pedido {n}", "en": "In the kitchen: order {n}"},
	"ep6_scene_serve_0": {"es": "Servir con Julia: parte {part}", "en": "Serving with Julia: part {part}"},
	"ep6_scene_serve_1": {"es": "Servir con Gabriel: parte {part}", "en": "Serving with Gabriel: part {part}"},
	"ep6_scene_end": {"es": "El final del día", "en": "The end of the day"},
	"ep7_scene_welcome": {"es": "Bienvenido a la clínica", "en": "Welcome to the clinic"},
	"ep7_scene_desk": {"es": "Llega {who}", "en": "{who} arrives"},
	"ep7_scene_next": {"es": "El turno de {who}", "en": "{who}'s turn"},
	"ep7_scene_exam": {"es": "{who} en el consultorio", "en": "{who} in the exam room"},
	"ep7_scene_lunch": {"es": "Se acabó la mañana", "en": "The morning is over"},
	"ep7_scene_canela": {"es": "Rosa y Canela", "en": "Rosa and Canela"},
	"ep7_scene_last": {"es": "La última visita", "en": "The last visit"},
	"ep7_scene_story": {"es": "La historia de Carlos", "en": "Carlos's story"},

	# --- the pause menu (L1) ------------------------------------------------------------
	"pause_episodes": {"es": "Episodios", "en": "Episodes"},
	"pause_exit_title": {"es": "¿Salir del juego?", "en": "Exit the game?"},
	"pause_exit_note": {"es": "La próxima vez, este episodio empezará desde el principio.", "en": "This episode will start over next time."},
	"pause_exit": {"es": "SALIR", "en": "EXIT"},
	"pause_cancel": {"es": "CANCELAR", "en": "CANCEL"},

	# --- text baked into art, for its translation on mouseover ----------------------
	"art_scale": {"es": "BÁSCULA", "en": "SCALE"},

	# --- caption speaker names (L1; shown with "[no audio]" captions) ---------------------
	"speaker_jorge": {"en": "Jorge", "es": "Jorge"},
	"speaker_rosa": {"en": "Rosa", "es": "Rosa"},
	"speaker_baker": {"en": "Gabriel", "es": "Gabriel"},
	"speaker_dress_owner": {"en": "Julia", "es": "Julia"},
	"speaker_wine_seller": {"en": "Carlos", "es": "Carlos"},
	"speaker_maria": {"en": "María", "es": "María"},
	"speaker_lucia": {"en": "Lucy", "es": "Lucía"},
	"speaker_isabella": {"en": "Elizabeth", "es": "Isabella"},
	"speaker_juan": {"en": "John", "es": "Juan"},
	"speaker_manuel": {"en": "Manny", "es": "Manuel"},
	"speaker_you": {"en": "You", "es": "Tú"},
}


## The text for `id` in `lang` (falls back to English, then to the id).
## "{l2}" becomes the name of language `l2` (the one being learned), in `lang`.
static func t(id: String, lang: String, l2 := "") -> String:
	var entry: Dictionary = TEXT.get(id, {})
	var s: String = entry.get(lang, entry.get("en", id))
	if l2 != "" and s.contains("{l2}"):
		s = s.replace("{l2}", lang_name(l2, lang))
	return s


## A scene title: {n} is `n` (left for the caller if 0), {place} the name of a
## place, by shop_id ("produce" for the stand).
static func scene(id: String, lang: String, place_id := "", n := 0) -> String:
	const PLACES := {"produce": "name_produce_stand", "bakery": "name_bakery",
		"clothing": "name_clothing_store", "beverage": "name_beverage_store", "park": "name_park",
		"post_office": "name_post_office", "cafe": "name_cafe"}
	return t(id, lang).replace("{n}", str(n) if n > 0 else "{n}").replace("{place}", t(PLACES.get(place_id, ""), lang))


## The name of a language (`of`), written in another (`in_lang`).
static func lang_name(of: String, in_lang: String) -> String:
	var entry: Dictionary = TEXT.get("lang_" + of, {})
	return entry.get(in_lang, entry.get("en", of))


## Every id with no text yet in `lang` (for checking a new language).
static func missing(lang: String) -> Array:
	return TEXT.keys().filter(func(id): return not TEXT[id].has(lang))
