class_name DialogueDatabase
extends RefCounted

const Log_dialogue_database = preload("res://system/game_log.gd")


const DIALOGUES := {

	# ======================================
	# INTRO - NAME EASTER EGG
	# ======================================

	"intro_ari_confirmation": {
		"messages": [
			"\\ac\\T3Ist der Name definiert?\\T0\\C2"
		],
		"choices": [
			{
				"id": "name_confirmation",
				"options": [
					"Ja, los geht's!",
					"Lieber ändern"
				]
			}
		]
	},

	"intro_ari_response": {
		"messages": [
			"\\acAlles klar, ich-/",
			"\\ac.../",
			"\\acWeisst du was, \\T1A R I ?\\T0/",
			"\\acNein. Was machst du, wenn ich \\T5nein\\T0 sage, hm?/%"
		],
		"choices": []
	},

	"intro_ari_shout": {
		"messages": [
			"\\T9\\c#FF2020HM?\\c0\\T0/%"
		],
		"choices": []
	},

	"intro_ari_response_end": {
		"messages": [
			"\\ac.../",
			"\\acOkay./",
			"\\ac.../",
			"\\acAri./",
			"\\acAch, vergiss es./%"
		],
		"choices": []
	},


	"schuhschrank": {
		"messages": [
			"* Das ist ein Schuhschrank./",
			"* Schuhschrank öffnen?\\C2"
		],
		"choices": [
			{
				"id": "schuhschrank_closed",
				"options": [
					"Ja",
					"Nein"
				]
			}
		]
	},
	
	"schuhschrank_open": {
		"messages": [
			"* Das ist ein offener Schuhschrank./",
			"* Schuhschrank schliessen?/",
			"\\C4"
		],
		"choices": [
			{
				"id": "schuhschrank_open",
				"options": [
					"Ja",
					"Nein",
					"Vielleicht",
					"Reinklettern"
				]
			}
		]
	},
	
	"schuhschrank_maybe": {
		"messages": [
			"* Der Schuhschrank.../",
			"\\T3* DER SCHUHSCHRANK...!/",
			"* Der Schuhschrank hat^5 DICH^2 geschlossen./%"
		],
		"choices": [],
		"on_finish": [
			{
				"from": "dialogue:schuhschrank_maybe",
				"to": "game",
				"action": "quit"
			}
		]
	},

	"schuhschrank_enter": {
		"messages": [
			"* Du wolltest in den Schuhschrank hineinklettern.../",
			"\\T5* Aber dort war bereits jemand \\c#FF0000anderes\\c0 drinnen./%"
		],
		"choices": [],
		"on_finish": [
			{
				"from": "dialogue:schuhschrank_enter",
				"to": "object:schuhschrank",
				"action": "close"
			}
		]
	},

	"randomdevmonolith_interact": {
		"messages": [
			"* Das ist kein offener Schuhschrank./",
			"* Aber auch kein geschlossener Schuhschrank./",
			"* Was machen wir jetzt damit?/",
			"\\C4"
		],
		"choices": [
			{
				"id": "randomdevmonolith_interact",
				"options": [
					"Cutscene",
					"Abbrechen",
					"Aufgeben",
					"Schuhschrank"
				]
			}
		]
	},
	
	
	
"dev_shortcut": {
	"messages": [
		"* DEV-SHORTCUT ACTIVATED/",
		"\\C4"
	],
	"choices": [
		{
			"id": "dev_shortcut",
			"options": [
				"room_0",
				"room_1_2_3_4",
				"IV Scene",
				"ZoomTest"
			]
		}
	]
},



	"dev_room_selection": {
		"messages": [
			"* Select room:/",
			"\\C4"
		],
		"choices": [
			{
				"id": "dev_room_selection",
				"options": [
					"1",
					"2",
					"3",
					"4"
				]
			}
		]
	},

	"dev_room_missing": {
		"messages": [
			"* This room does not exist.&And neither do you./%"
		],
		"choices": [],
		"on_finish": [
			{
				"from": "dialogue:dev_room_missing",
				"to": "game",
				"action": "quit"
			}
		]
	},
	
	"dev_subscene_missing": {
		"messages": [
			"* No possible subscene found./%"
		],
		"choices": []
	},

	"dev_subscenes_room_1_0": {
		"messages": [
			"* Select subscene:/",
			"\\C2"
		],
		"choices": [
			{
				"id": "dev_subscenes_room_1_0",
				"options": [
					"1. Hide n Seek",
					"Cancel"
				]
			}
		]
	},
	
	"scene1_rvlin_intro": {
		"messages": [
			"* Revi: Haha, ich hab dich gefunden!/",
			"* Revi: Hab mir überlegt, ob ich ein Auge zudrücke bei dir.../",
			"* Revi: Aber hey, wir sind hier im Kindergarten. Hier spielt man fair!/",
			"* Revi: Du bist übrigens der erste, den ich gefunden habe./",
			"* Revi: Jetzt sind nur noch 5 Verstecker übrig!/",
			"* .../",
			"* Revi: Jetzt, wo du auch gefunden bist, bist du auch Sucher!/",
			"* Revi: Teilen wir uns auf! Ich geh schon mal vor!/%"
		],
		"choices": [],
		"on_finish": [
			{
				"from": "dialogue:scene1_rvlin_intro",
				"to": "stage:hide_and_seek",
				"action": "intro_finished"
			}
		]
	},
	
	"scene1_rvlin_return": {
		"messages": [
			"* Revi: Ari! Ich hab die anderen bereits gefunden!/",
			"* Revi: Kommt zurück zum Treffpunkt beim Eingang oben./%"
		],
		"choices": []
	},
	
	
	"scene1_rvlin_mülltonne_first": {
		"messages": [
			"* Revi: Etwas hat hier vorhin gescheppert!/",
			"* Revi: Ich hab's genau gehört... hmmm.../%"
		],
		"choices": []
	},

	"scene1_rvlin_mülltonne_second": {
		"messages": [
			"* Revi: Etwas hat hier vorhin gescheppert.../%"
		],
		"choices": []
	},

	"scene1_rvlin_gebüsch_first": {
		"messages": [
			"* Revi: Ich glaube, ich habe dort etwas gesehen.../",
			"* Revi: Aber ich trau mich nicht dahin, da könnten Zecken sein./%"
		],
		"choices": []
	},

	"scene1_rvlin_gebüsch_second": {
		"messages": [
			"* Revi: Wenn es ein Vogel war, dann muss er echt riesig gewesen sein./",
			"* Revi: Vielleicht meinte Papa genau deshalb, man solle keine fremden Vögel füttern./%"
		],
		"choices": []
	},

	"scene1_rvlin_shed_0": {
		"messages": [
			"* Revi: Ah, Ari! Auch noch keinen gefunden?/",
			"* Revi: Die anderen sind echt gut versteckt.../",
			"* Revi: Lass uns aufteilen und die anderen einzeln suchen!/%"
		],
		"choices": []
	},

	"scene1_rvlin_shed_1": {
		"messages": [
			"* Revi: Ah, Ari! Schon jemanden gefunden, was?/%"
		],
		"choices": []
	},

	"scene1_rvlin_shed_2": {
		"messages": [
			"* Revi: ARI. WAS MEINST DU, DU WÜRDEST SEHEN, WAS ICH SAGE?/%"
		],
		"choices": []
	},

	"scene1_rvlin_gerätschuppen_second": {
		"messages": [
			"* Revi: Hmm.../%"
		],
		"choices": []
	},

	"scene1_rvlin_garten_first": {
		"messages": [
			"* Revi: Mhhhh... Ich liebe den Geruch von frischen Sonnenblumen./",
			"* Revi: Huh? Du spürst den Geruch auch nicht? Komisch.../",
			"\\C2"
		],
		"choices": [
			{
				"id": "scene1_rvlin_garten_choice",
				"options": [
					"Auch?",
					"Ja, komisch"
				]
			}
		]
	},

	"scene1_rvlin_garten_auch": {
		"messages": [
			"* Revi: Ah, äh... Die anderen meinten alle dasselbe./",
			"* Revi: Vielleicht bin ich besonders, haha./%"
		],
		"choices": []
	},

	"scene1_rvlin_garten_second": {
		"messages": [
			"* Revi: Die eine Sonnenblume da vorne ist die Grösste von allen, wie ein Beschützer./",
			"* Revi: Irgendwann will ich auch so etwas sein./",
			"* Revi: Also nicht der Grösste, aber wenigstens ein Beschützer, haha./%"
		],
		"choices": []
	},

	"scene1_rvlin_baum_first": {
		"messages": [
			"* Revi: Hmmm... Irgendwie stinkt es hier ein wenig, findest du nicht auch?/",
			"\\C2"
		],
		"choices": [
			{
				"id": "scene1_rvlin_baum_choice",
				"options": [
					"Muss es schon",
					"Nö"
				]
			}
		]
	},

	"scene1_rvlin_baum_ja": {
		"messages": [
			"* Ari: Ja, aber ein bisschen stinken muss es schon./",
			"* Revi: Fair./%"
		],
		"choices": []
	},

	"scene1_rvlin_baum_nein": {
		"messages": [
			"* Revi: Interessant... Noch nie hat ein Baum so viel und doch so wenig gestunken.../%"
		],
		"choices": []
	},

	"scene1_rvlin_baum_second": {
		"messages": [
			"* Revi: Hm, verdächtig gross ist er auch... Vielleicht ist da ja jemand./%"
		],
		"choices": []
	},

	"scene1_rvlin_goodbye": {
		"messages": [
			"* Revi: Also, ich geh dann auch mal weitersuchen!/",
			"* Revi: Man sieht sich!/%"
		],
		"choices": []
	},
	
	

	
	"scene1_stage4_rvlin_final": {
		"messages": [
			"* Revi: Das war eine tolle Runde! Danke für deine Hilfe, Ari!/",
			"* Kind: Ich rieche immer noch nach... Mülltonne./",
			"* Kind: Und der Himmel ist blau.^3 Aber hey, im Schuppen war es kaum besser./",
			"* Kind: Und ich...^3 Ich bin immer noch eine Sonnenblume!!!/",
			"* Revi: Das hat Spass gemacht! Noch eine Runde? Wer sucht dieses Mal?/%"
		],
		"speaker_nodes": [
			"Rvlin_seeker",
			"Hider1",
			"Hider3",
			"Hider4",
			"Rvlin_seeker"
		],
		"choices": [],
		"on_finish": [
			{
				"from": "dialogue:scene1_stage4_rvlin_final",
				"to": "stage:hide_and_seek",
				"action": "stage4_rvlin_finished"
			}
		]
	},

	"scene1_stage4_tv_shout": {
		"messages": [
			"* Kind: BRUBS!/%"
		],
		"speaker_nodes": ["TvKid"],
		"choices": [],
		"on_finish": [
			{
				"from": "dialogue:scene1_stage4_tv_shout",
				"to": "stage:hide_and_seek",
				"action": "stage4_tv_shout_finished"
			}
		]
	},

	"scene1_stage4_tv_alarm": {
		"messages": [
			"* Kind: Jungs, JUNGS!/",
			"* Kind: Schnell, schnell! Gleich kommt's im Fernsehen!/%"
		],
		"speaker_nodes": ["TvKid", "TvKid"],
		"choices": [],
		"on_finish": [
			{
				"from": "dialogue:scene1_stage4_tv_alarm",
				"to": "stage:hide_and_seek",
				"action": "stage4_tv_alarm_finished"
			}
		]
	},

	"scene1_building_warning": {
		"messages": [
			"* Kind: Halt, Ari - Stopp!/",
			"* Kind: Wir hatten doch alle abgemacht, dass wir uns dort nicht verstecken!/%"
		],
		"speaker_nodes": [
			"TvKid",
			"TvKid"
		],
		"choices": []
	},


	"scene1_stage4_farewell": {
		"messages": [
			"* Revi: Danke für die Hilfe, Ari./",
			"* Revi: Du bist echt ein guter Freund./",
			"* Revi: Ohne dich hätte es wirklich noch Ewigkeiten gehen können./",
			"/",
			"* Revi: Lass für immer beste Freunde bleiben!/%"
		],
		"speaker_nodes": [
			"Rvlin_seeker",
			"Rvlin_seeker",
			"Rvlin_seeker",
			"",
			"Rvlin_seeker"
		],
		"choices": [],
		"on_finish": [
			{
				"from": "dialogue:scene1_stage4_farewell",
				"to": "stage:hide_and_seek",
				"action": "stage4_farewell_finished"
			}
		]
	},
	
	
	
	"scene1_stage4_good_friend": {
		"messages": [
			"\\T1\\ac* Beste Freunde…?/%"
		],
		"choices": []
	},

	"scene1_rvlin_found": {
		"messages": [
			"* Revi: Oh!/",
			"* Revi: Ich wusste es doch!/",
			"* Revi: Haha, na ja, dein Sieg./",
			"* Revi: Probieren geht über Studieren, wie man es eben so schön sagt!/",
			"* Revi: Aber keine Sorge! I-Ich hol dich noch ein!/%"
		],
		"choices": []
	},
	
	
	"scene1_tv_opening": {
		"messages": [
			"* Kind: D-Da! Da kommt's! Oh mein- Es ist echt!/%"
		],
		"speaker_nodes": ["Hider1"],
		"choices": []
	},

	"scene1_tv_comment": {
		"messages": [
			"* Ari: Revi hatte es doch gesagt!/%"
		],
		"choices": []
	},

	"scene1_tv_silence": {
		"messages": [
			"* Revi: Ich hab's euch doch gesagt!/%"
		],
		"speaker_nodes": ["Rvlin_seeker"],
		"choices": []
	},

	"scene1_tv_advert": {
		"messages": [
			"* TV: Dr. Prime's Ice Tea! Die LIMITIERTE Singularity Edition!/",
			"* Kind: Das sieht so toll aus! Wonach schmeckt es überhaupt?!/",
			"* TV: Jetzt in allen Partnerfilialen! Zugreifen, solange Vorrat reicht!/%"
		],
		"speaker_nodes": [
			"",
			"Hider3",
			""
		],
		"choices": []
	},

	"scene1_tv_reactions": {
		"messages": [
			"* Kind: DR. PRIME, NIMM MEIN GELD!!! GIB MIR DIE FLASCHEEE!!!/",
			"* Kind: Brubs, nehmt das ernst! Ich war in fünf Läden. ALLES ausverkauft./",
			"* Kind: Bei mir auch! Die Kassiererin sagte, es gäbe keine mehr./",
			"* Kind: Viel zu limitiert, Mann! Ich will doch auch mal eine!/",
			"* Kind: Revi! Du hast doch so ein Pack gekauft!/",
			"* Revi: Haha, nein. Es wurde mir direkt vor der Nase weggeschnappt./",
			"* Revi: (Wenn ich mal eine fände, würde ich sie mit dir teilen, Ari.)/%"
		],
		"speaker_nodes": [
			"Hider4",
			"Hider3",
			"Hider4",
			"Hider1",
			"Hider2",
			"Rvlin_seeker",
			"Rvlin_seeker"
		],
		"choices": []
	},

	"scene1_tv_teacher": {
		"messages": [
			"* Erzieherin: Ari, deine Mutter ist da./%"
		],
		"speaker_nodes": ["Teacher"],
		"choices": []
	},

	"scene1_tv_teacher_repeat": {
		"messages": [
			"* Erzieherin: Ari. Deine Mutter./",
			"* Kind: Öööh, haha, sie hat deine Mut-/%"
		],
		"speaker_nodes": ["Teacher", "Hider1"],
		"choices": []
	},

	"scene1_tv_teacher_sigh": {
		"messages": [
			"* Erzieherin: *Sigh*/%"
		],
		"speaker_nodes": ["Teacher"],
		"choices": []
	},

	"scene1_car_intro": {
		"messages": [
			"* Ari wird beim Eingang von seiner Mutter abgeholt./",
			"* Ari: Mama, wo fahren wir eigentlich hin?/",
			"* Mama: Einkaufen. Ich muss das noch schnell machen./",
			"* Ari: Kaufen wir Spielz-...?/",
			"* Mama: Nein, nicht heute. Wir machen das wirklich schnell./",
			"* Mama: Wenn du möchtest, kannst du helfen./%"
		],
		"choices": []
	},

	"scene1_car_refusal": {
		"messages": [
			"* Aus irgendeinem Grund zuckte Mutter kurz zusammen./",
			"* Ihre Hände vergriffen sich am Lenkrad./%"
		],
		"choices": []
	},
	
	
	"scene2_wrong_item": {
		"messages": [
			"* Falsches Item./%"
		],
		"choices": []
	},

	
	"scene2_mother_finished": {
		"messages": [
			"* Mama: Na endlich, ich bin schon längst fertig. Wir gehen zum Ausgang./%",
			"* Mama: Trödel nicht dumm rum und beweg dich!/%"
		],
		"choices": []
	},

	"scene2_mother_refuses": {
		"messages": [
			"* Mama: Nein. Du hast genug zuhause./%"
		],
		"choices": []
	},

	"scene2_its_fine": {
		"messages": [
			"* Ari: Stimmt./",
			"\\T1* Ari: Ist doch egal./%"
		],
		"choices": []
	},

	
	"scene2_preboss_intro": {
		"messages": [
			"* Ari: Mama-!/",
			"* Mama: Nein, nicht vor der Kasse./",
			"* Ari: Da ist der Eistee! Ich brauche ihn, ich brauche ihn!/",
			"* Mama: Ari, wir haben genug Eistee zuhause.../",
			"* Ari: M- Aber- Er ist limitiert! Singularity Edition!/",
			"* Mama: Brauchst du ihn \\T1\\c#FF5050WIRKLICH?\\c0/%"
		],
		"choices": []
	},

	"scene2_preboss_confident": {
		"messages": [
			"* Mama: *Sigh*/",
			"\\T1* Mama: I M M E R  dasselbe mit dir!!!/%"
		],
		"choices": []
	},

	"scene2_preboss_hesitation": {
		"messages": [
			"* Ari: I-Ich brauche ihn doch...!/%"
		],
		"choices": []
	},

	"scene2_preboss_rejected": {
		"messages": [
			"* Mama: Nein, Ari. Du brauchst ihn \\T1\\c#FF5050NICHT.\\c0/%"
		],
		"choices": []
	},

	"scene2_preboss_iv": {
		"messages": [
			"* .../",
			"\\T5* ???: DANN UNTERDRÜCKST DU DEINEN EIGENEN WILLEN./%"
		],
		"iv_voice_pages": [1],
		"choices": []
	},

	"scene2_preboss_silence": {
		"messages": [
			"* Ari: .../%"
		],
		"choices": []
	},

	"scene2_west_warning": {
		"messages": [
			"* Kein Grund, den Laden zu verlassen./%"
		],
		"choices": []
	},

	"scene2_checkout_warning": {
		"messages": [
			"* Ich sollte lieber zur Kasse gehen./%"
		],
		"choices": []
	},

	"scene2_ice_tea_discovery": {
		"messages": [
			"* Moment... Ist das DER Eistee?!/%"
		],
		"choices": []
	},
	
	"scene2_north_warning": {
		"messages": [
			"* (Deine Mutter ruft dir aus der Ferne)/",
			"* Mutter: Ari! Schau, dass du dich nicht verirrst!/",
			"* Geh lieber die Sachen suchen, die ich dir gesagt habe. Dort oben findest du sie \\c#FF5050nicht\\c0./%"
		],
		"choices": []
	},
	

	"scene2_level1_intro": {
		"messages": [
			"* Mutter: Ari, ob du willst oder nicht, du hilfst mir jetzt beim Einkaufen./%"
		],
		"choices": []
	},

	"scene2_level1_intro_agreed": {
		"messages": [
			"* Mutter: Gut, jetzt hast du die Chance, dich als nützliches Kind zu erweisen./%"
		],
		"choices": []
	},

	"scene2_level1_request": {
		"messages": [
			"* Mutter: Mal schauen... Zuerst brauche ich DAS hier./",
			"* Mutter: Schau bei den Regalen mit den blauen und violetten Produkten./",
			"* Mutter: Ich bleibe so lange hier im linken Bereich beim Eingang./%"
		],
		"choices": []
	},

	"scene2_level2_intro": {
		"messages": [
			"* Mutter: Ah, du hast es gefunden. Toll. Gehen wir weiter./%"
		],
		"choices": []
	},

	"scene2_level2_request": {
		"messages": [
			"* Mutter: Jetzt brauche ich noch DAS hier./",
			"* Mutter: Das sollte sich dort befinden, wo die meisten roten Produkte sich befinden./",
			"* Mutter: Derweil werde ich hier in der Nähe bleiben und den Haupteinkauf erledigen./%",
		],
		"choices": []
	},

	"scene2_level3_intro": {
		"messages": [
			"* Mutter: Hat ein bisschen lange gedauert, aber was soll's. Gehen wir weiter./%"
		],
		"choices": []
	},

	"scene2_level3_request": {
		"messages": [
			"* Mutter: Irgendwo hier sollte DAS hier sein./",
			"* Mutter: Geh weiter nach rechts und schau bei den grünen Produkten./",
			"* Mutter: Du findest mich dann hier am Hauptgang./",
			"* Mutter: ..../",
			"* Mutter: Und schau, dass du dieses Mal schneller machst./%"
		],
		"choices": []
	},

	"scene2_level4_intro": {
		"messages": [
			"* Mutter: Ich hatte dir zwar gesagt, du sollst schneller machen, aber was soll's./%",
			"* Mutter: Was erwarte ich auch von dir.../%"
		],
		"choices": []
	},

	"scene2_level4_request": {
		"messages": [
			"* Mutter: Wir sind fast fertig. Ich brauche nur noch DEN hier./",
			"* Mutter: Schau bei den gelben Produkten./",
			"* Mutter: Ich bin so lange hier oben rechts in Richtung Kasse./%"
		],
		"choices": []
	},

	
	"scene3_vacuum_refuse": {
		"messages": [
			"Dort hattest du vorhin schon&gestaubsaugt, Ari./",
			"Mach das Wohnzimmer fertig,&dann bist du.../",
			"Dann bist du ein freier Vogel./%"
		]
	},

	"scene3_vacuum_finished": {
		"messages": [
			"Das reicht, Ari./",
			"Der übrige Staub ist von&blossem Auge nicht einmal&sichtbar./",
			"Du hast gute Arbeit geleistet./",
			"Revi würde dir das bestimmt auch sagen./",
			"Es ist schon viele Jahre her, seit er in die Grossstadt Tigergard gezogen ist.../",
			"Wie es ihm wohl mittlerweile geht?/",
			".../",
			"Gut, dann lass mal zurück auf&dein Zimmer und die&\\T3\\c#00FFFFExperimente\\c0\\T0 fortsetzen./%"
		]
	},

	"scene3_vacuum_finished_refused": {
		"messages": [
			"Das reicht, Ari./",
			"Der übrige Staub ist von&blossem Auge nicht einmal&sichtbar./",
			"Du hast gute Arbeit geleistet./",
			"Revi würde dir das bestimmt auch sagen./",
			"Es ist schon viele Jahre her, seit er in die Grossstadt Tigergard gezogen ist.../",
			"Wie es ihm wohl mittlerweile geht?/",
			".../",
			"So, JETZT können wir endlich&zurück auf dein Zimmer und die&\\T3\\c#00FFFFExperimente\\c0\\T0 fortsetzen./%"
		]
	},
	

	"scene3_calc_first": {
		"messages": [
			"Ah, da ist es, unser&\\T5Lebenswerk.\\T0/",
			"Sieh es dir genauer an, und du&merkst.../",
			"Dass dein Vater mal wieder&ohne dich im Zimmer gewesen&ist./",
			"/",
			"Schau mal beim oberen Brett&nach, ob dein Vater dort auch&was verändert hat./%"
		]
	},

	"scene3_repair_direct": {
		"messages": [
			"Um Tigers willen.../",
			"Dein Vater ist mal wieder in&deinem Zimmer gewesen, als du&in der Schule warst./",
			"E-Er hat deinen ganzen&\\T3\\c#00FFFFSCHALTKREIS\\c0\\T0 beschädigt.../",
			"Lass uns das sofort wieder in&Ordnung bringen!/",
			"\\C2"
		],
		"choices": [
			{
				"id": "scene3_repair_choice",
				"options": [
					"Reparieren",
					"Noch nicht"
				]
			}
		]
	},

	"scene3_repair_after_calc": {
		"messages": [
			"Um Tigers willen.../",
			"Er kann es einfach nicht&lassen./",
			"Wir müssen das unverzüglich&wieder reparieren./",
			"\\C2"
		],
		"choices": [
			{
				"id": "scene3_repair_choice",
				"options": [
					"Reparieren",
					"Noch nicht"
				]
			}
		]
	},

	"scene3_repair_refuse_1": {
		"messages": [
			"N-Noch nicht?! Warum zögern&wir?!/",
			"\\C2"
		],
		"choices": [
			{
				"id": "scene3_repair_choice",
				"options": [
					"Reparieren",
					"Nein, stopp!"
				]
			}
		]
	},

	"scene3_repair_refuse_2": {
		"messages": [
			"Ari./",
			"\\C2"
		],
		"choices": [
			{
				"id": "scene3_repair_choice",
				"options": [
					"Reparieren",
					"Bro, nein"
				]
			}
		]
	},

	"scene3_repair_refuse_3": {
		"messages": [
			"\\T7A R I\\T0/",
			"\\C2"
		],
		"choices": [
			{
				"id": "scene3_repair_choice",
				"options": [
					"Reparieren",
					"WARUM?!"
				]
			}
		]
	},

	"scene3_repair_dismissed": {
		"messages": [
			"Oke, weisst du was?/",
			"Dein Körper, dein Wille,&dein Alles. Mach was du willst,&hmpf./%"
		]
	},

	"scene3_repair_retry_fast": {
		"messages": [
			"\\s0Okay, jetzt hör gut zu, du&kleines Stück Schei-/",
			"\\s1I-Ich meine, okay. Schauen wir&uns den \\T3\\c#00FFFFSCHALTKREIS\\c0\\T0 mal an.../%"
		]
	},

	"scene3_repair_retry_late": {
		"messages": [
			"Okay, reparieren wir es jetzt&oder nicht?/",
			"Ach, wen frag ich überhaupt.../",
			"Komm, schauen wir uns den&\\T3\\c#00FFFFSCHALTKREIS\\c0\\T0 mal an.../%"
		]
	},

	"scene3_calc_refused": {
		"messages": [
			"NEIN!/",
			"Uh-/",
			"S-Sorry, wollte meine Stimme&nicht heben./",
			"Ähm also aber anyways und so:&Schauen wir uns zuerst das&andere Brettlein an./%"
		]
	},

	"scene3_calc_reminder": {
		"messages": [
			"Schauen wir uns zuerst das&Teil oben an, Ari./%"
		]
	},


	# ======================================
	# SCENE 1 - HIDING SPOTS
	# ======================================


	# ---------- GERÄTESCHUPPEN ----------

	"scene1_hideout_shelter": {
		"messages": [
			"* Ein Geräteschuppen./",
			"* Irgendetwas darin hat gerade geniest./",
			"\\C2"
		],
		"choices": [
			{
				"id": "scene1_hideout_confirm",
				"options": [
					"Öffnen",
					"Abbrechen"
				]
			}
		]
	},

	"scene1_hideout_shelter_found": {
		"messages": [
			"* Du hast den Schuppen geöffnet.../",
			"* Und einen Verstecker gefunden!/%"
		]
	},

	"scene1_hideout_shelter_hider": {
		"messages": [
			"* Hatschi!/",
			"* Ich glaube, ich bin allergisch gegen Gartengeräte./",
			"* Oder gegen Staub./",
			"* Egal. Lass uns gehen./%"
		],
		"speaker_nodes": [
			"Hider3",
			"Hider3",
			"Hider3",
			"Hider3"
		]
	},


	# ---------- SONNENBLUMEN ----------

	"scene1_hideout_sunflower_hider": {
		"messages": [
			"* Psst!/",
			"* Ich bin eine Sonnenblume./",
			"* .../",
			"* Funktioniert nicht, oder?/",
			"* Na gut. Du hast mich gefunden./%"
		],
		"speaker_nodes": [
			"Hider4",
			"Hider4",
			"Hider4",
			"Hider4",
			"Hider4"
		]
	},


	# ---------- HOHE BÜSCHE ----------

	"scene1_hideout_bush_hider": {
		"messages": [
			"* AU!/",
			"* Oh, Ari. Ich dachte, du wärst ein Tier./",
			"* Ich hab mindestens sieben Blätter im Mund./",
			"* Acht./",
			"* Lass uns gehen./%"
		],
		"speaker_nodes": [
			"Hider2",
			"Hider2",
			"Hider2",
			"Hider2",
			"Hider2"
		]
	},



	# ---------- BAUM ----------

	"scene1_hideout_tree": {
		"messages": [
			"* Ein verdächtig grosser Baum./",
			"* Er war schon immer hier, aber er ist verdächtig gross./",
			"\\C2"
		],
		"choices": [
			{
				"id": "scene1_hideout_confirm",
				"options": [
					"Baum prüfen",
					"Abbrechen"
				]
			}
		]
	},

	"scene1_hideout_tree_found": {
		"messages": [
			"* Du hast den Baum geprüft.../",
			"* Und einen Verstecker gefunden!/%"
		]
	},

	"scene1_hideout_tree_hider": {
		"messages": [
			"* Rev-^4\\A1",
			"* Oh./",
			"* Ari! D-Du hast mich gefunden!/",
			"* Ich komme mit dir, Brub./%"
		],
		"speaker_nodes": [
			"Hider5",
			"Hider5",
			"Hider5",
			"Hider5"
		]
	},


	# ---------- MÜLLTONNE ----------

	"scene1_hideout_bin": {
		"messages": [
			"* Eine sehr überdimensionierte Mülltonne./",
			"* Sie scheint Asthma zu haben. Und schlechten Mundgeruch./",
			"* Können Mülltonnen Asthma haben?/",
			"\\C2"
		],
		"choices": [
			{
				"id": "scene1_hideout_confirm",
				"options": [
					"Tonne prüfen",
					"Lieber nicht."
				]
			}
		]
	},

	"scene1_hideout_bin_found": {
		"messages": [
			"* Du hast die Mülltonne geprüft.../",
			"* Und einen Verstecker gefunden!/%"
		]
	},

	"scene1_hideout_bin_hider": {
		"messages": [
			"* BAH!/",
			"* Oh Gott, endlich bin ich frei vom Gestank!/",
			"* Oh und hallo Ari. Du wurdest als erster gefunden?/",
			"* Haha, oke, ich komme mit./%"
		],
		"speaker_nodes": [
			"Hider1",
			"Hider1",
			"Hider1",
			"Hider1"
		]
	},


	# ---------- HÜTTE ----------

	"scene1_hideout_hut": {
		"messages": [
			"* Das ist die Hütte, in der dich Revi gefunden hat./",
			"* Da müsste sonst eigentlich niemand anderes drin sein.../",
			"\\C2"
		],
		"choices": [
			{
				"id": "scene1_hideout_confirm",
				"options": [
					"Hütte prüfen.",
					"Abbrechen"
				]
			}
		]
	},

	"scene1_hideout_hut_empty": {
		"messages": [
			"* Du hast die Hütte überprüft.../",
			"* Und nichts gefunden!/",
			"* {found}\\L/5 Verstecker gefunden/%"
		]
	},


	# ---------- OTHER HIDING SPOTS ----------

	"scene1_hideout_generic": {
		"messages": [
			"* Ein mögliches Versteck./",
			"\\C2"
		],
		"choices": [
			{
				"id": "scene1_hideout_confirm",
				"options": [
					"Versteck prüfen",
					"Abbrechen"
				]
			}
		]
	},

	"scene1_hideout_generic_found": {
		"messages": [
			"* Du hast das Versteck geprüft.../",
			"* Und einen Verstecker gefunden!/%"
		]
	},


	# ---------- PROGRESS ----------
	
	"scene1_hideout_empty": {
		"messages": [
			"* Du hast nichts gefunden!/%"
		]
	},


	"scene1_hideout_progress": {
		"messages": [
			"* {found}\\L/5 Verstecker gefunden/%"
		]
	},


	# ---------- SCENE 3 DOORS ----------

	"scene3_door_iv_refuse": {
		"messages": [
			"Wieso willst du dein Zimmer verlassen?!/",
			"Deine Schaltkreise reparieren sich nicht von alleine, Ari!/%"
		]
	},

	"scene3_door_closed": {
		"messages": [
			"* Es ist sicherer, wenn die Türe zu ist./%"
		]
	},

	"scene3_door_returned": {
		"messages": [
			"* Es ist sicherer, wenn die Tür zu bleibt./%"
		]
	},

	"scene3_door_mother": {
		"messages": [
			"* Mamas Zimmer./%"
		]
	},

	"scene3_door_father": {
		"messages": [
			"* Papas Zimmer./%"
		]
	},

	"scene3_parent_rooms_thought": {
		"messages": [
			"Wieso haben meine Eltern überhaupt getrennte Schlafzimmer?/",
			"Revi meinte einst, dass Eltern normalerweise ein gemeinsames Schlafzimmer haben.../%"
		]
	},

	"scene3_door_outside": {
		"messages": [
			"* Türe nach draussen./%"
		]
	},

	"scene3_door_outside_iv": {
		"messages": [
			"Türe nach Freiheit, Ari./%"
		]
	},

	"scene3_vacuum_second_refuse": {
		"messages": [
			"WAS MACHST DU?!/",
			"STAUB DEN SAUG WEG, BEVOR DEIN VATER NOCH MEHR AUSRASTET!/",
			"SCHNELL!/%"
		]
	},


	"nothing": {
		"messages": [
			"* There is no message./",
			"* There was never any message./%"
		],
		"choices": []
	}

}

# ==========================================
# PAUSE MENU TEXTS
# ==========================================

const PAUSE_QUIT_WARNING := (
	"Wenn du das Spiel verlässt, wird dein "
	+ "Fortschritt NICHT gespeichert."
)

const PAUSE_QUIT_WHY: Array[String] = [
	"Der Effekt der Demo kann nicht vervollständigt werden, wenn sie nicht in einem Zug gespielt wird.",
	"Zug im Sinne von ununterbrochen durchspielen.",
	"Wenn diese Demo in einem FAHRENDEN Zug gespielt wird, dann...",
	"Dann...",
	"...",
	"Ähm..."
]

static func uses_iv_voice(
	dialogue_id: String,
	message_index: int
) -> bool:
	if not DIALOGUES.has(dialogue_id):
		return false

	var entry: Dictionary = DIALOGUES[dialogue_id]

	var pages: Array = entry.get(
		"iv_voice_pages",
		[]
	)

	return message_index in pages

static func get_dialogue(dialogue_id: String) -> Array[String]:
	if not DIALOGUES.has(dialogue_id):
		Log_dialogue_database.warning([
			"[DialogueDatabase] Unknown dialogue ID: %s"
			% dialogue_id
		])
		return []

	var result: Array[String] = []
	var entry: Dictionary = DIALOGUES[dialogue_id]

	for message in entry["messages"]:
		result.append(String(message))

	return result


static func get_choices(dialogue_id: String) -> Array:
	if not DIALOGUES.has(dialogue_id):
		return []

	var entry: Dictionary = DIALOGUES[dialogue_id]

	if not entry.has("choices"):
		return []

	var choices: Array = entry["choices"]

	return choices.duplicate(true)
	

static func get_choice_id(
	dialogue_id: String,
	choice_set_index: int
) -> String:
	if not DIALOGUES.has(dialogue_id):
		Log_dialogue_database.warning([
			"[DialogueDatabase] Unknown dialogue ID: %s"
			% dialogue_id
		])
		return ""

	var dialogue_data: Dictionary = DIALOGUES[
		dialogue_id
	]

	var choices: Array = dialogue_data.get(
		"choices",
		[]
	)

	if (
		choice_set_index < 0
		or choice_set_index >= choices.size()
	):
		Log_dialogue_database.warning([
			"[DialogueDatabase] Invalid choice set %d for dialogue '%s'."
			% [
				choice_set_index,
				dialogue_id
			]
		])
		return ""

	var choice_data: Dictionary = choices[
		choice_set_index
	]

	return String(
		choice_data.get("id", "")
	)

static func get_finish_packets(
	dialogue_id: String
) -> Array:
	if not DIALOGUES.has(dialogue_id):
		return []

	var dialogue_data: Dictionary = DIALOGUES[
		dialogue_id
	]

	var packets: Array = dialogue_data.get(
		"on_finish",
		[]
	)

	return packets.duplicate(true)
	

static func get_speaker_node(
	dialogue_id: String,
	message_index: int
) -> String:
	if not DIALOGUES.has(dialogue_id):
		return ""

	var entry: Dictionary = DIALOGUES[dialogue_id]
	var speakers: Array = entry.get("speaker_nodes", [])

	if message_index < 0 or message_index >= speakers.size():
		return ""

	return String(speakers[message_index])
