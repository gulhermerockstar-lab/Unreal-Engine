class_name Quality
extends RefCounted
## Perfis gráficos. Cada chave vale também nos renderizadores que não têm o recurso: eles só a ignoram.

const ORDER: Array[String] = ["muito_baixo", "baixo", "medio", "alto", "ultra", "cinematografico"]
const NAMES := {"auto": "Automático", "muito_baixo": "Muito baixo", "baixo": "Baixo", "medio": "Médio",
	"alto": "Alto", "ultra": "Ultra", "cinematografico": "Cinematográfico"}
const PROFILES := {
	"muito_baixo": {"scale": 0.55, "msaa": 0, "fxaa": false, "taa": false, "shadow": 1024, "shadow_dist": 22.0, "soft": 0, "splits": 1,
		"lite": true, "ao": false, "gi": false, "ssr": false, "ssil": false, "fog": false, "glow": false, "dof": false, "rain": 450, "splash": 120, "particles": 0.35, "lod": 4.0, "grass": 0.0, "view": 140.0, "lights": 0, "post": false, "aniso": 0},
	"baixo": {"scale": 0.7, "msaa": 0, "fxaa": true, "taa": false, "shadow": 2048, "shadow_dist": 32.0, "soft": 1, "splits": 2,
		"lite": true, "ao": false, "gi": false, "ssr": false, "ssil": false, "fog": false, "glow": true, "dof": false, "rain": 900, "splash": 300, "particles": 0.5, "lod": 3.0, "grass": 0.3, "view": 200.0, "lights": 1, "post": true, "aniso": 1},
	"medio": {"scale": 0.85, "msaa": 0, "fxaa": true, "taa": false, "shadow": 2048, "shadow_dist": 45.0, "soft": 2, "splits": 2,
		"lite": false, "ao": true, "gi": false, "ssr": false, "ssil": false, "fog": true, "glow": true, "dof": true, "rain": 1800, "splash": 700, "particles": 0.75, "lod": 2.0, "grass": 0.6, "view": 300.0, "lights": 2, "post": true, "aniso": 2},
	"alto": {"scale": 1.0, "msaa": 0, "fxaa": false, "taa": true, "shadow": 4096, "shadow_dist": 65.0, "soft": 3, "splits": 4,
		"lite": false, "ao": true, "gi": true, "ssr": true, "ssil": false, "fog": true, "glow": true, "dof": true, "rain": 3000, "splash": 1200, "particles": 1.0, "lod": 1.0, "grass": 1.0, "view": 500.0, "lights": 3, "post": true, "aniso": 3},
	"ultra": {"scale": 1.0, "msaa": 0, "fxaa": false, "taa": true, "shadow": 8192, "shadow_dist": 90.0, "soft": 4, "splits": 4,
		"lite": false, "ao": true, "gi": true, "ssr": true, "ssil": true, "fog": true, "glow": true, "dof": true, "rain": 4500, "splash": 1800, "particles": 1.0, "lod": 0.7, "grass": 1.0, "view": 800.0, "lights": 4, "post": true, "aniso": 4},
	"cinematografico": {"scale": 1.25, "msaa": 1, "fxaa": false, "taa": true, "shadow": 8192, "shadow_dist": 120.0, "soft": 5, "splits": 4,
		"lite": false, "ao": true, "gi": true, "ssr": true, "ssil": true, "fog": true, "glow": true, "dof": true, "rain": 6000, "splash": 2600, "particles": 1.2, "lod": 0.5, "grass": 1.0, "view": 1200.0, "lights": 5, "post": true, "aniso": 4},
}


## Palpite inicial pelo aparelho; a resolução dinâmica corrige o resto.
static func guess() -> String:
	if OS.has_feature("web"):
		return "muito_baixo" if OS.has_feature("web_android") or OS.has_feature("web_ios") else "baixo"
	if OS.has_feature("mobile"):
		return "baixo" if OS.get_processor_count() < 8 or OS.get_memory_info().physical < 5_500_000_000 else "medio"
	# Números de RenderingDevice.DeviceType: a classe não existe na versão Web e citá-la impediria o script de compilar.
	match RenderingServer.get_video_adapter_type():
		2: return "alto"    # placa dedicada
		1: return "medio"   # vídeo integrado
	return "baixo"
