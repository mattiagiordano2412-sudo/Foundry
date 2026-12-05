extends RefCounted
## Authored looks only. Keyed by persistent roster ID, not streaming slot.
## Outfit IDs 10–14: tailored coat, knit polo, resort linen, blazer, gallery trench.
## Outfit IDs 15–19: varsity, denim, hoodie, track jacket, utility.
## Row: group, outfit, top, bottoms, accent, hair, hair color, accessory,
## character hook, visible habit, temper, pace, stop length, response delay.
const PROFILES := {
	0: [&"uptown",10,"#293441","#343945","#ae5b4b",1,"#302728",11,"Puntuale e impaziente","controlla l’orologio prima di ripartire",3,1.42,2.4,.21],
	1: [&"uptown",13,"#604a64","#302b41","#d0a474",6,"#603626",12,"Diplomatica e attenta","si ferma un momento per osservare chi arriva",2,1.20,4.7,.34],
	2: [&"uptown",11,"#80978a","#dbccb0","#ece0ca",2,"#3d3328",13,"Espansivo, si perde in chiacchiere","si prende pause lunghe davanti alle vetrine",4,1.08,7.3,.51],
	3: [&"uptown",14,"#d4ad81","#525061","#7e4c49",3,"#2b2428",14,"Curiosa ma facilmente distratta","cambia ritmo e si attarda all’angolo",0,1.23,6.6,.41],
	4: [&"uptown",13,"#395766","#a8a38e","#eee0c7",5,"#48362c",11,"Conciso e sempre di fretta","fa una sosta breve prima di cambiare direzione",1,1.52,2.1,.20],
	5: [&"uptown",10,"#743e47","#292d43","#e5bd75",7,"#23212b",15,"Cordiale ma riservata","si ferma ai margini anziché in mezzo al passaggio",0,1.15,5.6,.45],
	6: [&"uptown",14,"#586657","#353d34","#af6c65",9,"#554139",12,"Osservatore metodico","fa una pausa regolare a fine tragitto",4,1.18,5.0,.48],
	7: [&"uptown",11,"#a16a53","#4d4a47","#dfc2a1",0,"#312833",13,"Sportiva e pragmatica","tiene il passo e non si trattiene a lungo",2,1.50,2.9,.26],
	200: [&"uptown",10,"#3e4b66","#2b3541","#d29179",8,"#5d432f",12,"Esigente, con la testa altrove","rallenta per ricontrollare il percorso",1,1.38,4.1,.32],
	201: [&"uptown",13,"#ad8c68","#373c50","#7b4e56",4,"#352927",14,"Gentile ma schiva","fa pause brevi e lascia passare prima gli altri",2,1.10,3.8,.29],
	16: [&"uptown",12,"#e3cfb6","#766d5c","#3a6970",4,"#43372f",16,"Sognatore e amante del mare","si trattiene sulla passeggiata",4,.96,8.0,.56],
	17: [&"uptown",11,"#415963","#c6aa87","#e2d9be",10,"#526176",13,"Competitivo e sempre in movimento","riparte subito alla fine del giro",1,1.56,2.0,.18],
	18: [&"uptown",14,"#8c594d","#655c45","#dcb78b",6,"#5f3425",16,"Ingegnosa e attenta ai dettagli","si ferma spesso per guardare le barche",2,1.20,5.5,.38],
	19: [&"uptown",12,"#a2b9b5","#c8b095","#6d637a",2,"#af7e54",15,"Solare e loquace","passeggia piano, con pause lunghe",3,1.07,7.35,.37],
	20: [&"uptown",12,"#e5bfa2","#486b76","#f7dfb3",1,"#3d2824",14,"Artista impulsiva","alterna un’andatura rapida a soste lunghe",0,1.37,7.0,.28],
	21: [&"uptown",11,"#896a85","#b8b9af","#efe4cd",8,"#342733",13,"Riservato e prudente","osserva con calma prima di riprendere il giro",0,1.05,6.4,.53],
	22: [&"uptown",13,"#577087","#2d4556","#d9a286",7,"#332831",11,"Premuroso e organizzato","cammina con passo regolare lungo la marina",3,1.29,4.3,.23],
	23: [&"uptown",12,"#ded2ab","#675a78","#687e78",5,"#4d372e",16,"Inventiva e ironica","fa una sosta media per osservare il panorama",1,1.19,5.8,.47],
	216: [&"uptown",10,"#3c5a50","#303b44","#b7a688",9,"#6e5038",15,"Calmo e difficile da sorprendere","si concede pause tranquille",4,1.03,6.20,.60],
	217: [&"uptown",14,"#6b6376","#4c3e4e","#d6b38b",3,"#865b41",14,"Discreta e precisa","attraversa il lungomare con passo spedito",2,1.46,3.2,.25],

	176: [&"street",16,"#456e90","#665d4e","#dab17e",8,"#34272b",17,"Altruista e affidabile","controlla con calma la via delle botteghe",3,1.19,5.2,.39],
	177: [&"street",17,"#87634a","#45424e","#dcbba0",0,"#302731",18,"Timido e distratto","indugia prima di riprendere la strada",0,1.03,6.7,.49],
	178: [&"street",19,"#867946","#554946","#e89d5c",11,"#6b3f2a",19,"Lavoratore preciso, gira di fretta","fa un giro veloce e una sosta breve",2,1.54,2.6,.24],
	179: [&"street",15,"#7f4655","#4f4859","#e4bc88",3,"#30303b",20,"Estroversa e spiritosa","si concede una pausa lunga davanti ai negozi",4,1.21,7.1,.52],
	180: [&"street",16,"#647ea4","#333d4b","#d3a28b",6,"#71372b",17,"Indipendente e irrequieta","riparte di scatto appena finisce la pausa",1,1.45,3.1,.19],
	181: [&"street",17,"#4b7f78","#5b515d","#dda579",5,"#42312d",18,"Amichevole e paziente","passeggia e si ferma a guardare le vetrine",3,1.12,6.0,.43],
	382: [&"street",19,"#7b554e","#535c65","#dcac6a",2,"#674535",19,"Curioso e molto prudente","prende tempo prima di cambiare direzione",0,1.16,4.8,.54],
	184: [&"street",15,"#45646b","#5b4849","#f6ba62",10,"#3d4d69",20,"Trascina il gruppo, sempre di corsa","non resta a lungo a bordo campo",1,1.59,2.3,.22],
	185: [&"street",18,"#875679","#4e495c","#e5a984",7,"#3c293e",21,"Giocatrice concentrata","tiene un ritmo sostenuto lungo il campetto",2,1.49,3.6,.29],
	186: [&"street",17,"#b78060","#4c4a5b","#e2cc9c",13,"#574435",18,"Osserva prima di parlare","fa pause lunghe e guarda il via vai",4,1.06,7.7,.57],
	187: [&"street",15,"#524e76","#77744f","#d5a077",1,"#3e272f",21,"Ironica e poco paziente","fa un giro breve senza perdere tempo",1,1.32,2.8,.27],
	188: [&"street",18,"#4a6970","#4a464e","#ddcb80",12,"#68533d",22,"Entusiasta ma facilmente sorpresa","si ferma a riprendere fiato tra i giri",0,1.48,4.2,.32],
	189: [&"street",18,"#94624d","#3e4a56","#9fd0bc",4,"#644135",22,"Solidale, dà corda a tutti","cammina con calma e si attarda volentieri",3,1.14,6.8,.42],
	390: [&"street",17,"#686b91","#524850","#daa084",9,"#392a30",20,"Estrosa e imprevedibile","alterna un passo deciso a pause che si allungano",4,1.38,5.65,.46],
	192: [&"street",19,"#546e56","#504d44","#d6ae6e",11,"#4a4935",19,"Meccanico paziente e abitudinario","si ferma al termine di ogni giro delle officine",0,1.08,5.45,.44],
	193: [&"street",16,"#4c6574","#765c49","#bba6a2",2,"#624b3a",17,"Schietto e sempre indaffarato","passa spedito tra i cortili",1,1.52,2.5,.19],
	194: [&"street",17,"#935c55","#414754","#e6bd77",8,"#3b2b30",18,"Molto socievole e posato","cammina piano e fa pause lunghe",3,1.02,7.50,.48],
	195: [&"street",15,"#666b58","#61565c","#d49483",6,"#734c36",20,"Creativa e meticolosa","rallenta dove c’è qualcosa da osservare",2,1.13,6.1,.36],
	196: [&"street",19,"#8a6c4a","#475253","#e0b48d",0,"#3b2f29",22,"Riflessivo e poco loquace","aspetta a lungo alla fine del giro",4,.99,8.2,.59],
	397: [&"street",16,"#5c5780","#795d50","#b8bd9b",7,"#493633",17,"Attenta e pronta a dare una mano","fa soste brevi, con passo regolare tra i cortili",2,1.27,3.7,.33],
}

## Distinct visual languages for the rest of the cast. Not every resident in
## one block wears the same uniform: where there is a uniform it follows the job.
const FAMILIES := [
	[&"office", [10,13,11,14,4], [11,14,12,15], ["#344951","#614a55","#64685d","#416064","#756455"]],
	[&"shop", [1,4,9,16,2], [4,14,18,0], ["#80694f","#3e6268","#76505f","#a57e56","#526955"]],
	[&"waterfront", [12,11,5,8,7], [16,22,12,17], ["#a6bb9f","#517984","#b79582","#477570","#7c8dac"]],
	[&"outdoors", [5,9,3,5,2], [17,22,4,18], ["#626c4c","#9c7d52","#537773","#935e43","#747657"]],
	[&"workwear", [6,7,19,6,2], [19,22,2,17], ["#576472","#536753","#926a46","#70605d","#766653"]],
	[&"street", [16,15,17,18,19], [17,18,20,21,22], ["#476a81","#895061","#79714d","#557364","#806e58"]],
]
const LOCALS := [0,1,2,2,3,4,3,0,4,1,4,2,4,0,3,2,4,4,1,4,3,3,5,5,5]

static func default_style(person: Dictionary) -> void:
	var family := int(LOCALS[int(person.ward)])
	var selection: Array=FAMILIES[family]
	var index:=int(person.id)
	var job:=int(person.job)
	var mix:=posmod(index*17+int(person.slot)*13+family*13,5)
	var style: int=selection[1][mix]
	var wearable: int=selection[2][posmod(index+job*7,selection[2].size())]
	if job in [2,14,15,16,18] and family!=0:
		style=[2,6,7,19][posmod(job+index,4)]
		wearable=19 if style in [6,7,19] else 17
	elif job in [10,19]:
		style=18 if family==5 else 3
		wearable=21 if family==5 else 22
	elif job in [11,12] and family==3:
		style=5 if mix>1 else 2
		wearable=17 if mix>1 else 22
	var tone:=Color(selection[3][mix]).lerp(person.fabric,.38)
	person["wardrobe_family"]=selection[0]
	person["wardrobe"]=style
	person["fabric"]=tone
	person["trouser_tone"]=tone.lerp(Color("#303641") if family in [0,4,5] else Color("#b5aa8b"),.64)
	person["accent"]=tone.lightened(.36 if family!=4 else .48)
	person["prop"]=wearable
	person["hair_color"]=(person.hair_color as Color).lerp(tone,.16 if person.hair in [10,11,12,13] else .03)

static func apply(person: Dictionary) -> void:
	var row: Array = PROFILES.get(person.id,[])
	if row.is_empty():
		default_style(person)
		return
	person.merge({
		"district_style":row[0],"wardrobe":row[1],"fabric":Color(row[2]),"trouser_tone":Color(row[3]),
		"accent":Color(row[4]),"hair":row[5],"hair_color":Color(row[6]),"prop":row[7],
		"personality":row[8],"habit":row[9],"temper":row[10],"speed":row[11],
		"routine_pause":row[12],"lag":row[13],
	},true)
