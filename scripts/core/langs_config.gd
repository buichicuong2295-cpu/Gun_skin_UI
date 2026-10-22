## LangsConfig — GENERATED from client_master src/config/ServerConfig.js (LanguageType, langs_config). Do not edit.
## Regenerate: node tools/pipeline/gen_langs_config.js
class_name LangsConfig
extends RefCounted

## LanguageType
const NONE := -1
const VN := 0
const GL := 1
const MM := 2
const TH := 3
const PH := 4
const BR := 5
const ID := 6
const MX := 8
const US := 9
const PT := 10
const IN := 11
const AR := 12
const CL := 13
const CO := 14
const PE := 15
const ES := 16
const RU := 17
const SG := 18
const MY := 19
const SA := 20
const KW := 21
const AE := 22
const EG := 23
const TR := 24
const PK := 25
const KH := 26
const LA := 27
const TW := 28
const CN := 29

## langs_config: language type -> {countryCode, resPath, langFile, currencyCode, currencySymbol, packageName, fanpage, fanpageID}
const CONFIG := {
	0: {"countryCode": "vn", "resPath": "res_vn/", "langFile": "lang_VI.json", "currencyCode": "VND", "currencySymbol": "đ", "packageName": "com.twincorp.bancaonline", "fanpage": "https://www.facebook.com/Icazingplay", "fanpageID": "689920461393692"},
	1: {"countryCode": "gl", "resPath": "res_gl/", "langFile": "lang_EN.json", "currencyCode": "$", "currencySymbol": "$", "packageName": "com.global.ifish", "fanpage": "https://www.facebook.com/ifish.zingplay.ph", "fanpageID": "389885115149628"},
	2: {"countryCode": "mm", "resPath": "res_mm/", "langFile": "lang_MM.json", "currencyCode": "MMK", "currencySymbol": "MMK", "packageName": "com.mm.ifish", "fanpage": "https://www.facebook.com/Zingplay.MM/", "fanpageID": "1886577741359781"},
	3: {"countryCode": "th", "resPath": "res_th/", "langFile": "lang_TH.json", "currencyCode": "THB", "currencySymbol": "THB", "packageName": "com.th.bancaonline", "fanpage": "https://www.facebook.com/zingplay.th/", "fanpageID": "2370161929721201"},
	4: {"countryCode": "ph", "resPath": "res_ph/", "langFile": "lang_PH.json", "currencyCode": "PHP", "currencySymbol": "PHP", "packageName": "com.ph.bancaonline", "fanpage": "https://www.facebook.com/zingplay.ph", "fanpageID": "1312590048898371"},
	5: {"countryCode": "br", "resPath": "res_br/", "langFile": "lang_BR.json", "currencyCode": "BRL", "currencySymbol": "BRL", "packageName": "com.brazil.ifish", "fanpage": "https://www.facebook.com/zingplaybrasil", "fanpageID": "389885115149628"},
	6: {"countryCode": "id", "resPath": "res_id/", "langFile": "lang_INDO.json", "currencyCode": "IDR", "currencySymbol": "IDR", "packageName": "com.id.ifish", "fanpage": "https://www.facebook.com/ZingPlay.Indonesia", "fanpageID": "107402887269967"},
	8: {"countryCode": "mx", "resPath": "res_mx/", "langFile": "lang_MEX.json", "currencyCode": "MXN", "currencySymbol": "MXN", "packageName": "com.mx.ifish", "fanpage": "https://www.facebook.com/Juegodecartas.Zingplay", "fanpageID": "389885115149628"},
	9: {"countryCode": "us", "resPath": "res_us/", "langFile": "lang_US.json", "currencyCode": "USD", "currencySymbol": "USD", "packageName": "com.us.ifish", "fanpage": "https://www.facebook.com/Juegodecartas.Zingplay", "fanpageID": "389885115149628"},
	10: {"countryCode": "pt", "resPath": "res_pt/", "langFile": "lang_PT.json", "currencyCode": "EUR", "currencySymbol": "EUR", "packageName": "com.pt.ifish", "fanpage": "https://www.facebook.com/zingplaybrasil", "fanpageID": "389885115149628"},
	11: {"countryCode": "in", "resPath": "res_gl/", "langFile": "lang_IN.json", "currencyCode": "INR", "currencySymbol": "INR", "packageName": "com.in.ifish", "fanpage": "https://www.facebook.com/ifish.global.zingplay", "fanpageID": "389885115149628"},
	12: {"countryCode": "ar", "resPath": "res_ar/", "langFile": "lang_AR.json", "currencyCode": "ARS", "currencySymbol": "ARS", "packageName": "com.ar.ifish", "fanpage": "https://www.facebook.com/Juegodecartas.Zingplay", "fanpageID": "389885115149628"},
	13: {"countryCode": "cl", "resPath": "res_cl/", "langFile": "lang_MEX.json", "currencyCode": "CLP", "currencySymbol": "CLP", "packageName": "com.cl.ifish", "fanpage": "https://www.facebook.com/Juegodecartas.Zingplay", "fanpageID": "389885115149628"},
	14: {"countryCode": "co", "resPath": "res_cl/", "configPath": "res_co/", "langFile": "lang_MEX.json", "currencyCode": "COP", "currencySymbol": "COP", "packageName": "com.co.ifish", "fanpage": "https://www.facebook.com/Juegodecartas.Zingplay", "fanpageID": "389885115149628"},
	15: {"countryCode": "pe", "resPath": "res_cl/", "configPath": "res_pe/", "langFile": "lang_MEX.json", "currencyCode": "PEN", "currencySymbol": "PEN", "packageName": "com.pe.ifish", "fanpage": "https://www.facebook.com/Juegodecartas.Zingplay", "fanpageID": "389885115149628"},
	16: {"countryCode": "es", "resPath": "res_cl/", "configPath": "res_es/", "langFile": "lang_MEX.json", "currencyCode": "EUR", "currencySymbol": "EUR", "packageName": "com.es.ifish", "fanpage": "https://www.facebook.com/Juegodecartas.Zingplay", "fanpageID": "389885115149628"},
	17: {"countryCode": "ru", "resPath": "res_gl/", "langFile": "lang_RU.json", "currencyCode": "RUB", "currencySymbol": "RUB", "packageName": "com.ru.ifish", "fanpage": "https://www.facebook.com/ifish.zingplay.ph", "fanpageID": "389885115149628"},
	18: {"countryCode": "sg", "resPath": "res_sg/", "langFile": "lang_EN.json", "currencyCode": "SGD", "currencySymbol": "SGD", "packageName": "com.sg.ifish", "fanpage": "https://www.facebook.com/ifish.zingplay.ph", "fanpageID": "389885115149628"},
	19: {"countryCode": "my", "resPath": "res_gl/", "langFile": "lang_EN.json", "currencyCode": "MYR", "currencySymbol": "MYR", "packageName": "com.my.ifish", "fanpage": "https://www.facebook.com/ifish.zingplay.ph", "fanpageID": "389885115149628"},
	20: {"countryCode": "sa", "resPath": "res_gl/", "langFile": "lang_EN.json", "currencyCode": "SAR", "currencySymbol": "SAR", "packageName": "com.global.ifish", "fanpage": "https://www.facebook.com/ifish.global.zingplay", "fanpageID": "389885115149628"},
	21: {"countryCode": "kw", "resPath": "res_gl/", "langFile": "lang_SA.json", "currencyCode": "KWD", "currencySymbol": "KWD", "packageName": "com.global.ifish", "fanpage": "https://www.facebook.com/ifish.global.zingplay", "fanpageID": "389885115149628"},
	22: {"countryCode": "ae", "resPath": "res_gl/", "langFile": "lang_SA.json", "currencyCode": "AED", "currencySymbol": "AED", "packageName": "com.global.ifish", "fanpage": "https://www.facebook.com/ifish.global.zingplay", "fanpageID": "389885115149628"},
	23: {"countryCode": "eg", "resPath": "res_gl/", "langFile": "lang_SA.json", "currencyCode": "EGP", "currencySymbol": "EGP", "packageName": "com.global.ifish", "fanpage": "https://www.facebook.com/ifish.global.zingplay", "fanpageID": "389885115149628"},
	24: {"countryCode": "tr", "resPath": "res_gl/", "langFile": "lang_TR.json", "currencyCode": "TRY", "currencySymbol": "TRY", "packageName": "com.global.ifish", "fanpage": "https://www.facebook.com/iifish.global.zingplay", "fanpageID": "389885115149628"},
	25: {"countryCode": "pk", "resPath": "res_gl/", "langFile": "lang_IN.json", "currencyCode": "PKR", "currencySymbol": "PKR", "packageName": "com.global.ifish", "fanpage": "https://www.facebook.com/ifish.global.zingplay", "fanpageID": "389885115149628"},
	26: {"countryCode": "kh", "resPath": "res_gl/", "langFile": "lang_EN.json", "currencyCode": "KHR", "currencySymbol": "KHR", "packageName": "com.global.ifish", "fanpage": "https://www.facebook.com/ifish.global.zingplay", "fanpageID": "389885115149628"},
	27: {"countryCode": "la", "resPath": "res_gl/", "langFile": "lang_EN.json", "currencyCode": "LAK", "currencySymbol": "LAK", "packageName": "com.global.ifish", "fanpage": "https://www.facebook.com/ifish.global.zingplay", "fanpageID": "389885115149628"},
	28: {"countryCode": "tw", "resPath": "res_tw/", "langFile": "lang_TW.json", "currencyCode": "TWD", "currencySymbol": "TWD", "packageName": "com.tw.ifish", "fanpage": "https://www.facebook.com/ifish.global.zingplay", "fanpageID": "389885115149628"},
	29: {"countryCode": "cn", "resPath": "res_tw/", "langFile": "lang_CN.json", "currencyCode": "CNY", "currencySymbol": "CNY", "packageName": "com.tw.ifish", "fanpage": "https://www.facebook.com/ifish.global.zingplay", "fanpageID": "389885115149628"},
}
