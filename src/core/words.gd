class_name Words
extends RefCounted
## The language of the game. English is written in the code, the other languages are in translations/words.csv.
##
## Labels and buttons translate their text by themselves. t() is for texts that are put together or drawn by hand.

const LANGUAGES := {"en": "English", "de": "Deutsch", "es": "Español", "fr": "Français", "it": "Italiano",
	"pt": "Português", "nl": "Nederlands", "pl": "Polski", "cs": "Čeština", "tr": "Türkçe", "ru": "Русский", "zh": "中文", "ja": "日本語", "ko": "한국어"}


static func t(text: String) -> String:
	return TranslationServer.translate(text)


static func apply(language: String) -> void:
	TranslationServer.set_locale(spoken(language))


## The chosen language, or that of the device as long as none is chosen.
static func spoken(language: String) -> String:
	return language if language else nearest(OS.get_locale())


static func nearest(device: String) -> String:
	var language := device.get_slice("_", 0)
	return language if LANGUAGES.has(language) else "en"
