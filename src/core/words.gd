class_name Words
extends RefCounted
## The language of the game. English is written in the code, the other languages are in translations/words.csv.
##
## Labels and buttons translate their text by themselves. t() is for texts that are put together or drawn by hand.

const LANGUAGES := {"": "Automatic", "en": "English", "de": "Deutsch", "es": "Español"}


static func t(text: String) -> String:
	return TranslationServer.translate(text)


## An empty language follows the device.
static func apply(language: String) -> void:
	TranslationServer.set_locale(language if language else OS.get_locale())
