extends Node
# Autoload this as "StoryData" (Project Settings > Autoload).

signal case_unlocked(case_id: String)
signal case_completed(case_id: String)
signal evidence_found(case_id: String, item_id: String)
signal puzzle_solved(case_id: String)
signal testimony_given(witness_id: String, testimony: Testimony)
signal witness_exhausted(witness_id: String)
signal conversation_drawn(witness_id: String, lines: Array[DialogueLine])

const INTRO_ID := "intro"
const TRUE_TESTIMONY_CAP := 4

# Maps each witness to the specific case/bulletin stage their testimony unlocks
const WITNESS_CASE_MAP := {
	"teacher": "case1",
	"classmate2_bully": "case1",
	"classmate1_friend": "case2",
	"mother": "case2",
	"marites": "case3",
	"basurero": "case3",
	"classmate3": "case4",
	"father": "case4",
}

# Witness-specific Monkeytype manuscripts loaded when that witness unlocks their case
const WITNESS_MANUSCRIPTS := {
	"teacher": "Maya's former teacher remembers a noticeable change during her final months at school. Her grades declined, and her absences became increasingly frequent. Several reports were filed, but nothing came of them. Her mother once visited to excuse the absences, citing family matters. The teacher still regrets not looking further into it.",
	"classmate2_bully": "A former bully recalls hearing rumors about Maya meeting an older man. Some students referred to him as her 'sugar daddy.' The witness also remembers seeing a black SUV near the school gate, though they cannot confirm whether Maya was inside. Most of what circulated back then was dismissed as school gossip.",
	"classmate1_friend": "Maya's closest friend remembers her sudden change in lifestyle. She began carrying a new phone, wearing expensive shoes, and receiving gifts she couldn't explain. Whenever asked where they came from, Maya would laugh and tell her friend not to make a fuss. Even someone so close to her knew surprisingly little about what was happening.",
	"mother": "Maya's mother becomes uncomfortable when I ask about the months before her disappearance. She eventually admits that Maya had been meeting an older acquaintance named Mang Rudy. She claims he helped the family with errands and occasionally took Maya places. She insists it was nothing unusual, calling it a family arrangement. Her hesitation suggests there's more to the story.",
	"marites": "She remembers a dark, tinted car idling near the alley, sometimes well past midnight. She also recalls seeing Maya's mother speaking with an unfamiliar man outside their home, exchanging an envelope that appeared to contain money. She dismissed it as a personal matter at the time. Ten years later, she wonders if it meant something more.",
	"basurero": "The garbage collector remembers finding unusual items in the Reyes household's rubbish around the time Maya disappeared. Among the discarded items were a hotel keycard and used contraceptive packaging. He never reported them, thinking it was none of his business. These details alone prove nothing, but they may be worth investigating.",
	"classmate3": "A former classmate walks the route by heart, away from the north bus stop, toward the old commercial motels downtown. The same red sedan. An older man waiting at the curb, and Maya stepping out clutching a cash-stuffed envelope, completely numb. She wasn't running away; she was being delivered.",
	"father": "Maya's father claims he was rarely home during the months before her disappearance. He eventually admits that Maya sometimes slipped out through the back entrance near the kitchen. He also remembers that money became less of a problem after she started meeting someone introduced through her mother. He never questioned it. I find that difficult to understand.",
}

class DialogueLine:
	var speaker: String = ""
	var text: String = ""

class Testimony:
	var text: String = ""
	var is_true: bool = false

class WitnessData:
	var id: String
	var display_name: String = ""
	var testimonies: Array[Testimony] = []
	var conversations: Array = []
	var chosen_conversation: Array[DialogueLine] = []
	var knocked: bool = false
	var given: Testimony = null

class CaseData:
	var id: String
	var manuscript_text: String = ""
	var unlocked: bool = false
	var unlocked_by_witness: String = ""

	# --- hidden object puzzle (bulletin board stage) ---
	var evidence_items: Array[String] = []
	var found_items: Array[String] = []
	var puzzle_solved: bool = false

	# --- typing game (Monkeytype) ---
	var solved: bool = false
	var progress_word_index: int = 0
	var progress_typed_text: String = ""
	var progress_total_typed: int = 0
	var progress_correct_chars: int = 0
	var progress_word_states: Array[bool] = []

var cases: Dictionary = {}
var witnesses: Dictionary = {}
var witness_order: Array[String] = []
var order: Array[String] = [INTRO_ID, "case1", "case2", "case3", "case4"]
var interview_cases: Array[String] = ["case1", "case2", "case3", "case4"]
var unlocked_order: Array[String] = []
var accepted_witnesses: Array[String] = []
var true_accepted_count: int = 0
var last_knocked_witness_id: String = ""

func _ready() -> void:
	randomize()
	new_game()

func new_game() -> void:
	accepted_witnesses.clear()
	cases.clear()
	witnesses.clear()
	unlocked_order.clear()
	true_accepted_count = 0
	last_knocked_witness_id = ""
	order = [INTRO_ID, "case1", "case2", "case3", "case4"]

	_build_case(INTRO_ID, [],
		"I asked around for a case I could take on, but most of the older investigators didn't seem particularly interested in giving me one. Eventually, someone pointed me toward an old file that had been sitting in the archives for years. A young girl went missing ten years ago. The department spent years following leads, interviewing witnesses, and searching for answers, but nothing ever came of it. From what I've gathered, nobody is particularly keen on reopening it. Let's see if I can get somewhere with it."
	)
	cases[INTRO_ID].unlocked = true

	_build_case("case1",
		["attendance_record", "visitor_log_note", "hallway_graffiti"],
		WITNESS_MANUSCRIPTS["teacher"]
	)
	_build_case("case2",
		["hidden_phone", "business_card", "cash_envelope"],
		WITNESS_MANUSCRIPTS["mother"]
	)
	_build_case("case3",
		["tire_tracks", "hotel_keycard", "torn_envelope"],
		WITNESS_MANUSCRIPTS["marites"]
	)
	_build_case("case4",
		["worn_footpath", "parked_car_photo", "witness_sketch"],
		WITNESS_MANUSCRIPTS["classmate3"]
	)

	_build_witness("mother", "Mother", [
		_t("She's been... stressed, that's all. Teenagers get moody, you know? I don't think it's anything serious.", false),
		_t("Maybe she really did run off with a boy. Mga bata talaga, sila-sila lang, they don't tell us anything anymore.", false),
		_t("She's been going out a lot lately -- with, uh, a friend of mine. Mang Rudy; he helps us with... errands. He checks up on her sometimes. It's fine, it's -- it's a family arrangement, that's all.", true),
	])
	
	_build_witness("father", "Father", [
		_t("I don't know anything, ha. I'm always at work -- or, wherever. Ask her mother, she's the one who knows the schedule.", false),
		_t("Maybe she just wanted attention. Girls her age, they want drama, that's it.", false),
		_t("Money's been... okay, lately. Since she started going out with her mother's -- her mother's contact. I don't ask questions, why should I? It's not my business what they do.", true),
	])

	_build_witness("marites", "Marites / Neighbor", [
		_t("Naku, I saw her getting picked up -- late, past nine. Not a jeep, not a tricycle -- a private car, tinted pa. I thought, bakit ganoon kagabi? But I didn't say anything, hindi naman akin ang anak.", true),
		_t("I saw her mother outside, talking to a man I didn't recognize; may binigay siyang envelope, parang pera. I thought maybe utang lang. Pero, ewan ko, tumagal sila doon.", true),
		_t("I heard from someone -- I forgot who -- na may boyfriend siya sa ibang school. Baka doon siya tumakas, ano?", false),
	])

	_build_witness("basurero", "Basurero", [
		_t("May nakita ako minsan -- parang sulat, torn na, sabi 'I'm leaving.' Pero baka hindi naman kanya 'yon, ha, marami namang basura dito.", false),
		_t("Nakita ko siyang naglalabas ng maraming damit sa bag, parang malinis pa. Baka... nag-lipat sila ng bahay?", false),
		_t("Sa tapat ng bahay nila, sa basurahan -- may nakita akong... hotel keycard, at saka gamit na, ano, protection. Hindi ko na sinabi kanino, nakakahiya kausapin sila, e.", true),
	])

	_build_witness("classmate1_friend", "Classmate 1 (The Friend)", [
		_t("She seemed happy, actually?? Said may boyfriend siya from another school. Sabi niya, 'ipapakilala ko sa'yo balang araw.' Wala akong nakita, pero ganoon sabi niya.", false),
		_t("Baka na-stress lang siya kay sir -- parang mahigpit kasi si teacher tungkol sa grades niya. Baka doon galing lahat 'to.", false),
		_t("She had a new phone, expensive pa; and shoes, gifts -- hindi niya sinasabi galing kanino. Tinanong ko minsan, natawa lang siya, sabi 'wag ka na maingay.' Hindi ko na po tinuloy magtanong.", true),
	])

	_build_witness("classmate2_bully", "Classmate 2 (The Bully)", [
		_t("Ano, bakit ako tinatanong? Fine -- may nadinig lang ako, sa gate, may mga nag-uusap na may 'sugar daddy' daw siya. Hindi ko naman siniraan, totoo lang sinasabi ko.", true),
		_t("Isang beses, nakita ko yung nanay niya, naghihintay sa labas ng gate, may kasamang lalaki sa kotse. Hindi ko sinabi kanino ha, wala lang akong pakialam noon.", true),
		_t("Siya po talaga yung nangbu-bully sa akin, hindi ako. Kaya ayoko na siyang pag-usapan, please.", false),
	])

	_build_witness("classmate3", "Classmate 3", [
		_t("Kadalasan, hindi siya diretso umuuwi -- naglalakad siya papunta sa kabilang barangay, malayo sa bahay nila. May mga apartment doon, luma; hindi ko alam kung bakit doon siya pumupunta.", true),
		_t("Ilang beses ko na siyang nakita, sumasakay sa kotse ng isang matandang lalaki -- hindi ko kilala. Tuwing Huwebes yata 'yon, hindi ako sigurado.", true),
		_t("Baka may tinuturuan lang siya, ganoon -- tutor, malamang. Marami namang nagpapaturo ngayon.", false),
	])

	_build_witness("teacher", "Teacher", [
		_t("Her grades have been slipping, and her attendance too -- absences, unexcused, ilang beses na. I flagged it, pero walang gumalaw.", true),
		_t("Her mother came by once, nag-eexcuse sa absences -- 'family matters' lang, walang detalye. Kinabahan siya nung tinanong ko pa, parang ayaw niyang lumiko sa topic.", true),
		_t("She mentioned once, offhand, na gusto niyang 'mawala na lang.' Baka runaway talaga ang nangyari, hindi ko masyadong pinansin noon, sa totoo lang.", false),
	])

	_build_all_conversations()

	witness_order.assign(witnesses.keys())
	witness_order.shuffle()

func _t(text: String, is_true: bool) -> Testimony:
	var t := Testimony.new()
	t.text = text
	t.is_true = is_true
	return t

func _build_case(id: String, evidence_items: Array[String], manuscript_text: String) -> void:
	var c := CaseData.new()
	c.id = id
	c.evidence_items = evidence_items
	c.manuscript_text = manuscript_text
	c.puzzle_solved = evidence_items.is_empty()
	cases[id] = c

func _build_witness(id: String, display_name: String, testimonies: Array[Testimony]) -> void:
	var w := WitnessData.new()
	w.id = id
	w.display_name = display_name
	w.testimonies = testimonies
	witnesses[id] = w

## --- CONVERSATION HOOK ------------------------------------------------------
func _line(speaker: String, text: String) -> DialogueLine:
	var d := DialogueLine.new()
	d.speaker = speaker
	d.text = text
	return d

func _add_conversation(witness_id: String, lines: Array[DialogueLine]) -> void:
	if not witnesses.has(witness_id):
		return
	witnesses[witness_id].conversations.append(lines)

func _build_all_conversations() -> void:
	# --- MOTHER ---
	_add_conversation("mother", [
		_line("player", "Mrs. Reyes? Thank you for coming. Please, have a seat. I know this case has been brought up before, but I'd like to understand what things were like at home before Maya disappeared."),
		_line("witness", "Private investigator? Sino nag-hire sa'yo? Hindi naman kami nagbayad ng detective. May blotter na sa presinto."),
		_line("player", "I'm with the department, ma'am. I've been assigned to review Maya's old case. I understand you've answered these questions before, but I'd appreciate hearing your account again.")
	])
	_add_conversation("mother", [
		_line("player", "Good evening, Mrs. Reyes. I appreciate you coming out in this weather. I've been reviewing Maya's case, and there are still some things I'd like to clarify."),
		_line("witness", "Wala naman akong tinatago. Pagod na pagod na ako kakahanap noon, tapos kung anu-ano pang tsismis ang naririnig ko."),
		_line("player", "I understand, ma'am. I'm not here to entertain rumors. I just want to establish what happened during the months before she went missing.")
	])
	_add_conversation("mother", [
		_line("player", "Mrs. Reyes, please come in. I've been assigned to revisit Maya's disappearance. I know it's been a long time, but I was hoping you could help me fill in some gaps."),
		_line("witness", "Bakit mga kapitbahay ang pinapakinggan mo? Anak ko si Maya. Mas kilala ko siya kaysa kanino man."),
		_line("player", "And that's why I wanted to speak with you directly. The neighbors have their recollections, but I'd like to hear what you remember yourself.")
	])
	# --- FATHER ---
	_add_conversation("father", [
		_line("player", "Good evening, Mr. Reyes. Come in and take a seat. I understand you've just finished work, so I'll try not to keep you long. I'm reviewing Maya's old case."),
		_line("witness", "Gabi na ah. Kakauwi ko lang galing trabaho. Wala akong gana sa mga imbestiga-imbestiga na 'yan."),
		_line("player", "I understand, sir. I wouldn't ask if it weren't important. Even something you remember from those last few months could help.")
	])
	_add_conversation("father", [
		_line("player", "Mr. Reyes, thanks for coming. I've been looking through the original investigation records, and I wanted to hear directly from the family about Maya's routine."),
		_line("witness", "Sino nagsabi niyan? Mga chismoso sa eskinita namin, walang magawa kundi manilip ng buhay ng may buhay."),
		_line("player", "I've spoken with a few people, but I'm not here to take their word as fact. I'd rather hear your side of things.")
	])
	_add_conversation("father", [
		_line("player", "Good evening, sir. Please, have a seat. I know it's been ten years, but I'm trying to put together a clearer account of what happened to Maya."),
		_line("witness", "Huwag mo na kaming idamay sa gulo. Dalaga na 'yon, may sarili nang isip."),
		_line("player", "She was only sixteen when she disappeared, sir. Whatever you remember from that time is worth hearing.")
	])
	# --- MARITES / NEIGHBOR ---
	_add_conversation("marites", [
		_line("player", "Watch your step, Ate. The floor's a little wet. You're the neighbor, right? You lived beside the Reyes family when Maya disappeared?"),
		_line("witness", "Oo! Magkatabi lang bintana namin. Naku, buti naman at may nagbalik sa kaso niya."),
		_line("player", "I'm going through the old investigation again. I'd like to hear what you remember about the neighborhood back then.")
	])
	_add_conversation("marites", [
		_line("player", "Good evening, Ate. Please, make yourself comfortable. A few people mentioned that you knew the Reyes family quite well."),
		_line("witness", "Hindi naman sa pakialamera ako ha, pero sa kitid ng eskinita namin, kahit kaluskos sa gabi rinig ko."),
		_line("player", "That's actually why I'd like to speak with you. Sometimes the people living nearby notice things that never make it into official reports.")
	])
	_add_conversation("marites", [
		_line("player", "Come in out of the rain, Ate. I'm reviewing Maya Reyes's disappearance, and I was hoping you could help me understand what was happening around the neighborhood."),
		_line("witness", "Basta huwag mo akong idamay sa gulo ha! Pader lang ang pagitan namin ng mag-asawa."),
		_line("player", "I understand. I won't put words in your mouth or twist what you tell me. I just need an honest account of what you remember.")
	])
	# --- BASURERO ---
	_add_conversation("basurero", [
		_line("player", "Come on in, Kuya. Don't worry about your boots; the floor's already damp from the rain. You handled the collection route along the District 4 alley, right?"),
		_line("witness", "Opo, Boss. Pero taga-hakot lang po ako ng basura doon. Baka wala naman akong alam sa pagkawala nung bata."),
		_line("player", "That's all right. I'm not expecting you to know everything. I'm just speaking with people who might have noticed something around the neighborhood.")
	])
	_add_conversation("basurero", [
		_line("player", "Thanks for coming, Kuya. Please, take a seat. I'm reviewing a missing-person case from ten years ago, and your collection route used to pass by the Reyes household."),
		_line("witness", "Sa trabaho namin, Boss, marami kang nakikita pero tahimik ka na lang. Ayoko pong madamay sa away-kapitbahay."),
		_line("player", "I understand. I'm not asking you to get involved in anyone's disputes. Just tell me if anything unusual caught your attention back then.")
	])
	_add_conversation("basurero", [
		_line("player", "Good evening, Kuya. Come in out of the weather. I'm trying to reconstruct Maya Reyes's routine before she went missing. I thought you might remember something from your rounds."),
		_line("witness", "Ah, yung dalagita sa dulo ng eskinita? Matagal ko na ring napapansin na kakaiba kilos sa bahay nila."),
		_line("player", "You remember the household? That's helpful. What exactly seemed unusual to you?")
	])
	# --- CLASSMATE 1 (THE FRIEND) ---
	_add_conversation("classmate1_friend", [
		_line("player", "Hey, come on in. You must be Maya's former classmate. Don't worry, you're not in trouble. I just want to learn a little more about the girl you knew."),
		_line("witness", "Opo... magkaibigan po kami sa school, pero hindi ko po talaga alam kung nasaan siya ngayon."),
		_line("player", "I understand. It's been a long time, but perhaps you remember how she was acting during her last few months at school?")
	])
	_add_conversation("classmate1_friend", [
		_line("player", "Thanks for coming all this way. I know talking about an old friend isn't easy. You and Maya were pretty close, weren't you?"),
		_line("witness", "Natatakot po kasi ako baka magalit si Tita, yung mama niya, pag nalaman niyang nakikipag-usap ako sa inyo."),
		_line("player", "I can't promise how other people will react, but I'm not here to blame you for anything. Just tell me what you remember, honestly.")
	])
	_add_conversation("classmate1_friend", [
		_line("player", "Have a seat. I've been going through Maya's old school records, and I'd like to hear from someone who actually knew her outside the classroom."),
		_line("witness", "Sabi ng iba naglayas daw siya, pero... hindi naman siya ganoon dati eh."),
		_line("player", "That's an important distinction. What makes you think she wouldn't have left on her own?")
	])
	# --- CLASSMATE 2 (THE BULLY) ---
	_add_conversation("classmate2_bully", [
		_line("player", "Hey, come in and take a seat. I know this probably isn't how you planned to spend your evening, but I appreciate you showing up."),
		_line("witness", "Tss. Bakit ako tinatanong mo? Hindi naman kami close ni Maya. Wala akong pake kung saan siya nagpunta."),
		_line("player", "You don't have to be close to someone to notice things around school. I'm just interested in what you remember.")
	])
	_add_conversation("classmate2_bully", [
		_line("player", "Come in out of the rain. I'm reviewing Maya Reyes's disappearance, and your name came up while I was looking through the old school accounts."),
		_line("witness", "Kung iniisip mong may kinalaman ako sa pagkawala niya, nagkakamali ka."),
		_line("player", "I'm not accusing you of anything. I just want to know what you saw around campus back then.")
	])
	_add_conversation("classmate2_bully", [
		_line("player", "Have a seat. I've spoken with a few of Maya's former classmates, but I'd like to hear from everyone who might remember something."),
		_line("witness", "Eh totoo namang maraming kalokohan 'yon pagkatapos ng klase. Nagbabait-baitan lang."),
		_line("player", "All right. You clearly have your own opinion of her. But I'm more interested in what you actually witnessed.")
	])
	# --- CLASSMATE 3 ---
	_add_conversation("classmate3", [
		_line("player", "Good evening. Thanks for coming up to the office in this weather. I understand you and Maya sometimes walked out of school together?"),
		_line("witness", "Ah, sabay po kami minsan lumalabas ng gate, pero naghihiwalay din kami pagdating sa sakayan."),
		_line("player", "I see. Do you remember which direction she usually went after you parted ways?")
	])
	_add_conversation("classmate3", [
		_line("player", "Come in and make yourself comfortable. I'm reviewing Maya's old case, and I heard you might remember her usual route home."),
		_line("witness", "Hindi ko po alam kung makakatulong 'to, pero ilang beses ko siyang nakita pagkatapos ng klase."),
		_line("player", "Even a small detail could help. Just tell me what you remember, and we'll work from there.")
	])
	_add_conversation("classmate3", [
		_line("player", "Have a seat out of the rain. I'm putting together a timeline of Maya's last few months at school. You used to see her around dismissal time, right?"),
		_line("witness", "Opo. Tahimik lang siya nitong mga nakaraang buwan, parang laging nagmamadaling umalis pag-bell."),
		_line("player", "Did you ever notice where she was heading? Or whether someone was waiting for her?")
	])
	# --- TEACHER ---
	_add_conversation("teacher", [
		_line("player", "Good evening, sir. Please, have a seat. Thank you for making time to speak with me about Maya Reyes. I understand you were one of her teachers."),
		_line("witness", "Matagal na akong nag-aalala kay Maya. Sa wakas may nagbabalik sa kaso niya."),
		_line("player", "I've been assigned to review the old investigation. You knew her as a student, so I'd like to hear what you noticed before she disappeared.")
	])
	_add_conversation("teacher", [
		_line("player", "Come in out of the rain, sir. I've been reviewing Maya's school records, and I noticed several changes in her attendance during her final months."),
		_line("witness", "Sa totoo lang, matino siyang estudyante dati. Bigla na lang nagbago nitong huling dalawang buwan."),
		_line("player", "I noticed that in the records as well. Could you tell me what changed, and whether you ever managed to reach her family?")
	])
	_add_conversation("teacher", [
		_line("player", "Thank you for coming, sir. I know it's been a decade, but I'm hoping your old class records and recollections might help fill in some gaps."),
		_line("witness", "Basta makatulong sa pag-unawa kung ano ang nangyari kay Maya, sasabihin ko lahat ng naaalala ko."),
		_line("player", "I appreciate that, sir. Let's start with the last few months you had her in class.")
	])

func draw_conversation_for_witness(witness_id: String) -> Array[DialogueLine]:
	if not witnesses.has(witness_id):
		push_warning("draw_conversation_for_witness: no witness '%s'." % witness_id)
		return []
	var w: WitnessData = witnesses[witness_id]
	if not w.chosen_conversation.is_empty():
		return w.chosen_conversation
	if w.conversations.is_empty():
		return []
	var picked: Array = w.conversations[randi() % w.conversations.size()]
	var chosen: Array[DialogueLine] = []
	chosen.assign(picked)
	w.chosen_conversation = chosen
	conversation_drawn.emit(witness_id, chosen)
	return chosen
# ---------------------------------------------------------------------------

## --- DOOR/NPC HOOK ---------------------------------------------------------
func get_witness_order() -> Array[String]:
	return witness_order.duplicate()

func get_witness_display_name(witness_id: String) -> String:
	if not witnesses.has(witness_id):
		return ""
	return witnesses[witness_id].display_name

func has_been_knocked(witness_id: String) -> bool:
	return witnesses.has(witness_id) and witnesses[witness_id].knocked

func get_unknocked_count() -> int:
	var n := 0
	for w in witnesses.values():
		if not w.knocked:
			n += 1
	return n

func release_witness(witness_id: String) -> void:
	if witnesses.has(witness_id):
		witnesses[witness_id].knocked = false
		witnesses[witness_id].given = null

func draw_testimony_for_witness(witness_id: String) -> Testimony:
	if not witnesses.has(witness_id):
		push_warning("draw_testimony_for_witness: no witness '%s'." % witness_id)
		return null
	var w: WitnessData = witnesses[witness_id]
	last_knocked_witness_id = witness_id
	if w.knocked:
		return w.given

	var pool: Array[Testimony] = w.testimonies
	var candidates: Array[Testimony] = pool

	var needed := TRUE_TESTIMONY_CAP - true_accepted_count
	var must_be_true := needed > 0 and get_unknocked_count() <= needed

	if true_accepted_count >= TRUE_TESTIMONY_CAP or must_be_true:
		var filtered: Array[Testimony] = []
		for t in pool:
			if t.is_true == must_be_true:
				filtered.append(t)
		candidates = filtered

	var chosen: Testimony = candidates[randi() % candidates.size()]
	w.knocked = true
	w.given = chosen
	testimony_given.emit(witness_id, chosen)
	witness_exhausted.emit(witness_id)
	return chosen

func accept_true_testimony(witness_id: String = "") -> String:
	if true_accepted_count >= TRUE_TESTIMONY_CAP:
		return ""

	var w_id := witness_id if not witness_id.is_empty() else last_knocked_witness_id
	var case_id: String = WITNESS_CASE_MAP.get(w_id, "")

	if case_id.is_empty() or not cases.has(case_id) or cases[case_id].unlocked:
		for id in interview_cases:
			if not cases[id].unlocked:
				case_id = id
				break

	if case_id.is_empty():
		return ""

	if WITNESS_MANUSCRIPTS.has(w_id):
		cases[case_id].manuscript_text = WITNESS_MANUSCRIPTS[w_id]
	cases[case_id].unlocked_by_witness = w_id

	true_accepted_count += 1
	accepted_witnesses.append(w_id)
	unlocked_order.append(case_id)
	_rebuild_article_order()
	mark_case_unlocked(case_id)
	return case_id

func _rebuild_article_order() -> void:
	var new_order: Array[String] = [INTRO_ID]
	for id in unlocked_order:
		if id not in new_order:
			new_order.append(id)
	for id in interview_cases:
		if id not in new_order:
			new_order.append(id)
	order = new_order

func get_true_accepted_count() -> int:
	return true_accepted_count

func mark_case_unlocked(case_id: String) -> void:
	if not cases.has(case_id) or cases[case_id].unlocked:
		return
	cases[case_id].unlocked = true
	case_unlocked.emit(case_id)
# ---------------------------------------------------------------------------

## --- BULLETIN BOARD HOOK (hidden object puzzle) -----------------------------
func is_unlocked(case_id: String) -> bool:
	return cases.has(case_id) and cases[case_id].unlocked

func get_evidence_items(case_id: String) -> Array[String]:
	if not cases.has(case_id):
		return []
	return cases[case_id].evidence_items.duplicate()

func get_found_items(case_id: String) -> Array[String]:
	if not cases.has(case_id):
		return []
	return cases[case_id].found_items.duplicate()

func is_item_found(case_id: String, item_id: String) -> bool:
	return cases.has(case_id) and item_id in cases[case_id].found_items

func mark_item_found(case_id: String, item_id: String) -> bool:
	if not cases.has(case_id):
		return false
	var c: CaseData = cases[case_id]
	if item_id in c.found_items:
		return c.puzzle_solved
	if item_id not in c.evidence_items:
		push_warning("mark_item_found: '%s' is not a listed evidence item for '%s'." % [item_id, case_id])
		return c.puzzle_solved
	c.found_items.append(item_id)
	evidence_found.emit(case_id, item_id)
	if c.found_items.size() >= c.evidence_items.size():
		mark_puzzle_solved(case_id)
	return c.puzzle_solved

func is_puzzle_solved(case_id: String) -> bool:
	return cases.has(case_id) and cases[case_id].puzzle_solved

func mark_puzzle_solved(case_id: String) -> void:
	if not cases.has(case_id) or cases[case_id].puzzle_solved:
		return
	cases[case_id].puzzle_solved = true
	puzzle_solved.emit(case_id)

func reset_puzzle_progress(case_id: String) -> void:
	if not cases.has(case_id):
		return
	cases[case_id].found_items.clear()
# ---------------------------------------------------------------------------

## --- TYPING GAME HOOK -------------------------------------------------------
func save_progress(case_id: String, word_index: int, partial_text: String, total_typed: int, correct_chars: int, word_states: Array[bool] = []) -> void:
	if not cases.has(case_id):
		return
	cases[case_id].progress_word_index = word_index
	cases[case_id].progress_typed_text = partial_text
	cases[case_id].progress_total_typed = total_typed
	cases[case_id].progress_correct_chars = correct_chars
	cases[case_id].progress_word_states = word_states.duplicate()

func get_progress_word_index(case_id: String) -> int:
	if not cases.has(case_id):
		return 0
	return cases[case_id].progress_word_index

func get_progress_typed_text(case_id: String) -> String:
	if not cases.has(case_id):
		return ""
	return cases[case_id].progress_typed_text

func get_progress_total_typed(case_id: String) -> int:
	if not cases.has(case_id):
		return 0
	return cases[case_id].progress_total_typed

func get_progress_correct_chars(case_id: String) -> int:
	if not cases.has(case_id):
		return 0
	return cases[case_id].progress_correct_chars

func save_word_states(case_id: String, states: Array[bool]) -> void:
	if not cases.has(case_id):
		return
	cases[case_id].progress_word_states = states.duplicate()

func get_progress_word_states(case_id: String) -> Array[bool]:
	if not cases.has(case_id):
		return []
	return cases[case_id].progress_word_states.duplicate()

func reset_progress(case_id: String) -> void:
	if not cases.has(case_id):
		return
	cases[case_id].progress_word_index = 0
	cases[case_id].progress_typed_text = ""
	cases[case_id].progress_total_typed = 0
	cases[case_id].progress_correct_chars = 0
	cases[case_id].progress_word_states.clear()

func mark_case_solved(case_id: String) -> void:
	if not cases.has(case_id) or cases[case_id].solved:
		return
	cases[case_id].solved = true
	reset_progress(case_id)
	case_completed.emit(case_id)

func get_manuscript_text(case_id: String) -> String:
	if not cases.has(case_id):
		return ""
	return cases[case_id].manuscript_text
# ---------------------------------------------------------------------------

func get_next_puzzle_case() -> String:
	for id in unlocked_order:
		if cases[id].unlocked and not cases[id].puzzle_solved:
			return id
	for id in interview_cases:
		if cases[id].unlocked and not cases[id].puzzle_solved:
			return id
	return ""

func is_run_complete() -> bool:
	for id in interview_cases:
		if not cases[id].solved:
			return false
	return true

func get_article_text() -> String:
	var pieces: Array[String] = []
	for id in order:
		if cases[id].solved:
			pieces.append(cases[id].manuscript_text)
	if pieces.is_empty():
		return "[i]No leads yet.[/i]"
	var text := "\n\n".join(pieces)
	if is_run_complete():
		text += "\n\n" + _final_headline()
	return text

func _final_headline() -> String:
	return "[b]LOCAL COUPLE CHARGED: CHILD TRAFFICKING RING UNCOVERED[/b]\n[i]Investigation reveals parents accepted money in exchange for access to their own child through a local procurer; the case is now tied to a death being investigated as first-degree murder, alongside charges of sex work facilitation and child labor.[/i]"
