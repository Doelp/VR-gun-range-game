## 2D control panel shown on the fabricator's in-world screen
## (XRToolsViewport2DIn3D). Talks to the Fabricator through its group, since
## the panel lives in a SubViewport.
extends Control

const EXAMPLES := [
	"Compact suppressed SMG, tan with black accents, 40 round stick mag",
	"Pump-action shotgun with a long barrel and wooden stock",
	"Bolt-action sniper with a big scope, olive green",
	"Burst-fire pistol with a red dot, gold and black",
]

var fabricator: Fabricator

@onready var _description: LineEdit = %Description
@onready var _examples: HBoxContainer = %Examples
@onready var _mode: OptionButton = %Mode
@onready var _fabricate: Button = %Fabricate
@onready var _talk: Button = %Talk
@onready var _status: Label = %Status
@onready var _saved: ItemList = %Saved
@onready var _reprint: Button = %Reprint


func _ready() -> void:
	for text in EXAMPLES:
		var b := Button.new()
		b.text = text.get_slice(",", 0).left(28)
		b.tooltip_text = text
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.pressed.connect(func(): _description.text = text)
		_examples.add_child(b)
	for i in Fabricator.MODE_NAMES.size():
		_mode.add_item(Fabricator.MODE_NAMES[i], i)
	_fabricate.pressed.connect(_on_fabricate)
	_talk.pressed.connect(func(): if fabricator: fabricator.voice.toggle())
	_description.text_submitted.connect(func(_t): _on_fabricate())
	_reprint.pressed.connect(_on_reprint)
	_mode.item_selected.connect(func(i): if fabricator: fabricator.mode = i)
	_connect.call_deferred()


func _connect() -> void:
	fabricator = get_tree().get_first_node_in_group("fabricator")
	if fabricator == null:
		_status.text = "No fabricator in scene."
		return
	_mode.select(fabricator.mode)
	fabricator.status_changed.connect(func(t): _status.text = t)
	fabricator.busy_changed.connect(func(b): _fabricate.disabled = b)
	fabricator.saved_guns_changed.connect(_refresh_saved)
	fabricator.voice.state_changed.connect(_on_voice_state)
	fabricator.voice.transcribed.connect(func(t): _description.text = t)
	_status.text = fabricator.status
	_refresh_saved()


func _on_voice_state(state: VoiceInput.State, message: String) -> void:
	_status.text = message
	_talk.text = ["TALK", "STOP", "..."][state]
	_talk.disabled = state == VoiceInput.State.TRANSCRIBING


func _on_fabricate() -> void:
	if fabricator:
		fabricator.fabricate(_description.text)


func _on_reprint() -> void:
	var picked := _saved.get_selected_items()
	if fabricator and picked.size() > 0:
		fabricator.reprint(_saved.get_item_metadata(picked[0]))


func _refresh_saved() -> void:
	_saved.clear()
	for spec in fabricator.saved_specs():
		var i := _saved.add_item("%s  (%s, %s)" % [spec.name, spec.archetype, spec.source])
		_saved.set_item_metadata(i, spec.id)
