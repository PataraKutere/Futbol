extends RefCounted
const Profile=preload("res://scripts/profile.gd")
# Adult public profile references are editable body/role inspirations for a youth tryout.
const PRESETS={
	"arda":{"first":"Arda","last":"Turan","country":"Türkiye","height":177,"weight":76,"role":"CM","foot":"Sağ","number":10,"face":3,"hair":4,"skin":0,"hair_color":0,"beard":3},
	"osimhen":{"first":"Victor","last":"Osimhen","country":"Nijerya","height":186,"weight":78,"role":"ST","foot":"Sağ","number":45,"face":4,"hair":5,"skin":3,"hair_color":3,"beard":1},
	"mbappe":{"first":"Kylian","last":"Mbappé","country":"Fransa","height":178,"weight":75,"role":"ST","foot":"Sağ","number":10,"face":5,"hair":6,"skin":1,"hair_color":0,"beard":1},
	"messi":{"first":"Lionel","last":"Messi","country":"Arjantin","height":170,"weight":67,"role":"RW","foot":"Sol","number":10,"face":6,"hair":7,"skin":2,"hair_color":1,"beard":3},
	"ronaldo":{"first":"Cristiano","last":"Ronaldo","country":"Portekiz","height":185,"weight":80,"role":"ST","foot":"Sağ","number":7,"face":7,"hair":1,"skin":0,"hair_color":0,"beard":1},
}
const NAMES={
	"Türkiye":[["Emir","Deniz","Aras","Efe","Mert"],["Yılmaz","Kaya","Demir","Şahin","Aydın"]],
	"Almanya":[["Lukas","Felix","Jonas","Noah"],["Weber","Fischer","Schmidt","Wagner"]],
	"Fransa":[["Hugo","Jules","Louis","Théo"],["Martin","Bernard","Dubois","Laurent"]],
	"İngiltere":[["Jack","Oliver","Noah","Harry"],["Clark","Taylor","Wilson","Green"]],
	"İspanya":[["Diego","Mateo","Pablo","Hugo"],["García","Ruiz","Navarro","Vega"]],
	"İtalya":[["Luca","Marco","Matteo","Andrea"],["Rossi","Conti","Costa","Greco"]],
	"Portekiz":[["João","Rafael","Tiago","Miguel"],["Silva","Costa","Sousa","Pereira"]],
	"Hollanda":[["Daan","Lars","Milan","Finn"],["de Vries","van Dijk","Bakker","Jansen"]],
	"Brezilya":[["Lucas","Caio","Gabriel","Felipe"],["Santos","Lima","Ribeiro","Oliveira"]],
	"Arjantin":[["Mateo","Tomás","Nicolás","Julián"],["Paz","Romero","Molina","Suárez"]],
	"Diğer":[["Leo","Adam","Samir","Alex"],["Hassan","Novak","Lee","Mendes"]],
	"Nijerya":[["Chidi","Ifeanyi","Tobi","Emeka"],["Okafor","Adeyemi","Nwosu","Eze"]]
}

static func make(id:String) -> Dictionary:
	if not PRESETS.has(id): return {}
	var result:=Profile.defaults()
	result.merge(PRESETS[id],true)
	result["weak_foot"]=3
	return Profile.clean(result)

static func random_profile(rng:RandomNumberGenerator) -> Dictionary:
	var result:=Profile.defaults()
	result.country=Profile.COUNTRIES[rng.randi_range(0,Profile.COUNTRIES.size()-1)]
	var names:Array=NAMES[result.country]
	result.first=names[0][rng.randi_range(0,names[0].size()-1)]
	result.last=names[1][rng.randi_range(0,names[1].size()-1)]
	result.age=rng.randi_range(16,19)
	result.role=Profile.ROLES[rng.randi_range(0,Profile.ROLES.size()-1)]
	var central:bool=result.role in ["CB","GK"]
	result.height=rng.randi_range(175 if central else 161,196 if central else 191)
	var h:=float(result.height)/100.0
	result.weight=clampi(roundi(h*h*rng.randf_range(19.5,25.0)),48,100)
	result.foot="Sağ" if rng.randf()<0.76 else "Sol"
	result.number=rng.randi_range(1,99)
	for key in ["face","hair","skin","hair_color","beard"]:
		result[key]=rng.randi_range(0,7 if key in ["face","hair"] else 3)
	result["weak_foot"]=rng.randi_range(2,4)
	# Initial ability remains governed by the same measured youth tryout as any new player.
	return Profile.clean(result)
