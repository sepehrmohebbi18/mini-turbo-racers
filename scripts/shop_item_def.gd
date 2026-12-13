class_name ShopItemDefinition
extends RefCounted

var item_id: String = ""
var display_name: String = ""
var category: String = "" # "car", "cosmetic", "ability", "capsule"
var currency_type: String = "coins"
var price: int = 0
var description: String = ""
var payload: Dictionary = {}


func _init(
	p_id: String = "",
	p_name: String = "",
	p_category: String = "",
	p_price: int = 0,
	p_currency: String = "coins",
	p_desc: String = "",
	p_payload: Dictionary = {}
) -> void:
	item_id = p_id
	display_name = p_name
	category = p_category
	price = p_price
	currency_type = p_currency
	description = p_desc
	payload = p_payload
