class_name Missions
extends RefCounted
## Roteiro da campanha. Cada passo: kind reach|use|clear|hold|wait, com ponto, texto e falas de rádio.

static func all() -> Array[Dictionary]:
	return [
		{"id": "chegada", "name": "Chegada", "start": "spawn_a", "friend": true,
			"intro": ["Íris: Dois carros saíram daqui ontem à noite. Nenhum voltou.", "Íris: Entramos pelo escritório. Devagar e sem barulho."],
			"steps": [
				{"kind": "reach", "at": "objective_entrada", "text": "Chegue à porta do escritório.", "enemies": [["objective_entrada", 2], ["spawn_guarita", 1]]},
				{"kind": "use", "at": "objective_dados", "text": "Copie os registros no andar de cima.", "prompt": "Copiar registros", "enemies": [["objective_dados", 2], ["objective_galpao", 2]], "say": "Íris: A sala fica no segundo andar, lado norte."},
				{"kind": "hold", "at": "objective_dados", "seconds": 45.0, "text": "Defenda a sala enquanto os dados copiam.", "waves": ["objective_entrada", "objective_galpao"], "say": "Íris: Eles ouviram. Cubra a escada, eu fico na janela."},
				{"kind": "reach", "at": "objective_galpao", "text": "Saia pelo galpão.", "say": "Íris: Temos tudo. Vamos embora pelos fornos."},
			]},
		{"id": "fornos", "name": "Forno aceso", "start": "spawn_a", "friend": true,
			"intro": ["Íris: Um dos fornos está quente. Alguém voltou a usar este lugar.", "Íris: Limpe o galpão antes que fechem os portões."],
			"steps": [
				{"kind": "clear", "at": "objective_galpao", "text": "Derrube quem está no galpão.", "enemies": [["objective_galpao", 5], ["objective_defesa", 2]]},
				{"kind": "hold", "at": "objective_defesa", "seconds": 70.0, "text": "Segure o centro do galpão.", "waves": ["spawn_b", "objective_patio"], "say": "Íris: Vem mais gente do pátio. Use as máquinas como abrigo."},
				{"kind": "reach", "at": "objective_patio", "text": "Avance até o pátio de contêineres.", "say": "Íris: Recuaram. Atrás deles."},
			]},
		{"id": "bombas", "name": "Água fria", "start": "spawn_ffa", "friend": false,
			"intro": ["Íris: Daqui em diante é só você. O rádio pega mal lá embaixo.", "Íris: Desligue as bombas e a galeria inunda. Eles perdem a rota de fuga."],
			"steps": [
				{"kind": "use", "at": "objective_bomba", "text": "Desça à casa de bombas e desligue o painel.", "prompt": "Desligar bombas", "enemies": [["objective_bomba", 3], ["objective_galpao", 2]], "say": "Íris: A escada fica no meio do galpão."},
				{"kind": "reach", "at": "objective_patio", "text": "Atravesse o túnel e saia no pátio.", "enemies": [["tunnel", 3]], "say": "Íris: A água já está subindo. Siga o túnel para leste."},
			]},
		{"id": "trilhos", "name": "Última carga", "start": "spawn_b", "friend": true,
			"intro": ["Íris: A carga está num dos vagões. Eles querem tirar tudo esta noite."],
			"steps": [
				{"kind": "clear", "at": "objective_vagao", "text": "Tome a plataforma dos trilhos.", "enemies": [["objective_vagao", 6]]},
				{"kind": "use", "at": "objective_vagao", "text": "Coloque a carga explosiva no vagão.", "prompt": "Armar explosivo", "say": "Íris: Arme e saia de perto. Você tem pouco tempo."},
				{"kind": "blast", "at": "objective_vagao", "seconds": 14.0, "text": "Afaste-se do vagão."},
			]},
		{"id": "retirada", "name": "Retirada", "start": "spawn_ffa", "friend": true,
			"intro": ["Íris: O helicóptero não desce com essa chuva. Vamos ter que chegar ao portão leste.", "Íris: Eles sabem que é a nossa última saída."],
			"steps": [
				{"kind": "reach", "at": "objective_galpao", "text": "Junte-se no galpão.", "enemies": [["objective_galpao", 3], ["objective_defesa", 2]]},
				{"kind": "reach", "at": "objective_patio", "text": "Abra caminho pelo pátio.", "enemies": [["objective_patio", 5], ["spawn_b", 2]]},
				{"kind": "hold", "at": "objective_extracao", "seconds": 80.0, "text": "Defenda o ponto de retirada.", "waves": ["objective_patio", "spawn_b"], "heavy": true, "say": "Íris: Estão trazendo blindados. Segure firme, o carro está vindo."},
			]},
	]


static func find(id: String) -> Dictionary:
	for mission in all():
		if mission.id == id:
			return mission
	return all()[0]


## A missão depois desta, ou "".
static func after(id: String) -> String:
	var list := all()
	for i in list.size() - 1:
		if list[i].id == id:
			return list[i + 1].id
	return ""
